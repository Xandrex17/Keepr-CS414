"""Ingest and evaluate independent teammate-authored PH descriptions (Issue #8).

Supports pipe-delimited text (`description | category`) or CSV (`description,category`).
Validates labels against the 10 Keepr categories + `choose_category`, removes
overlaps with existing training/validation/holdout sets, splits into
validation and blind final-test partitions, and evaluates the current
classifier + policy without leaking the blind test.

Usage:
    backend/.venv312/Scripts/python.exe -m backend.evaluate_independent --input path/to/descriptions.txt
"""

from __future__ import annotations

import argparse
import csv
import json
from collections import Counter
from pathlib import Path
from typing import Any

import joblib
import numpy as np
from sklearn.model_selection import train_test_split

try:
    from prediction_policy import effective_confidence
    from train_models import KEEPR_CATEGORIES, normalize_description
except ImportError:
    from backend.prediction_policy import effective_confidence  # type: ignore[no-redef]
    from backend.train_models import KEEPR_CATEGORIES, normalize_description  # type: ignore[no-redef]

BACKEND_DIR = Path(__file__).resolve().parent
DATA_DIR = BACKEND_DIR / "data"
ARTIFACTS_DIR = BACKEND_DIR / "artifacts"
CLASSIFIER_PATH = ARTIFACTS_DIR / "classifier.joblib"
POLICY_PATH = ARTIFACTS_DIR / "classification_policy.json"
DEFAULT_REPORT_PATH = ARTIFACTS_DIR / "independent_eval_report.json"

VALID_LABELS = set(KEEPR_CATEGORIES) | {"choose_category"}


def load_existing_normalized_descriptions() -> set[str]:
    """Collect all normalized descriptions already in local corpora to prevent leakage."""
    seen: set[str] = set()
    for filename in ("ph_training_examples.json", "ph_evaluation_examples.json"):
        path = DATA_DIR / filename
        if path.exists():
            rows = json.loads(path.read_text(encoding="utf-8"))
            for row in rows:
                text = row.get("description") or row.get("name") or row.get("text") or ""
                if text:
                    seen.add(normalize_description(text))

    corpus_path = DATA_DIR / "ph_localization_corpus.json"
    if corpus_path.exists():
        corpus = json.loads(corpus_path.read_text(encoding="utf-8"))
        for partition in ("training", "validation", "holdout"):
            for phrases in corpus.get(partition, {}).values():
                seen.update(normalize_description(text) for text in phrases)
    round_report = ARTIFACTS_DIR / "round2_retraining.json"
    if round_report.exists():
        for row in json.loads(round_report.read_text(encoding="utf-8")).get("rows", []):
            seen.add(normalize_description(row["description"]))
    return seen


def parse_input_file(path: Path) -> list[dict[str, str]]:
    """Parse `description | category` text or CSV (`description,category`)."""
    if not path.exists():
        raise FileNotFoundError(f"Input file not found: {path}")

    rows: list[dict[str, str]] = []
    if path.suffix.lower() == ".csv":
        with path.open("r", encoding="utf-8-sig", newline="") as handle:
            reader = csv.DictReader(handle)
            for idx, row in enumerate(reader, start=2):
                desc = (row.get("description") or "").strip()
                cat = (row.get("category") or "").strip()
                if not desc or not cat:
                    continue
                if cat not in VALID_LABELS:
                    raise ValueError(f"Line {idx}: invalid category '{cat}'. Must be one of {sorted(VALID_LABELS)}")
                rows.append({"description": desc, "category": cat})
    else:
        for idx, raw_line in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
            line = raw_line.strip()
            if not line or line.startswith("#"):
                continue
            if "|" not in line:
                raise ValueError(f"Line {idx}: expected 'description | category', got: {line}")
            desc_part, cat_part = line.rsplit("|", 1)
            desc = desc_part.strip()
            cat = cat_part.strip()
            if not desc or not cat:
                raise ValueError(f"Line {idx}: empty description or category")
            if cat not in VALID_LABELS:
                raise ValueError(f"Line {idx}: invalid category '{cat}'. Must be one of {sorted(VALID_LABELS)}")
            rows.append({"description": desc, "category": cat})
    return rows


