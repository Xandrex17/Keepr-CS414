"""Issue #8: held-out classification evidence and validation-only abstention.

This module evaluates descriptions/categories, never amount anomaly thresholds.
"""

from __future__ import annotations

import hashlib
import copy
import json
from pathlib import Path
from typing import Callable

import numpy as np
import pandas as pd
from sklearn.metrics import (
    accuracy_score, classification_report, confusion_matrix,
    precision_recall_fscore_support,
)
from sklearn.pipeline import Pipeline

try:
    from .prediction_policy import effective_confidence, has_category_evidence
except ImportError:
    from prediction_policy import effective_confidence, has_category_evidence


def classification_metrics(truth, predictions, categories: list[str]) -> dict:
    precision, recall, macro_f1, _ = precision_recall_fscore_support(
        truth, predictions, labels=categories, average="macro", zero_division=0,
    )
    _, _, weighted_f1, _ = precision_recall_fscore_support(
        truth, predictions, labels=categories, average="weighted", zero_division=0,
    )
    return {
        "sample_count": len(truth),
        "accuracy": float(accuracy_score(truth, predictions)),
        "macro_precision": float(precision), "macro_recall": float(recall),
        "macro_f1": float(macro_f1), "weighted_f1": float(weighted_f1),
        "classification_report": classification_report(
            truth, predictions, labels=categories, output_dict=True, zero_division=0,
        ),
    }


def wilson_lower_bound(correct: int, count: int) -> float:
    """95% two-sided Wilson interval lower endpoint, not a deployment guarantee."""
    if not count:
        return 0.0
    z = 1.959963984540054
    rate = correct / count
    return float((
        rate + z * z / (2 * count)
        - z * np.sqrt(rate * (1 - rate) / count + z * z / (4 * count * count))
    ) / (1 + z * z / count))


def _scores(truth, predictions, confidence):
    truth = np.asarray(truth)
    predictions = np.asarray(predictions)
    confidence = np.asarray(confidence, dtype=float)
    if not (truth.ndim == predictions.ndim == confidence.ndim == 1):
        raise ValueError("Expected one-dimensional evaluation arrays")
    if not (len(truth) == len(predictions) == len(confidence)) or not len(truth):
        raise ValueError("Evaluation arrays must have equal, nonzero lengths")
    if not np.isfinite(confidence).all() or ((confidence < 0) | (confidence > 1)).any():
        raise ValueError("Confidence scores must be finite probabilities")
    return predictions == truth, confidence


def suggestion_statistics(truth, predictions, confidence, policy: dict) -> dict:
    correct, confidence = _scores(truth, predictions, confidence)
    accepted = (
        confidence >= policy["threshold"]
        if policy["suggestions_enabled"] else np.zeros(len(confidence), dtype=bool)
    )
    count = int(accepted.sum())
    correct_count = int(correct[accepted].sum())
    return {
        "sample_count": len(correct), "accepted_count": count,
        "abstained_count": len(correct) - count,
        "coverage": count / len(correct),
        "accepted_accuracy": correct_count / count if count else None,
        "accepted_correct_count": correct_count,
        "accepted_incorrect_count": count - correct_count,
        "accepted_accuracy_wilson_lower_95": wilson_lower_bound(correct_count, count) if count else None,
    }


