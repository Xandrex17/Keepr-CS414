# Keepr backend

The Smart Tag prediction API requires confirmation for suggested categories;
confidence is secondary information. The Flutter app uses it for Smart Tag,
spending checks and Insights (#11-#15), and the API is hosted at
https://keepr-intelligence-api.onrender.com. See
[SMART_TAG.md](SMART_TAG.md) and [QA_REPORT.md](QA_REPORT.md).

## Setup and server

From the repository root, using Python 3.12:

```powershell
python -m venv backend/.venv
backend/.venv/Scripts/python.exe -m pip install -r backend/requirements-dev.txt
backend/.venv/Scripts/python.exe -m uvicorn backend.main:app --host 127.0.0.1 --port 8000
```

Open http://127.0.0.1:8000/docs. From a hosted `backend/` working directory use
`uvicorn main:app --host 0.0.0.0 --port $PORT --workers 1`.
Startup loads the trusted `artifacts/classifier.joblib`, its hash-matched
`classification_policy.json`, and `smart_tag_release.json`. The prepared classifier
is now allowed into Git and must be included in the same future commit as its
policy. Do not train at API startup. The old aggregate anomaly bundle is retired.
For Render use `pip install -r requirements-runtime.txt && python verify_deployment.py`
as the build command. See [RENDER_SETUP.md](RENDER_SETUP.md) for dashboard steps;
the root Blueprint is optional and automatic deploys are disabled.

Runtime files are main.py, ai_runtime.py, prediction_policy.py, ds_routes.py,
ds_pipeline.py, macro.py, smart_tag_release.json, the model/policy pair and PSA CSV.
The classifier uses word+character TF-IDF and balanced Logistic Regression.
The ten categories remain shared with DS and the mobile contract.

## Tests and repeatable browser QA

```powershell
python -m unittest backend.test_api backend.test_training backend.test_localization backend.test_evaluation backend.test_independent backend.test_ds_pipeline backend.test_ds_validation -v
# Separate terminals:
python -m backend.qa_backend serve --port 8000
python -m backend.qa_backend serve --port 8001 --test-inference --offline
# Both servers running:
python -m backend.qa_backend benchmark
```

Use the environment's Python executable. The local workspace currently uses
`backend/.venv312/Scripts/python.exe`. The second QA server is bound only to
loopback and forces a World Bank timeout. Stop both fixtures after QA.
Run Playwright MCP `browser_run_code_unsafe` with `backend/playwright_qa.js`.
Results live in `artifacts/playwright_qa.json`; latency samples and environment
are in `artifacts/api_benchmark.json` and `metrics.json`.
Swagger requires its CDN assets; mocked upstream failure tests backend fallback.

## Training and evaluation deliverables

Keep train_models.py, localization.py, model_evaluation.py, evaluate_independent.py,
the three final PH JSON corpora, metrics, summary, confusion charts and tests:
issues #6/#8 require them even though they are not API startup code.

```powershell
python -m backend.train_models --localize --classifier-only --output-dir backend/candidate_artifacts
python -m backend.evaluate_independent --input path/to/new_descriptions.txt
```

The HF source CSV is downloaded if absent. Its previous cache is in the local
cleanup archive, so it can also be restored without downloading. Normalized
duplicates/conflicts are removed before fixed source partitions; PH examples
enter fitting only. Current PH fitting count is 480. Existing PH validation and
regression partitions stay separate. Weight and threshold selection use validation.

The curated Philippine holdout produced 70 correct suggestions out of 74 at 74%
coverage (94.59% accepted accuracy). The later user-round result of 48/49
(97.96%) is regression evidence from examples exposed during training. Runtime
Smart Tag approval is separate from the saved disabled validated-deployment flag.
Historical evaluation is under
`artifacts/evaluation_baseline_v1/`; round-two evidence is in
`round2_retraining.json` and `round2_results.txt`.
The explicit output directory keeps training results separate from the bundled
model and policy. Rerun release QA before adopting a new artifact pair.

## Personal anomaly reference and DS caveats

Submit only prior expenses from the same category in PHP as history_amounts,
excluding current expense and income. A positive allowance can warn immediately.
History IQR requires five entries; zero IQR uses 1.5 × Q3. No reference means
anomaly_detection_enabled=false. Negative/non-finite amounts are rejected;
history is capped at 1,000 entries. Manual categories remain authoritative.
These are deterministic heuristics, not validated fraud detection.

PSA FIES totals describe regions, not purchases. IFUGAO 1st-decile shares sum to
101.6% in the supplied source; responses use zero for missing shares, while raw
tables retain NaNs. Hierarchy/footnote markers in location IDs are preserved.
World Bank CPI uses a one-second connect/read timeout, a one-hour success cache
and a 15-second fallback cache; it is not a strict overall wall-clock deadline.
Mobile clients must keep their own timeout and offline saving.

## Reversible cleanup

25 obsolete prompts, answer drafts, one-off scripts, old experimental reports,
the retired anomaly bundle, cached source CSV, crash logs and old model snapshot
were moved to `.cleanup-archive/issue-6-10/` at the repository root.
The archive is gitignored. The local-only `artifacts/cleanup_manifest.json` records
original/archive paths and is excluded from the deployment commit, along with the
conversation handoff. No permanent deletion occurred. Final corpus and evaluation
evidence, the current model/policy, required training code and the AI handoff remain.
