"""Regression checks for issue #8 metrics, abstention and comparison isolation."""

import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import pandas as pd

from backend.model_evaluation import (
    classification_metrics, evaluate_classifier, select_confidence_policy,
    suggestion_statistics, local_partition_metrics, export_localization_findings,
)
from backend.train_models import build_classifier


class MetricTests(unittest.TestCase):
    def test_holdout_report_does_not_claim_target_when_accepted_accuracy_is_lower(self):
        findings = {
            "confidence_policy": {"target_accepted_accuracy": 0.95},
            "confusion_matrix": {"labels": ["Food", "Transport"]},
            "localization": {"fresh_holdout": {
                "suggestions": {"accepted_accuracy": 0.5},
                "examples": [
                    {"expected_category": "Food", "predicted_category": "Food"},
                    {"expected_category": "Food", "predicted_category": "Transport"},
                    {"expected_category": None, "predicted_category": "Transport"},
                ],
            }},
        }
        with patch("backend.model_evaluation.export_confusion_matrix"):
            export_localization_findings(findings, Path("unused"))
        report = findings["localization"]
        self.assertFalse(report["fresh_holdout_target_met"])
        self.assertEqual(sum(map(sum, report["fresh_holdout_confusion_matrix"]["counts"])), 2)

    def test_local_report_uses_evidence_gate_even_when_model_score_is_high(self):
        import numpy as np

        class CertainModel:
            classes_ = np.array(["Food", "Others"])

            def predict_proba(self, text):
                return np.tile([0.99, 0.01], (len(text), 1))

        frame = pd.DataFrame({
            "text": ["GCash payment", "rice lunch"],
            "label": ["__uncertain__", "Food"],
        })
        result = local_partition_metrics(
            CertainModel(), frame, ["Food", "Others"],
            {"suggestions_enabled": True, "threshold": 0.5, "requires_category_evidence": True},
        )
        self.assertEqual(result["suggestions"]["accepted_count"], 1)
        self.assertEqual(result["suggestions"]["accepted_accuracy"], 1)
        self.assertEqual(result["ambiguous_descriptions"]["correctly_abstained"], 1)
        self.assertEqual(result["examples"][0]["confidence"], 0.99)
        self.assertFalse(result["examples"][0]["suggestion_accepted"])

    def test_known_metrics_keep_all_requested_classes(self):
        result = classification_metrics(
            ["Food", "Food", "Transport", "Transport"],
            ["Food", "Transport", "Transport", "Transport"],
            ["Food", "Transport"],
        )
        self.assertEqual(result["accuracy"], 0.75)
        self.assertAlmostEqual(result["macro_precision"], 5 / 6)
        self.assertAlmostEqual(result["macro_recall"], 0.75)
        self.assertAlmostEqual(result["macro_f1"], 11 / 15)
        self.assertEqual(result["classification_report"]["Food"]["support"], 2)

    def test_policy_rejects_ambiguous_rows_and_maximizes_supported_coverage(self):
        truth = ["Food"] * 220
        predictions = ["Food"] * 200 + ["Transport"] * 20
        confidence = [0.9] * 100 + [0.8] * 100 + [0.3] * 20
        policy = select_confidence_policy(truth, predictions, confidence)
        self.assertTrue(policy["suggestions_enabled"])
        self.assertFalse(policy["deployment_enabled"])
        self.assertEqual(policy["threshold"], 0.8)
        self.assertEqual(policy["validation_results"]["accepted_count"], 200)
        self.assertEqual(policy["validation_results"]["accepted_accuracy"], 1)
        # Frozen policy applied to a separate sample; no threshold retuning.
        measured = suggestion_statistics(
            ["Food", "Transport"], ["Food", "Food"], [0.9, 0.9], policy,
        )
        self.assertEqual(measured["accepted_accuracy"], 0.5)
        self.assertEqual(policy["threshold"], 0.8)

    def test_tied_scores_cannot_hide_incorrect_predictions(self):
        policy = select_confidence_policy(
            ["Food"] * 200,
            ["Food"] * 100 + ["Transport"] * 100,
            [0.9] * 200,
        )
        self.assertFalse(policy["suggestions_enabled"])
        self.assertIsNone(policy["threshold"])
        self.assertIsNone(policy["validation_results"]["accepted_accuracy"])
        self.assertEqual(policy["validation_results"]["accepted_count"], 0)

    def test_insufficient_support_abstains_instead_of_claiming_perfect_accuracy(self):
        policy = select_confidence_policy(["Food"], ["Food"], [0.999])
        self.assertFalse(policy["suggestions_enabled"])
        for confidence in ([float("nan")], [float("inf")], [1.1]):
            with self.subTest(confidence=confidence), self.assertRaises(ValueError):
                select_confidence_policy(["Food"], ["Food"], confidence)


class ComparisonIsolationTests(unittest.TestCase):
    def test_comparisons_fit_only_allowed_partitions_and_export_consistent_counts(self):
        def frame(rows):
            return pd.DataFrame(rows, columns=["text", "label"])

        fit = frame([
            ("rice lunch", "Food"), ("chicken dinner", "Food"),
            ("bus fare", "Transport"), ("taxi ride", "Transport"),
        ])
        ph_train = frame([("kanin tanghalian", "Food"), ("jeep pamasahe", "Transport")])
        validation = frame([("rice validation", "Food"), ("taxi validation", "Transport")])
        test = frame([("lunch test", "Food"), ("bus test", "Transport")])
        ph_eval = frame([("kanin hapunan", "Food"), ("jeep sakay", "Transport")])
        augmented = pd.concat([fit, ph_train])
        classifier = build_classifier().fit(augmented.text, augmented.label)
        calls = []

        def factory(**kwargs):
            estimator = build_classifier(**kwargs)
            original_fit = estimator.fit

            def tracked_fit(texts, labels):
                calls.append((kwargs, set(texts)))
                return original_fit(texts, labels)

            estimator.fit = tracked_fit
            return estimator

        provenance = {key: "fixture" for key in (
            "dataset_url", "dataset_sha256", "seed", "sklearn_version", "partitions",
            "split_policy", "raw_category_mapping", "communication_rule",
        )}
        provenance["limitations"] = []
        with TemporaryDirectory() as temp:
            output = Path(temp)
            (output / "classifier.joblib").write_bytes(b"fixture-model")
            with patch("backend.model_evaluation.export_confusion_matrix") as chart:
                findings = evaluate_classifier(
                    classifier, fit, validation, test, ph_train, ph_eval,
                    factory, provenance, output,
                )
            self.assertEqual(calls, [({"word_only": True}, set(augmented.text)), ({}, set(fit.text))])
            self.assertEqual(sum(map(sum, findings["confusion_matrix"]["counts"])), len(test))
            self.assertEqual(findings["ph_domain_shift"]["sample_count"], len(ph_eval))
            self.assertIsNone(findings["api_latency_ms"])
            chart.assert_called_once()
            saved = json.loads((output / "metrics.json").read_text(encoding="utf-8"))
            policy = json.loads((output / "classification_policy.json").read_text(encoding="utf-8"))
            self.assertEqual(saved["classifier_sha256"], policy["classifier_sha256"])


if __name__ == "__main__":
    unittest.main()