def evaluate_partition(
    rows: list[dict[str, str]],
    classifier: Any,
    policy: dict[str, Any],
) -> dict[str, Any]:
    """Evaluate classifier + policy on a labeled partition."""
    descriptions = [normalize_description(r["description"]) for r in rows]
    labels = [r["category"] for r in rows]

    probs = classifier.predict_proba(descriptions)
    best_indices = np.argmax(probs, axis=1)
    raw_conf = probs[np.arange(len(descriptions)), best_indices]
    eff_conf = effective_confidence(descriptions, raw_conf, policy)
    threshold = policy.get("threshold")
    suggestions_enabled = bool(policy.get("suggestions_enabled", False)) and threshold is not None

    accepted_correct = 0
    accepted_incorrect = 0
    abstained_clear = 0
    abstained_ambiguous = 0
    false_accept_ambiguous = 0
    mistakes: list[dict[str, Any]] = []

    for row, norm_desc, label, idx, conf in zip(rows, descriptions, labels, best_indices, eff_conf):
        pred = str(classifier.classes_[idx])
        accepted = suggestions_enabled and float(conf) >= float(threshold)
        if label == "choose_category":
            if accepted:
                false_accept_ambiguous += 1
                mistakes.append({
                    "description": row["description"],
                    "expected": "choose_category",
                    "predicted": pred,
                    "confidence": round(float(conf), 4),
                })
            else:
                abstained_ambiguous += 1
        else:
            if accepted:
                if pred == label:
                    accepted_correct += 1
                else:
                    accepted_incorrect += 1
                    mistakes.append({
                        "description": row["description"],
                        "expected": label,
                        "predicted": pred,
                        "confidence": round(float(conf), 4),
                    })
            else:
                abstained_clear += 1

    total_accepted = accepted_correct + accepted_incorrect + false_accept_ambiguous
    accepted_accuracy = (accepted_correct / total_accepted) if total_accepted > 0 else 0.0
    coverage = total_accepted / len(rows) if rows else 0.0

    return {
        "total_rows": len(rows),
        "accepted_count": total_accepted,
        "accepted_correct": accepted_correct,
        "accepted_incorrect": accepted_incorrect,
        "false_accept_ambiguous": false_accept_ambiguous,
        "abstained_clear": abstained_clear,
        "abstained_ambiguous": abstained_ambiguous,
        "accepted_accuracy": round(accepted_accuracy, 4),
        "coverage": round(coverage, 4),
        "target_met_95pct": accepted_accuracy >= 0.95 and total_accepted >= 30,
        "mistakes": mistakes[:25],
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Evaluate independent PH descriptions.")
    parser.add_argument("--input", required=True, type=Path, help="Path to .txt (description | category) or .csv")
    parser.add_argument("--test-size", type=float, default=0.5, help="Fraction reserved for blind final test (default 0.5)")
    parser.add_argument("--seed", type=int, default=42, help="Random seed for validation/test split")
    parser.add_argument("--output", type=Path, default=DEFAULT_REPORT_PATH, help="Output JSON report path")
    args = parser.parse_args()

    raw_rows = parse_input_file(args.input)
    existing = load_existing_normalized_descriptions()

    clean_rows: list[dict[str, str]] = []
    seen_in_file: set[str] = set()
    removed_overlap = 0
    removed_duplicate = 0

    for row in raw_rows:
        norm = normalize_description(row["description"])
        if norm in existing:
            removed_overlap += 1
            continue
        if norm in seen_in_file:
            removed_duplicate += 1
            continue
        seen_in_file.add(norm)
        clean_rows.append(row)

    if len(clean_rows) < 10:
        raise ValueError(f"Too few clean rows ({len(clean_rows)}) after deduplication.")

    labels = [r["category"] for r in clean_rows]
    counts = Counter(labels)
    stratify_labels = labels if min(counts.values()) >= 2 else None

    val_rows, test_rows = train_test_split(
        clean_rows,
        test_size=args.test_size,
        random_state=args.seed,
        stratify=stratify_labels,
    )

    classifier = joblib.load(CLASSIFIER_PATH)
    policy = json.loads(POLICY_PATH.read_text(encoding="utf-8"))

    report = {
        "input_file": str(args.input),
        "raw_rows": len(raw_rows),
        "removed_overlap_with_existing": removed_overlap,
        "removed_duplicates_in_file": removed_duplicate,
        "clean_rows": len(clean_rows),
        "validation": evaluate_partition(val_rows, classifier, policy),
        "blind_test": evaluate_partition(test_rows, classifier, policy),
    }

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