def select_confidence_policy(
    truth, predictions, confidence, *, target_accuracy: float = 0.95,
    min_accepted: int = 100,
) -> dict:
    """Maximize validation coverage subject to support and an accuracy bound.

    Only callers' validation arrays enter this function. All equal-confidence
    rows are evaluated together to match the runtime >= comparison exactly.
    """
    if not 0 < target_accuracy < 1 or min_accepted < 1:
        raise ValueError("Invalid accuracy target or minimum sample count")
    correct, confidence = _scores(truth, predictions, confidence)
    order = np.argsort(-confidence, kind="stable")
    ranked = confidence[order]
    cumulative_correct = np.cumsum(correct[order])
    ends = np.flatnonzero(np.r_[ranked[1:] != ranked[:-1], True])
    eligible = [
        i for i in ends
        if i + 1 >= min_accepted
        and wilson_lower_bound(int(cumulative_correct[i]), int(i + 1)) >= target_accuracy
    ]
    policy = {
        "suggestions_enabled": bool(eligible),
        "threshold": float(ranked[eligible[-1]]) if eligible else None,
        "target_accepted_accuracy": target_accuracy,
        "minimum_validation_accepted": min_accepted,
        "selection_dataset": "hf_validation",
        "selection_rule": "Maximum coverage with 95% Wilson lower bound >= target; confidence >= threshold",
        "uncertain_action": "choose_category",
        "status": "validation_target_met" if eligible else "abstain_all_no_supported_threshold",
        "scope": "Synthetic US validation only; not calibrated or validated for Philippine deployment",
        "deployment_enabled": False,
        "deployment_action": "choose_category",
        "deployment_reason": "Requires an independent Philippine validation set before enabling Smart Tag suggestions",
    }
    policy["validation_results"] = suggestion_statistics(truth, predictions, confidence, policy)
    return policy


def _predict(classifier: Pipeline, text) -> tuple[np.ndarray, np.ndarray]:
    probabilities = classifier.predict_proba(text)
    if not np.isfinite(probabilities).all():
        raise ValueError("Non-finite classifier probabilities")
    winning = probabilities.argmax(axis=1)
    return classifier.classes_[winning], probabilities.max(axis=1)


def export_confusion_matrix(matrix, categories: list[str], path: Path, *, title: str | None = None) -> None:
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    import seaborn as sns

    path.parent.mkdir(parents=True, exist_ok=True)
    fig, ax = plt.subplots(figsize=(12, 10), layout="constrained")
    sns.heatmap(
        matrix, annot=True, fmt="d", cmap="Blues", cbar_kws={"label": "Transactions"},
        xticklabels=categories, yticklabels=categories, ax=ax,
    )
    ax.set_title(title or "Keepr expense classifier — held-out synthetic US test set\nWord + character TF-IDF, with training-only Philippine examples")
    ax.set_xlabel("Predicted category")
    ax.set_ylabel("Actual mapped category")
    ax.tick_params(axis="both", labelsize=9)
    plt.setp(ax.get_xticklabels(), rotation=40, ha="right", rotation_mode="anchor")
    plt.setp(ax.get_yticklabels(), rotation=0)
    fig.savefig(path, dpi=150, bbox_inches="tight")
    plt.close(fig)


def local_partition_metrics(classifier, frame, categories, policy):
    """Score clear categories and intentional uncertainty separately."""
    predictions, confidence = _predict(classifier, frame.text)
    gated_confidence = effective_confidence(frame.text, confidence, policy)
    clear = frame.label.ne("__uncertain__").to_numpy()
    accepted = (
        gated_confidence >= policy["threshold"] if policy["suggestions_enabled"]
        else np.zeros(len(frame), dtype=bool)
    )
    ambiguous_count = int((~clear).sum())
    return {
        "sample_count": len(frame),
        "clear_descriptions": classification_metrics(frame.label.to_numpy()[clear], predictions[clear], categories),
        "suggestions": suggestion_statistics(frame.label, predictions, gated_confidence, policy),
        "ambiguous_descriptions": {
            "sample_count": ambiguous_count,
            "correctly_abstained": int((~accepted & ~clear).sum()),
            "incorrectly_suggested": int((accepted & ~clear).sum()),
        },
        "examples": [{
            "description": row.text, "expected_category": None if row.label == "__uncertain__" else row.label,
            "expected_action": "choose_category" if row.label == "__uncertain__" else "suggest_category",
            "predicted_category": str(predictions[i]), "confidence": float(confidence[i]),
            "has_category_evidence": has_category_evidence(row.text),
            "suggestion_accepted": bool(accepted[i]),
        } for i, row in enumerate(frame.itertuples(index=False))],
    }


