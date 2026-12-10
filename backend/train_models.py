"""Reproducible expense-classifier training and issue #8 evaluation.

Run from the repository root: python -m backend.train_models
Personal-history anomaly rules live in ai_runtime.py; no aggregate bundle is exported.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
from pathlib import Path

import joblib
import pandas as pd
import requests
import sklearn
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.model_selection import train_test_split
from sklearn.pipeline import FeatureUnion, Pipeline

try:
    from .ds_pipeline import KEEPR_CATEGORIES
    from .ai_runtime import normalize_description, _iqr_stats, check_personal_anomaly
except ImportError:
    from ds_pipeline import KEEPR_CATEGORIES
    from ai_runtime import normalize_description, _iqr_stats, check_personal_anomaly

ROOT = Path(__file__).resolve().parent
DATASET_URL = (
    "https://huggingface.co/datasets/DoDataThings/"
    "us-bank-transaction-categories-v2/resolve/main/transactions-synthetic.csv"
)
DATASET_PATH = ROOT / "data" / "transactions-synthetic.csv"
SEED = 42
RAW_CATEGORY_MAP = {
    "Restaurants": "Food", "Groceries": "Food",
    "Utilities": "Utilities & Housing", "Mortgage": "Utilities & Housing",
    "Rent": "Utilities & Housing", "Transportation": "Transport",
    "Healthcare": "Health", "Education": "Education",
    "Shopping": "Shopping & Clothing", "Entertainment": "Entertainment",
    "Personal Care": "Personal Care", "Insurance": "Others", "Fees": "Others",
    # These source labels mix purposes (business software, holidays, hotels,
    # car hire). Retain as Others rather than inventing a precise purpose.
    "Subscription": "Others", "Travel": "Others",
}
TELECOM = re.compile(r"\b(?:comcast|xfinity|verizon|spectrum|t[ -]?mobile|at&t)\b", re.I)


def download_dataset(path: Path = DATASET_PATH) -> Path:
    if path.exists():
        return path
    response = requests.get(DATASET_URL, timeout=(10, 60))
    response.raise_for_status()
    # Check the response before caching it (e.g. reject an HTML error page).
    from io import BytesIO
    probe = pd.read_csv(BytesIO(response.content), nrows=1)
    if not {"description", "category"}.issubset(probe.columns):
        raise ValueError("Dataset must contain description and category columns")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(response.content)
    return path


def prepare_expenses(raw: pd.DataFrame) -> tuple[pd.DataFrame, dict]:
    required = {"description", "category"}
    if not required.issubset(raw.columns):
        raise ValueError("Dataset must contain description and category columns")
    clean = raw.dropna(subset=["description", "category"]).copy()
    debit = clean.description.str.match(r"^\s*\[debit\]", case=False)
    clean = clean.loc[debit & ~clean.category.isin(["Income", "Transfer"])].copy()
    unknown = set(clean.category) - set(RAW_CATEGORY_MAP)
    if unknown:
        raise ValueError(f"Unmapped source categories: {sorted(unknown)}")
    clean["text"] = clean.description.map(normalize_description)
    clean["label"] = clean.category.map(RAW_CATEGORY_MAP)
    # Raw Utilities includes telecom merchants. Use explicit merchant names,
    # not generic words such as 'internet' (the synthetic data mixes suffixes).
    telecom = clean.category.eq("Utilities") & clean.text.str.contains(TELECOM)
    clean.loc[telecom, "label"] = "Communication"
    clean = clean.loc[clean.text.ne("")].copy()
    eligible_count = len(clean)
    conflicts = clean.groupby("text").label.nunique()
    conflict_keys = set(conflicts[conflicts > 1].index)
    conflict_rows = int(clean.text.isin(conflict_keys).sum())
    clean = clean.loc[~clean.text.isin(conflict_keys)]
    duplicate_rows = int(clean.duplicated("text").sum())
    clean = clean.drop_duplicates("text").reset_index(drop=True)
    return clean, {
        "raw_rows": len(raw), "eligible_expense_rows": eligible_count,
        "conflicting_description_rows_removed": conflict_rows,
        "duplicate_description_rows_removed": duplicate_rows,
        "clean_rows": len(clean),
        "class_counts": {str(k): int(v) for k, v in clean.label.value_counts().items()},
    }


def split_expenses(clean: pd.DataFrame) -> tuple[pd.DataFrame, pd.DataFrame, pd.DataFrame]:
    """Reserve 20% final test, then 20% of the training pool for validation."""
    pool, test = train_test_split(
        clean, test_size=0.2, stratify=clean.label, random_state=SEED,
    )
    fit, validation = train_test_split(
        pool, test_size=0.2, stratify=pool.label, random_state=SEED,
    )
    return fit.copy(), validation.copy(), test.copy()


def load_ph_examples(path: Path) -> pd.DataFrame:
    rows = json.loads(path.read_text(encoding="utf-8"))
    frame = pd.DataFrame(rows).rename(columns={"name": "text", "category": "label"})
    if not {"text", "label"}.issubset(frame.columns) or frame.empty:
        raise ValueError(f"Invalid PH examples: {path}")
    if frame[["text", "label"]].isna().any().any():
        raise ValueError("PH examples cannot contain missing names/categories")
    frame["text"] = frame.text.map(normalize_description)
    if frame.text.eq("").any() or frame.text.duplicated().any():
        raise ValueError("PH descriptions must be nonempty and unique")
    if not set(frame.label).issubset(KEEPR_CATEGORIES):
        raise ValueError("Unknown PH category")
    return frame


def build_classifier(*, word_only: bool = False) -> Pipeline:
    word = TfidfVectorizer(analyzer="word", ngram_range=(1, 2))
    features = word if word_only else FeatureUnion([
        ("word", word),
        ("char", TfidfVectorizer(analyzer="char_wb", ngram_range=(2, 4))),
    ])
    return Pipeline([
        ("features", features),
        ("clf", LogisticRegression(class_weight="balanced", max_iter=1000, random_state=SEED)),
    ])


def fingerprint(frame: pd.DataFrame) -> str:
    payload = frame[["text", "label"]].sort_values(["text", "label"]).to_json(orient="records")
    return hashlib.sha256(payload.encode()).hexdigest()


def assert_disjoint(*frames: pd.DataFrame) -> None:
    seen: set[str] = set()
    for frame in frames:
        keys = set(frame.text)
        if seen & keys:
            raise ValueError("Description overlap between training/evaluation partitions")
        seen.update(keys)


def train(
    csv_path: Path = DATASET_PATH, output_dir: Path = ROOT / "artifacts", *,
    evaluate: bool = True, build_anomalies: bool = False, target_accuracy: float = 0.95,
    localize: bool = True,
) -> dict:
    if build_anomalies:
        raise ValueError("Regional anomaly bundles are retired; the API uses personal history and allowance")
    path = download_dataset(csv_path)
    clean, audit = prepare_expenses(pd.read_csv(path))
    fit, validation, test = split_expenses(clean)
    ph_train = load_ph_examples(ROOT / "data" / "ph_training_examples.json")
    ph_eval = load_ph_examples(ROOT / "data" / "ph_evaluation_examples.json")
    assert_disjoint(fit, validation, test, ph_train, ph_eval)
    local_validation = local_holdout = local_policy = localization_audit = None
    local_weight = 1.0
    if localize:
        try:
            from .localization import load_localization_corpus, choose_localization_weight
        except ImportError:
            from localization import load_localization_corpus, choose_localization_weight
        additional, local_validation, local_holdout, localization_audit = load_localization_corpus(
            ROOT / "data" / "ph_localization_corpus.json", normalize_description,
        )
        assert_disjoint(fit, validation, test, ph_train, ph_eval, additional, local_validation, local_holdout)
        ph_train = pd.concat([ph_train, additional], ignore_index=True)
        classifier, local_weight, local_policy, candidates = choose_localization_weight(
            build_classifier, fit, ph_train, local_validation, target_accuracy=target_accuracy,
        )
        localization_audit.update({
            "selected_ph_sample_weight": local_weight,
            "candidate_results": candidates,
            "legacy_smoke_test_role": "Previously inspected development regression set, not a fresh holdout",
        })
    else:
        classifier = build_classifier()
        classifier.fit(pd.concat([fit.text, ph_train.text]), pd.concat([fit.label, ph_train.label]))
    augmented = pd.concat([fit[["text", "label"]], ph_train], ignore_index=True)
    if set(classifier.classes_) != set(KEEPR_CATEGORIES):
        raise ValueError("Classifier must cover all ten shared categories")
    output_dir.mkdir(parents=True, exist_ok=True)
    model_path = output_dir / "classifier.joblib"
    joblib.dump(classifier, model_path)
    # Verify the intermediate artifact can be restored with finite probabilities.
    restored = joblib.load(model_path)
    probabilities = restored.predict_proba(["jollibee lunch"])[0]
    if abs(float(probabilities.sum()) - 1.0) > 1e-6:
        raise ValueError("Invalid restored prediction probabilities")

    audit.update({
        "dataset_url": DATASET_URL,
        "dataset_sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
        "seed": SEED, "sklearn_version": sklearn.__version__,
        "split_policy": "80/20 HF pool/test; pool split 80/20 fit/validation; PH added only to fit",
        "partitions": {
            name: {"rows": len(frame), "sha256": fingerprint(frame)}
            for name, frame in [("hf_fit", fit), ("hf_validation", validation),
                                ("hf_test", test), ("ph_training", ph_train),
                                ("ph_evaluation", ph_eval)]
        },
        "fitted_rows": len(augmented), "categories": list(restored.classes_),
        "raw_category_mapping": RAW_CATEGORY_MAP,
        "communication_rule": "Utilities rows naming Comcast, Xfinity, Verizon, Spectrum, T-Mobile, AT&T",
        "amounts_available": False,
        "anomaly_bundle_exported_this_run": build_anomalies,
        "evaluation_status": "Not evaluated; test and validation were not used for fitting",
        "localization": localization_audit,
        "inference_normalization": "Strip debit/credit prefix; lowercase; collapse whitespace",
        "limitations": [
            "Synthetic US descriptions are not representative evidence of Philippine accuracy.",
            "PH evaluation is a small curated smoke test, including seen merchants in unseen descriptions.",
            "Subscription and Travel map to Others because source labels mix purposes.",
            "Exact normalized duplicates are removed; near-duplicate merchant templates may remain.",
        ],
    })
    if localize:
        audit["partitions"].update({
            name: {"rows": len(frame), "sha256": fingerprint(frame)}
            for name, frame in [("ph_validation", local_validation), ("ph_holdout", local_holdout)]
        })
    if evaluate:
        try:
            from .model_evaluation import evaluate_classifier
        except ImportError:
            from model_evaluation import evaluate_classifier
        findings = evaluate_classifier(
            restored, fit, validation, test, ph_train, ph_eval,
            build_classifier, audit, output_dir, target_accuracy=target_accuracy,
            ph_sample_weight=local_weight, local_validation=local_validation,
            local_holdout=local_holdout, local_policy=local_policy,
        )
        audit["evaluation_status"] = "Issue #8 complete; final test reported only, weight/threshold selected on validation"
        audit["evaluation_summary"] = {
            "test_accuracy": findings["primary_test"]["accuracy"],
            "test_macro_f1": findings["primary_test"]["macro_f1"],
            "ph_before_accuracy": findings["ph_domain_shift"]["before"]["accuracy"],
            "ph_after_accuracy": findings["ph_domain_shift"]["after"]["accuracy"],
            "confidence_threshold": findings["confidence_policy"]["threshold"],
        }
        if "localization" in findings:
            fresh = findings["localization"]["fresh_holdout"]
            audit["evaluation_summary"].update({
                "fresh_ph_clear_accuracy": fresh["clear_descriptions"]["accuracy"],
                "fresh_ph_accepted_accuracy": fresh["suggestions"]["accepted_accuracy"],
                "fresh_ph_coverage": fresh["suggestions"]["coverage"],
                "fresh_ph_ambiguous_abstained": fresh["ambiguous_descriptions"]["correctly_abstained"],
            })
    (output_dir / "training_summary.json").write_text(json.dumps(audit, indent=2), encoding="utf-8")
    return audit


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--csv", type=Path, default=DATASET_PATH)
    parser.add_argument("--output-dir", type=Path, default=ROOT / "artifacts")
    parser.add_argument("--skip-evaluation", action="store_true", help="Train only; do not run issue #8 comparisons")
    parser.add_argument("--classifier-only", action="store_true", help="Compatibility flag; only classifier artifacts are exported")
    parser.add_argument("--target-accuracy", type=float, default=0.95, help="Validation accepted-accuracy target (default: 0.95)")
    parser.add_argument("--localize", action="store_true", default=True, help="Tune PH weighting on curated PH validation (default)")
    parser.add_argument("--baseline", dest="localize", action="store_false", help="Reproduce original 50-example localization without PH weighting search")
    args = parser.parse_args()
    if not 0 < args.target_accuracy < 1:
        parser.error("--target-accuracy must be between 0 and 1")
    print(json.dumps(train(
        args.csv, args.output_dir, evaluate=not args.skip_evaluation,
        build_anomalies=False, target_accuracy=args.target_accuracy,
        localize=args.localize,
    ), indent=2))
