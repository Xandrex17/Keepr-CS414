"""Check local corpus separation and validation-only weighted selection."""

import unittest

import numpy as np
import pandas as pd

from backend.localization import load_localization_corpus, choose_localization_weight
from backend.train_models import ROOT, normalize_description, load_ph_examples, assert_disjoint
from backend.prediction_policy import has_category_evidence, effective_confidence


class LocalizationTests(unittest.TestCase):
    def test_payment_methods_and_generic_marketplaces_are_not_spending_purposes(self):
        for text in ("GCash payment", "SM purchase", "Shopee order", "bank transfer", "bayad"):
            with self.subTest(text=text):
                self.assertFalse(has_category_evidence(text))
        for text in ("GCash transfer fee", "SM supermarket groceries", "Shopee shoes", "bayad sa gamot"):
            with self.subTest(text=text):
                self.assertTrue(has_category_evidence(text))
        scores = effective_confidence(["GCash payment", "GCash transfer fee"], [0.99, 0.9], {"requires_category_evidence": True})
        np.testing.assert_array_equal(scores, [0, 0.9])

    def test_corpus_partitions_and_legacy_examples_do_not_overlap(self):
        training, validation, holdout, metadata = load_localization_corpus(
            ROOT / "data" / "ph_localization_corpus.json", normalize_description,
        )
        old_training = load_ph_examples(ROOT / "data" / "ph_training_examples.json")
        old_eval = load_ph_examples(ROOT / "data" / "ph_evaluation_examples.json")
        assert_disjoint(training, validation, holdout, old_training, old_eval)
        # User-reviewed training additions may grow; evaluation partitions stay fixed.
        self.assertGreaterEqual(len(training), 380)
        self.assertEqual((len(validation), len(holdout)), (120, 100))
        self.assertNotIn("__uncertain__", set(training.label))
        self.assertEqual(validation.label.eq("__uncertain__").sum(), 20)
        self.assertEqual(holdout.label.eq("__uncertain__").sum(), 20)
        self.assertEqual(len(metadata["sha256"]), 64)

    def test_weight_selection_preserves_sample_weights_and_only_queries_validation(self):
        hf = pd.DataFrame({"text": ["hf one", "hf two"], "label": ["Food", "Transport"]})
        local = pd.DataFrame({"text": ["local one", "local two"], "label": ["Food", "Transport"]})
        validation = pd.DataFrame({
            "text": [f"clear {i}" for i in range(100)] + [f"ambiguous {i}" for i in range(20)],
            "label": ["Food"] * 100 + ["__uncertain__"] * 20,
        })
        fits = []
        prediction_calls = []

        class Estimator:
            classes_ = np.array(["Food", "Transport"])

            def fit(self, texts, labels, **kwargs):
                weights = kwargs["clf__sample_weight"]
                np.testing.assert_array_equal(weights[:2], [1, 1])
                self.weight = weights[-1]
                fits.append((list(texts), list(labels), weights.tolist()))
                return self

            def predict_proba(self, texts):
                prediction_calls.append(list(texts))
                results = np.tile([0.99, 0.01], (120, 1))
                results[100:] = [0.5, 0.5]
                if self.weight == 1:
                    results[:50] = [0.01, 0.99]
                return results

        model, weight, policy, candidates = choose_localization_weight(
            Estimator, hf, local, validation,
        )
        self.assertEqual(weight, 10)
        self.assertEqual(model.weight, 10)
        self.assertEqual(policy["selection_dataset"], "ph_validation")
        self.assertEqual(policy["validation_results"]["accepted_count"], 100)
        self.assertEqual(len(candidates), 3)
        for texts in prediction_calls:
            self.assertEqual(texts, list(validation.text))
        for texts, labels, weights in fits:
            self.assertEqual(texts, ["hf one", "hf two", "local one", "local two"])
            self.assertEqual(labels, ["Food", "Transport", "Food", "Transport"])
            self.assertEqual(weights[-1], weights[-2])


if __name__ == "__main__":
    unittest.main()