def export_localization_findings(findings, output_dir: Path):
    """Render recorded holdout outcomes without fitting or retuning anything."""
    report = findings["localization"]
    fresh = report["fresh_holdout"]
    categories = findings["confusion_matrix"]["labels"]
    clear = [row for row in fresh["examples"] if row["expected_category"] is not None]
    matrix = confusion_matrix(
        [row["expected_category"] for row in clear],
        [row["predicted_category"] for row in clear], labels=categories,
    )
    chart = "charts/06_ph_localization_confusion_matrix.png"
    export_confusion_matrix(
        matrix, categories, output_dir / chart,
        title=f"Keepr localization — {len(clear)} fixed curated English/Taglish descriptions\nClear descriptions only; ambiguous inputs reported separately",
    )
    report["fresh_holdout_confusion_matrix"] = {"labels": categories, "counts": matrix.tolist(), "chart": chart}
    accuracy = fresh["suggestions"]["accepted_accuracy"]
    report["fresh_holdout_target_met"] = bool(
        accuracy is not None and accuracy >= findings["confidence_policy"]["target_accepted_accuracy"]
    )
    report["deployment_readiness"] = "Not established: curated same-author examples require independent real-user validation"


def evaluate_classifier(
    classifier: Pipeline, fit: pd.DataFrame, validation: pd.DataFrame,
    test: pd.DataFrame, ph_train: pd.DataFrame, ph_eval: pd.DataFrame,
    classifier_factory: Callable[..., Pipeline], provenance: dict, output_dir: Path,
    *, target_accuracy: float = 0.95, ph_sample_weight: float = 1.0,
    local_validation=None, local_holdout=None, local_policy=None,
) -> dict:
    """Train controlled comparisons, freeze a policy, then report held-out results."""
    categories = list(classifier.classes_)
    augmented = pd.concat([fit[["text", "label"]], ph_train], ignore_index=True)

    # Exact same HF fitting partition; augmentation held constant for ablation.
    print("Training word-only ablation on the same augmented fitting partition...", flush=True)
    word_only = classifier_factory(word_only=True)
    if local_policy is not None:
        # Hold augmentation AND its weight constant in the feature ablation.
        weights = np.r_[np.ones(len(fit)), np.full(len(ph_train), ph_sample_weight)]
        word_only.fit(augmented.text, augmented.label, clf__sample_weight=weights)
    else:
        word_only.fit(augmented.text, augmented.label)
    print("Training pre-localization comparison (same features, HF fitting only)...", flush=True)
    before_localization = classifier_factory()
    before_localization.fit(fit.text, fit.label)

    # Threshold selection finishes before either held-out evaluation is inspected.
    validation_predictions, validation_confidence = _predict(classifier, validation.text)
    policy = copy.deepcopy(local_policy) if local_policy is not None else select_confidence_policy(
        validation.label, validation_predictions, validation_confidence,
        target_accuracy=target_accuracy,
    )

    test_predictions, test_confidence = _predict(classifier, test.text)
    word_predictions, _ = _predict(word_only, test.text)
    primary = classification_metrics(test.label, test_predictions, categories)
    word_metrics = classification_metrics(test.label, word_predictions, categories)
    before_predictions, before_confidence = _predict(before_localization, ph_eval.text)
    after_predictions, after_confidence = _predict(classifier, ph_eval.text)
    before_gated = effective_confidence(ph_eval.text, before_confidence, policy)
    after_gated = effective_confidence(ph_eval.text, after_confidence, policy)
    before_metrics = classification_metrics(ph_eval.label, before_predictions, categories)
    after_metrics = classification_metrics(ph_eval.label, after_predictions, categories)
    before_suggestions = suggestion_statistics(ph_eval.label, before_predictions, before_gated, policy)
    after_suggestions = suggestion_statistics(ph_eval.label, after_predictions, after_gated, policy)

    records = []
    for index, row in enumerate(ph_eval.itertuples(index=False)):
        records.append({
            "description": row.text, "expected_category": row.label,
            "before": {"category": str(before_predictions[index]),
                       "confidence": float(before_confidence[index]),
                       "correct": bool(before_predictions[index] == row.label)},
            "after": {"category": str(after_predictions[index]),
                      "confidence": float(after_confidence[index]),
                      "correct": bool(after_predictions[index] == row.label)},
            "after_suggestion_accepted": bool(
                policy["suggestions_enabled"] and after_gated[index] >= policy["threshold"]
            ),
        })

    matrix = confusion_matrix(test.label, test_predictions, labels=categories)
    chart_path = output_dir / "charts" / "05_confusion_matrix.png"
    export_confusion_matrix(matrix, categories, chart_path)
    model_hash = hashlib.sha256((output_dir / "classifier.joblib").read_bytes()).hexdigest()
    policy["classifier_sha256"] = model_hash
    findings = {
        "schema_version": 1,
        "provenance": {
            key: provenance[key] for key in (
                "dataset_url", "dataset_sha256", "seed", "sklearn_version", "partitions",
                "split_policy", "raw_category_mapping", "communication_rule",
            )
        },
        "classifier_sha256": model_hash,
        "primary_test": {"dataset": "hf_test", **primary},
        "confusion_matrix": {
            "labels": categories, "rows": "actual", "columns": "predicted",
            "counts": matrix.tolist(), "chart": "charts/05_confusion_matrix.png",
        },
        "ablation": {
            "control": f"Same HF partitions, seed, Logistic Regression settings and {len(ph_train)} PH fitting examples with weight {ph_sample_weight:g}",
            "word_only": word_metrics, "word_plus_char": primary,
            "macro_f1_delta_word_plus_char_minus_word_only": primary["macro_f1"] - word_metrics["macro_f1"],
        },
        "confidence_policy": policy,
        "test_suggestions": suggestion_statistics(test.label, test_predictions, effective_confidence(test.text, test_confidence, policy), policy),
        "ph_domain_shift": {
            "dataset": "ph_evaluation", "sample_count": len(ph_eval),
            "control": "Identical combined features and HF fitting partition; only PH training examples differ",
            "before": before_metrics, "after": after_metrics,
            "before_suggestions_at_final_threshold": before_suggestions,
            "after_suggestions_at_final_threshold": after_suggestions,
            "accuracy_delta": after_metrics["accuracy"] - before_metrics["accuracy"],
            "examples": records,
            "deployment_readiness": "Not established: 30 curated descriptions, not a representative PH validation set",
            "dataset_role": "legacy_development_regression" if local_policy is not None else "held_out_curated_smoke_test",
        },
        "anomaly_evaluation": {
            "status": "not_evaluated_by_issue_8",
            "limitation": "Personal-history IQR and allowance rules are runtime heuristics; classifier scores do not establish empirical anomaly accuracy",
        },
        "api_latency_ms": None,
        "api_latency_status": "Not measured for this classifier; run backend.qa_backend benchmark",
        "limitations": provenance["limitations"] + [
            "Confidence threshold selected on " + policy["selection_dataset"] + "; synthetic/curated examples are not representative real-user validation.",
            "95% validation target and Wilson bound do not guarantee future accepted accuracy; selection used multiple candidate thresholds.",
            "Ablation test scores are reported for comparison only, not used to tune or switch the prescribed model.",
            "No anomaly accuracy or API latency is inferred from classification metrics.",
        ],
    }
    if local_policy is not None:
        findings["localization"] = {
            "holdout_role": "Previously exposed fixed development regression; not a new blind final test",
            "training": provenance["localization"],
            "validation": local_partition_metrics(classifier, local_validation, categories, policy),
            "fresh_holdout": local_partition_metrics(classifier, local_holdout, categories, policy),
            "protocol": "Weight and threshold frozen on PH validation before fresh holdout predictions; original 30 examples are regression only",
            "limitations": [
                "Manually authored descriptions, not actual bank/receipt records or a representative population sample.",
                "Training, validation and holdout share an author and may share vocabulary or merchant families.",
                "No empirical guarantee for real Filipino users or dialects beyond these examples.",
            ],
        }
        export_localization_findings(findings, output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    (output_dir / "metrics.json").write_text(
        json.dumps(findings, indent=2, allow_nan=False), encoding="utf-8",
    )
    (output_dir / "classification_policy.json").write_text(
        json.dumps(policy, indent=2, allow_nan=False), encoding="utf-8",
    )
    return findings
