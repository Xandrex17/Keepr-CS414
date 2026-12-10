# Issues #6-#10 review — 10 December 2026

Current result: **37 backend tests and 54 Playwright MCP checks passed** against
classifier SHA256 `86d25a9c254447d19b4e1fedb118758315ec14ee4520e6a94c411d736be41975`.
This is local backend acceptance, not certification of mobile integration.

| Issue | Status | Evidence and limits |
| --- | --- | --- |
| #6 Classifier | Implemented and verified | Word+char TF-IDF / balanced Logistic Regression, unchanged source split fingerprints, 480 PH fitting examples, model/policy/metrics SHA256 match. |
| #7 Anomaly warnings | Approved revised backend design passes | Personal same-category history (minimum five) plus optional allowance. Normal/outlier/insufficient-history paths, manual override and invalid references tested. Regional fences and bundle exporter retired. Flutter history selection and warning presentation remain pending. |
| #8 Evaluation | Deliverables complete; beta-only release | HF accuracy 99.23%, Macro F1 99.32%; old PH regression 70/74 accepted correct (94.59%). User-round 48/49 (97.96%) is training-exposed regression, not independent validation. Metrics, ablation and charts retained. |
| #9 API | Local beta passes | Startup-once trusted model/policy, separate user-approved beta config, required confirmation metadata, CORS, DS routes, manual override, field validation and model-unavailable 503. API startup no longer imports train_models. |
| #10 QA | Pass for current artifact | All seven Swagger operations, 54 browser assertions, mocked-offline CPI and 50-request warm TCP inference benchmark passed. |

## Latency

Five warmups followed by fifty sequential HTTP requests per mode:

| Mode | Mean | p50 | p95 |
| --- | ---: | ---: | ---: |
| Configured beta | 2.62 ms | 2.56 ms | 3.56 ms |
| Isolated real-inference fixture | 2.58 ms | 2.47 ms | 3.22 ms |

Mean is below 100 ms in both modes. These are warm loopback timings, with numeric
library threads limited to one. They do not measure Render cold starts, device
networking, concurrency or a 512 MB deployment's memory.

## Changes during this review

- Moved normalization and personal-history rules to ai_runtime.py. Training and
  inference share those helpers; the API no longer imports the training script.
- Retired the invalid regional-total bundle exporter. Training exports classifier
  artifacts; explicitly requesting old aggregate-bundle training now fails.
- Reject negative/non-finite allowance/history references and overlong history.
  Insufficient history no longer claims anomaly detection was performed.
- Corrected independent-evaluation overlap checks to read actual corpus partitions
  and round-two diagnostic examples, and made null-threshold disabled policies abstain.
- Made browser QA wait for Swagger's asynchronous operation rendering.

## Cleanup

25 files (37,090,652 bytes, about 37 MB) moved out of active folders to
`.cleanup-archive/issue-6-10/`. They remain recoverable and gitignored.
The cleanup manifest lists original/archive paths. Automatic approval review
rejected permanent deletion of untracked data/backups; no deletion was performed.

Kept the active model/policy, beta config, final three PH corpora, PSA CSV,
training/evaluation code and tests, metrics, charts, original evaluation summary,
round-two evidence and AI handoff. Training/evaluation deliverables remain because
issues #6/#8 require reproducibility. The cached HF download and one-off input
drafts are archived; the source can be restored or downloaded again.

## Evidence and remaining work

- `artifacts/playwright_qa.json`: 54 passed browser checks, model hash and timestamp.
- `artifacts/api_benchmark.json`: raw timings, environment and health metadata.
- `artifacts/metrics.json`: classifier findings and current API latency.
- `artifacts/charts/07_swagger_qa.png`: current Swagger screenshot.
- `artifacts/cleanup_manifest.json`: reversible cleanup inventory.

No classifier was retrained during this review. The saved evaluation policy still
does not claim validated deployment. Runtime beta suggestions require user
confirmation, with confidence intended as secondary information.

Flutter API integration (#11-#15), the previously observed 108-pixel widget
overflow, device/persistence QA and Render artifact provisioning remain open.
Flutter tests were not rerun here because no Flutter code changed. Swagger's CDN
was available; offline CPI was tested with a forced upstream timeout.
No commit, push or hosted deployment occurred. See README.md to reproduce checks.
