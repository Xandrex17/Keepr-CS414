"""Unit tests for the unified FastAPI app in backend/main.py."""

import unittest
from unittest.mock import patch

from fastapi.testclient import TestClient

from backend.main import app
from backend import main


class UnifiedApiTests(unittest.TestCase):
    def test_incompatible_sklearn_artifact_warning_blocks_startup(self):
        import warnings
        from sklearn.exceptions import InconsistentVersionWarning

        def incompatible_artifact(_path):
            warnings.warn(InconsistentVersionWarning(estimator_name="LogisticRegression",
                          current_sklearn_version="1.10.0", original_sklearn_version="1.6.1"))

        with patch.object(main.joblib, "load", side_effect=incompatible_artifact):
            with self.assertRaises(InconsistentVersionWarning):
                main.load_artifacts()

    def test_personal_history_and_allowance_anomalies(self):
        with TestClient(app) as client:
            base = {"name": "Lunch", "amount": 500, "selected_category": "Food"}
            cold = client.post("/api/ai/predict", json=dict(base, history_amounts=[100, 110, 90, 100])).json()
            self.assertFalse(cold["anomaly_detection_enabled"])
            self.assertFalse(cold["is_anomaly"])
            high = client.post("/api/ai/predict", json=dict(base, history_amounts=[100, 110, 90, 100, 120])).json()
            self.assertTrue(high["anomaly_detection_enabled"])
            self.assertTrue(high["is_anomaly"])
            self.assertEqual(high["category"], "Food")
            normal = client.post("/api/ai/predict", json=dict(base, amount=100, history_amounts=[100, 110, 90, 100, 120])).json()
            self.assertFalse(normal["is_anomaly"])
            allowance = client.post("/api/ai/predict", json=dict(base, allowance_php=200)).json()
            self.assertTrue(allowance["is_anomaly"])
            self.assertIn("allowance", allowance["alert"])

    def test_invalid_history_and_allowance_are_rejected(self):
        with TestClient(app) as client:
            base = {"name": "Lunch", "amount": 50, "selected_category": "Food"}
            for extra in ({"history_amounts": [-1]}, {"history_amounts": ["NaN"]},
                          {"allowance_php": -1}, {"allowance_php": "Infinity"},
                          {"history_amounts": [100] * 1001}):
                with self.subTest(extra=str(extra)[:80]):
                    self.assertEqual(client.post("/api/ai/predict", json=dict(base, **extra)).status_code, 422)

    def test_smart_tag_suggests_with_confirmation_without_claiming_validated_accuracy(self):
        import json
        saved_before = main.POLICY_PATH.read_bytes()
        with TestClient(app) as client:
            response = client.post("/api/ai/predict", json={"name": "Jollibee chickenjoy", "amount": 150})
            self.assertEqual(response.status_code, 200)
            body = response.json()
            self.assertEqual(body["category"], "Food")
            self.assertEqual(body["release_stage"], "smart_tag")
            self.assertTrue(body["requires_confirmation"])
            self.assertEqual(body["confidence_kind"], "model_score")
            manual = client.post("/api/ai/predict", json={"name": "Jollibee chickenjoy", "amount": 150, "selected_category": "Transport"}).json()
            self.assertEqual(manual["category"], "Transport")
            self.assertFalse(manual["requires_confirmation"])
            self.assertEqual(manual["confidence_kind"], "manual_choice")
        self.assertEqual(main.POLICY_PATH.read_bytes(), saved_before)
        self.assertFalse(json.loads(saved_before)["deployment_enabled"])

    def test_nonfinite_json_amounts_return_422_without_serialization_errors(self):
        with TestClient(app) as client:
            for token in ("NaN", "Infinity", "-Infinity", "1e999"):
                for path, raw in (
                    ("/api/ai/predict", '{"name":"Lunch","amount":' + token + '}'),
                    ("/api/ds/analyze-live", '{"transactions":[{"name":"Lunch","amount":' + token + '}]}'),
                ):
                    with self.subTest(path=path, token=token):
                        response = client.post(path, content=raw, headers={"Content-Type": "application/json"})
                        self.assertEqual(response.status_code, 422)
                        self.assertIn("detail", response.json())

    def test_missing_or_mismatched_hash_fails_startup(self):
        for policy in ({}, {"classifier_sha256": "wrong"}):
            with self.subTest(policy=policy), patch.object(main.json, "loads", return_value=policy):
                with self.assertRaisesRegex(RuntimeError, "SHA256 mismatch"):
                    main.load_artifacts()

    def test_enabled_inference_ambiguity_and_disabled_suggestions(self):
        with TestClient(app) as client:
            policy = dict(main._state["policy"], deployment_enabled=True)
            with patch.dict(main._state, policy=policy):
                suggestion = client.post("/api/ai/predict", json={"name": "Jollibee chickenjoy", "amount": 150}).json()
                self.assertEqual(suggestion["action"], "suggest")
                self.assertEqual(suggestion["category"], "Food")
                self.assertFalse(suggestion["anomaly_detection_enabled"])
                for name in ("GCash payment", "SM purchase", "Shopee order"):
                    result = client.post("/api/ai/predict", json={"name": name, "amount": 100}).json()
                    self.assertEqual(result["action"], "choose_category")
                policy.update(suggestions_enabled=False, threshold=None)
                result = client.post("/api/ai/predict", json={"name": "Jollibee chickenjoy", "amount": 150})
                self.assertEqual(result.status_code, 200)
                self.assertEqual(result.json()["action"], "choose_category")

    def test_unavailable_model_returns_503(self):
        with TestClient(app) as client, patch.dict(main._state, model_loaded=False):
            self.assertEqual(client.get("/health").json()["status"], "degraded")
            self.assertEqual(client.post("/api/ai/predict", json={"name": "Lunch", "amount": 50}).status_code, 503)

    def test_offline_endpoints_use_cached_fallback(self):
        import requests
        from backend import macro
        macro.clear_macro_cache()
        try:
            with TestClient(app) as client, patch.object(macro.requests, "get", side_effect=requests.Timeout("QA outage")) as upstream:
                for path in ("/api/ds/macro-benchmarks", "/api/ds/insights"):
                    response = client.get(path)
                    self.assertEqual(response.status_code, 200)
                    body = response.json()
                    self.assertTrue(body.get("macro", body)["is_cached_fallback"])
                self.assertEqual(upstream.call_count, 1)
        finally:
            macro.clear_macro_cache()

    def test_health_and_ds_mount(self) -> None:
        with TestClient(app) as client:
            health = client.get("/health")
            self.assertEqual(health.status_code, 200)
            body = health.json()
            self.assertEqual(body["status"], "ok")
            self.assertTrue(body["model_loaded"])
            self.assertTrue(body["runtime"]["python"].startswith("3.12."))
            self.assertEqual(body["runtime"]["scikit_learn"], "1.10.0")
            self.assertEqual(body["classifier_sha256"], main._sha256_file(main.CLASSIFIER_PATH))
            self.assertTrue(body["deployment_enabled"])
            self.assertEqual(body["release_stage"], "smart_tag")
            self.assertFalse(body["validated_deployment_enabled"])
            self.assertTrue(body["smart_tag_requires_confirmation"])
            self.assertEqual(len(body["categories"]), 10)

            locations = client.get("/api/ds/locations")
            self.assertEqual(locations.status_code, 200)
            self.assertIn("locations", locations.json())

    def test_predict_respects_deployment_gate_and_manual_override(self) -> None:
        with TestClient(app) as client, patch.dict(main._state, policy=dict(
            main._state["policy"], deployment_enabled=False, release_stage="disabled"
        )):
            # Disabling release still makes Smart Tag abstain.
            gated = client.post(
                "/api/ai/predict",
                json={"name": "[Food] Jollibee chickenjoy", "amount": 150.0, "wallet_type": "solo"},
            )
            self.assertEqual(gated.status_code, 200)
            gated_body = gated.json()
            self.assertIsNone(gated_body["category"])
            self.assertEqual(gated_body["action"], "choose_category")
            self.assertFalse(gated_body["is_anomaly"])
            self.assertIsNone(gated_body["alert"])
            self.assertFalse(gated_body["deployment_enabled"])

            # Explicit user selection always overrides AI.
            manual = client.post(
                "/api/ai/predict",
                json={
                    "name": "Jollibee chickenjoy",
                    "amount": 150.0,
                    "wallet_type": "group",
                    "selected_category": "Food",
                },
            )
            self.assertEqual(manual.status_code, 200)
            manual_body = manual.json()
            self.assertEqual(manual_body["category"], "Food")
            self.assertEqual(manual_body["action"], "manual")
            self.assertEqual(manual_body["confidence"], 1.0)
            self.assertFalse(manual_body["is_anomaly"])
            self.assertIsNone(manual_body["alert"])

    def test_predict_rejects_invalid_inputs(self) -> None:
        with TestClient(app) as client:
            empty_after_prefix = client.post(
                "/api/ai/predict",
                json={"name": "[Food]   ", "amount": 50.0},
            )
            self.assertEqual(empty_after_prefix.status_code, 422)

            negative_amount = client.post(
                "/api/ai/predict",
                json={"name": "Grab ride", "amount": -10.0},
            )
            self.assertEqual(negative_amount.status_code, 422)

            bad_category = client.post(
                "/api/ai/predict",
                json={"name": "Grab ride", "amount": 100.0, "selected_category": "InvalidCat"},
            )
            self.assertEqual(bad_category.status_code, 422)


if __name__ == "__main__":
    unittest.main()
