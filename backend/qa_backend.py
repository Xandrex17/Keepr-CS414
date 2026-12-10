"""Repeatable loopback QA; never changes the saved model deployment policy.

python -m backend.qa_backend serve --port 8000
python -m backend.qa_backend serve --port 8001 --test-inference --offline
python -m backend.qa_backend benchmark
"""
from __future__ import annotations

import argparse
from contextlib import asynccontextmanager, ExitStack
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import platform
import statistics
import time
from unittest.mock import patch

import numpy as np
import requests

ARTIFACTS = Path(__file__).resolve().parent / "artifacts"
EXAMPLES = ["Jollibee chickenjoy", "Meralco electric bill", "Jeepney pamasahe",
            "PLDT internet", "Mercury Drug medicine", "School tuition",
            "Shopee shoes", "Netflix subscription", "Haircut barber", "GCash payment"]


def serve(args):
    import uvicorn
    from backend import main, macro

    @asynccontextmanager
    async def qa_lifespan(app):
        with ExitStack() as stack:
            if args.offline:
                macro.clear_macro_cache()
                stack.enter_context(patch.object(macro.requests, "get", side_effect=requests.Timeout("QA simulated outage")))
            async with main.lifespan(app):
                if args.test_inference:
                    # In-memory override in this loopback-only process. No file write.
                    main._state["policy"] = dict(main._state["policy"], deployment_enabled=True)
                yield

    main.app.router.lifespan_context = qa_lifespan
    uvicorn.run(main.app, host="127.0.0.1", port=args.port, access_log=False)


def benchmark():
    with (ARTIFACTS / "classifier.joblib").open("rb") as handle:
        model_hash = hashlib.file_digest(handle, "sha256").hexdigest()
    report = {"recorded_at_utc": datetime.now(timezone.utc).isoformat(),
              "transport": "HTTP over TCP loopback, requests.Session, sequential, no concurrency",
              "python": platform.python_version(), "platform": platform.platform(),
              "classifier_sha256": model_hash,
              "warmup_requests_per_mode": 5, "requests_per_mode": 50, "modes": {}}
    for mode, port in (("configured_release", 8000), ("test_only_real_inference", 8001)):
        with requests.Session() as client:
            base = f"http://127.0.0.1:{port}"
            health = client.get(base + "/health", timeout=10).json()
            assert health["model_loaded"], health
            if port == 8001:
                assert health["deployment_enabled"], health
            samples, actions = [], {}
            for i in range(55):
                started = time.perf_counter()
                response = client.post(base + "/api/ai/predict", json={
                    "name": EXAMPLES[i % len(EXAMPLES)], "amount": 150, "wallet_type": "solo"}, timeout=10)
                elapsed = (time.perf_counter() - started) * 1000
                response.raise_for_status()
                result = response.json()
                if i >= 5:
                    samples.append(elapsed)
                    actions[result["action"]] = actions.get(result["action"], 0) + 1
            report["modes"][mode] = {
                "count": len(samples), "mean": statistics.mean(samples),
                "p50": float(np.percentile(samples, 50)), "p95": float(np.percentile(samples, 95)),
                "samples_ms": samples, "actions": actions, "health": health,
                "mean_under_100ms": statistics.mean(samples) < 100}
    metrics_path = ARTIFACTS / "metrics.json"
    metrics = json.loads(metrics_path.read_text(encoding="utf-8"))
    primary = report["modes"]["test_only_real_inference"]
    metrics["api_latency_ms"] = {
        "mean": primary["mean"], "p50": primary["p50"], "p95": primary["p95"], "count": 50,
        "scope": "Warm actual classifier inference over local TCP; test-process deployment override only. Not Render/cold-start latency.",
        "details": report}
    metrics["api_latency_status"] = "Measured: 50 warm real-inference loopback HTTP requests; deployment policy unchanged"
    metrics_path.write_text(json.dumps(metrics, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (ARTIFACTS / "api_benchmark.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({mode: {k: v for k, v in values.items() if k not in ("samples_ms", "health")}
                      for mode, values in report["modes"].items()}, indent=2))
    assert primary["mean_under_100ms"], "Real inference mean exceeds 100 ms"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    server = sub.add_parser("serve")
    server.add_argument("--port", type=int, default=8000)
    server.add_argument("--test-inference", action="store_true")
    server.add_argument("--offline", action="store_true")
    sub.add_parser("benchmark")
    args = parser.parse_args()
    if args.command == "serve":
        serve(args)
    else:
        benchmark()
