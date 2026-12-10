"""Curated PH training/validation separation and validation-only weighting search."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

import numpy as np
import pandas as pd

try:
    from .ds_pipeline import KEEPR_CATEGORIES
    from .model_evaluation import select_confidence_policy
    from .prediction_policy import effective_confidence
except ImportError:
    from ds_pipeline import KEEPR_CATEGORIES
    from model_evaluation import select_confidence_policy
    from prediction_policy import effective_confidence

UNCERTAIN = "__uncertain__"


def load_localization_corpus(path: Path, normalize):
    document = json.loads(path.read_text(encoding="utf-8"))
    partitions = []
    seen = set()
    for name in ("training", "validation", "holdout"):
        rows = []
        for category, phrases in document[name].items():
            if category not in KEEPR_CATEGORIES and not (name != "training" and category == UNCERTAIN):
                raise ValueError(f"Invalid localization label: {category}")
            for phrase in phrases:
                text = normalize(phrase)
                if not text or text in seen:
                    raise ValueError(f"Empty/duplicate localization description: {phrase}")
                seen.add(text)
                rows.append({"text": text, "label": category})
        frame = pd.DataFrame(rows)
        if set(frame.label) - {UNCERTAIN} != set(KEEPR_CATEGORIES):
            raise ValueError(f"Incomplete categories in localization {name}")
        partitions.append(frame)
    return (*partitions, {
        "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
        "source": "manually_authored_english_taglish_descriptions_not_observed_transactions",
        "protocol": "Fixed corpus partitions; weight and threshold selected on validation only; holdout excluded from selection",
    })


def fit_with_local_weight(classifier, hf_fit, ph_training, weight: float):
    if not np.isfinite(weight) or weight <= 0:
        raise ValueError("Local training weight must be finite and positive")
    augmented = pd.concat([hf_fit[["text", "label"]], ph_training], ignore_index=True)
    weights = np.r_[np.ones(len(hf_fit)), np.full(len(ph_training), weight)]
    classifier.fit(augmented.text, augmented.label, clf__sample_weight=weights)
    return classifier


def choose_localization_weight(
    classifier_factory, hf_fit, ph_training, validation, *,
    target_accuracy: float = 0.95, candidate_weights=(1.0, 10.0, 30.0),
):
    """Select using curated validation, never the legacy or fresh holdout labels."""
    candidates = []
    best_model = None
    best_rank = None
    clear = validation.label.ne(UNCERTAIN).to_numpy()
    for weight in candidate_weights:
        print(f"Fitting localization candidate, PH sample weight={weight:g}...", flush=True)
        model = fit_with_local_weight(classifier_factory(), hf_fit, ph_training, weight)
        probabilities = model.predict_proba(validation.text)
        predictions = model.classes_[probabilities.argmax(axis=1)]
        confidence = probabilities.max(axis=1)
        confidence = effective_confidence(validation.text, confidence, {"requires_category_evidence": True})
        policy = select_confidence_policy(
            validation.label, predictions, confidence,
            target_accuracy=target_accuracy, min_accepted=30,
        )
        policy["selection_dataset"] = "ph_validation"
        policy["requires_category_evidence"] = True
        policy["evidence_filter_version"] = 1
        policy["scope"] = "Curated English/Taglish validation including ambiguous descriptions; not population calibration"
        policy["deployment_reason"] = "Curated local validation is not independent real-user validation; requires review before deployment"
        accurate = float((predictions[clear] == validation.label.to_numpy()[clear]).mean())
        record = {
            "ph_sample_weight": weight, "clear_description_accuracy": accurate,
            "validation_policy": policy,
        }
        candidates.append(record)
        rank = (
            policy["suggestions_enabled"], policy["validation_results"]["coverage"],
            accurate, -weight,
        )
        print(f"  Clear validation accuracy={accurate:.1%}; accepted coverage={rank[1]:.1%}", flush=True)
        if best_rank is None or rank > best_rank:
            best_rank, best_model = rank, model
            selected_weight, selected_policy = weight, policy
    if best_model is None:
        raise ValueError("At least one localization weight candidate is required")
    return best_model, selected_weight, selected_policy, candidates
