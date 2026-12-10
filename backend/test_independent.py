"""Independent evaluation must exclude examples already used for development."""
import json
import unittest
from backend.evaluate_independent import load_existing_normalized_descriptions, evaluate_partition, DATA_DIR
from backend.train_models import normalize_description, build_classifier


class IndependentEvaluationTests(unittest.TestCase):
    def test_all_localization_partitions_are_excluded(self):
        seen = load_existing_normalized_descriptions()
        corpus = json.loads((DATA_DIR / "ph_localization_corpus.json").read_text(encoding="utf-8"))
        for partition in ("training", "validation", "holdout"):
            for phrases in corpus[partition].values():
                self.assertTrue({normalize_description(text) for text in phrases}.issubset(seen))

    def test_disabled_suggestions_with_null_threshold_abstain(self):
        model = build_classifier()
        model.fit(["rice lunch", "bus fare"], ["Food", "Transport"])
        report = evaluate_partition([{"description": "rice lunch", "category": "Food"}], model,
                                    {"suggestions_enabled": False, "threshold": None})
        self.assertEqual(report["accepted_count"], 0)
        self.assertEqual(report["coverage"], 0)
