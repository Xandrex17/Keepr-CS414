"""Checks for filtering and partition leakage before expensive model training."""

import unittest

import pandas as pd

from backend.train_models import (
    ROOT, assert_disjoint, build_classifier, load_ph_examples,
    normalize_description, prepare_expenses, split_expenses,
)


class TrainingDataTests(unittest.TestCase):
    def test_filters_directions_transfers_and_conflicting_duplicates(self):
        raw = pd.DataFrame([
            ("[debit] Lunch", "Restaurants"),
            ("[debit] LUNCH ", "Groceries"),
            ("[credit] Lunch", "Restaurants"),
            ("[debit] payroll", "Income"),
            ("[debit] savings", "Transfer"),
            (None, "Fees"),
            ("[debit] Verizon", "Utilities"),
            ("[debit] ambiguous", "Restaurants"),
            ("[debit] ambiguous", "Shopping"),
        ], columns=["description", "category"])
        result, audit = prepare_expenses(raw)
        self.assertEqual(dict(zip(result.text, result.label)), {
            "lunch": "Food", "verizon": "Communication",
        })
        self.assertEqual(audit["duplicate_description_rows_removed"], 1)
        self.assertEqual(audit["conflicting_description_rows_removed"], 2)

    def test_unknown_source_labels_fail_instead_of_silently_mislabeling(self):
        with self.assertRaisesRegex(ValueError, "Unmapped"):
            prepare_expenses(pd.DataFrame({
                "description": ["[debit] thing"], "category": ["New label"],
            }))

    def test_reproducible_stratified_disjoint_partitions(self):
        frame = pd.DataFrame([
            {"text": f"{category} merchant {i}", "label": category}
            for category in ("Food", "Transport") for i in range(50)
        ])
        fit, validation, test = split_expenses(frame)
        self.assertEqual((len(fit), len(validation), len(test)), (64, 16, 20))
        assert_disjoint(fit, validation, test)
        self.assertEqual(test.label.value_counts().to_dict(), {"Food": 10, "Transport": 10})
        for left, right in zip((fit, validation, test), split_expenses(frame)):
            pd.testing.assert_frame_equal(left, right)
        with self.assertRaisesRegex(ValueError, "overlap"):
            assert_disjoint(fit, fit)

    def test_ph_training_and_evaluation_are_separate_and_cover_categories(self):
        training = load_ph_examples(ROOT / "data" / "ph_training_examples.json")
        evaluation = load_ph_examples(ROOT / "data" / "ph_evaluation_examples.json")
        assert_disjoint(training, evaluation)
        self.assertEqual(len(training), 50)
        self.assertEqual(set(training.label), set(evaluation.label))
        self.assertEqual(len(set(training.label)), 10)

    def test_training_and_inference_normalization_match(self):
        self.assertEqual(normalize_description(" [debit]  JOLLIBEE  lunch "), "jollibee lunch")
        pipe = build_classifier()
        pipe.fit(["jeep fare", "bus fare", "rice lunch", "chicken lunch"],
                 ["Transport", "Transport", "Food", "Food"])
        self.assertEqual(pipe.predict(["rice lunch"])[0], "Food")
        self.assertAlmostEqual(float(pipe.predict_proba(["rice lunch"])[0].sum()), 1.0)


if __name__ == "__main__":
    unittest.main()
