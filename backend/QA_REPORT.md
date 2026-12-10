# Issues #6-#10 review — 10 December 2026

Current result: **38 backend tests and 55 Playwright MCP checks passed** against
classifier SHA256 `86d25a9c254447d19b4e1fedb118758315ec14ee4520e6a94c411d736be41975`.
This is local backend acceptance, not certification of mobile integration.

| Issue | Status | Evidence and limits |
| --- | --- | --- |
| #6 Classifier | Implemented and verified | Word+char TF-IDF / balanced Logistic Regression, unchanged source split fingerprints, 480 PH fitting examples, model/policy/metrics SHA256 match. |
| #7 Anomaly warnings | Approved revised backend design passes | Personal same-category history (minimum five) plus optional allowance. Normal/outlier/insufficient-history paths, manual override and invalid references tested. Regional fences and bundle exporter retired. Flutter history selection and warning presentation remain pending. |
| #8 Evaluation | Deliverables complete; Smart Tag release | HF accuracy 99.23%, Macro F1 99.32%; old PH regression 70/74 accepted correct (94.59%). User-round 48/49 (97.96%) is training-exposed regression, not independent validation. Metrics, ablation and charts retained. |
| #9 API | Smart Tag API passes | Startup-once trusted model/policy, separate user-approved release config, required confirmation metadata, CORS, DS routes, manual override, field validation and model-unavailable 503. API startup no longer imports train_models. |
| #10 QA | Pass locally for current Smart Tag release | All seven Swagger operations, 55 browser assertions, mocked-offline CPI and 50-request warm TCP inference benchmark passed. |

## Latency

Five warmups followed by fifty sequential HTTP requests per mode:

| Mode | Mean | p50 | p95 |
| --- | ---: | ---: | ---: |
| Configured Smart Tag release | 3.17 ms | 3.04 ms | 4.26 ms |
| Isolated real-inference fixture | 2.76 ms | 2.58 ms | 3.90 ms |

Mean is below 100 ms in both modes. These are warm loopback timings, with numeric
library threads limited to one. They do not measure Render cold starts, device
networking, concurrency or a 512 MB deployment's memory.

## Changes during this review

- Renamed the internal release stage to `smart_tag`, with the app-facing label
  Smart Tag. No Beta/Assisted badge; confirmation and manual correction remain.
- Health now reports Python/sklearn versions and classifier SHA256 so the next
  deployed version can prove runtime identity. Local preflight passes Python
  3.12.10 / sklearn 1.10.0. Artifact-version warnings now fail startup.
- The separate DS repository exists; submission ownership is documented in the
  root README, Context and PRD. Shared runtime DS dependencies remain intact.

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

Kept the active model/policy, release config, final three PH corpora, PSA CSV,
training/evaluation code and tests, metrics, charts, original evaluation summary,
round-two evidence and AI handoff. Training/evaluation deliverables remain because
issues #6/#8 require reproducibility. The cached HF download and one-off input
drafts are archived; the source can be restored or downloaded again.

## Evidence and remaining work

- `artifacts/playwright_qa.json`: 55 passed browser checks, model hash and timestamp.
- `artifacts/api_benchmark.json`: raw timings, environment and health metadata.
- `artifacts/metrics.json`: classifier findings and current API latency.
- `artifacts/charts/07_swagger_qa.png`: current Swagger screenshot.
- `artifacts/cleanup_manifest.json`: reversible cleanup inventory.

No classifier was retrained during this review. The saved evaluation policy still
does not claim validated deployment. Runtime Smart Tag suggestions require user
confirmation, with confidence intended as secondary information.

Flutter #11 networking setup now passes seven tests, the Dart hosted-health probe,
Android debug build and release manifest verification. The 108-pixel header
overflow is fixed with responsive regression coverage. The #12 typed Flutter
client is now implemented: all 20 Flutter tests pass, focused analysis is clean,
and real Render prediction/manual/ambiguity/insight/fallback client checks passed.
Issue #13 and physical Android suggestion/persistence checks are complete as detailed below. Apple runtime checks, later insights integration and hosted memory verification remain open.
Whole-project Flutter analysis retains Material deprecation infos; networking
code has clean focused analysis. Swagger's CDN was available; offline CPI was
tested with a forced upstream timeout.
Commit 4243c6b is already hosted and previously passed ten hosted smoke checks.
The subsequent c2c22de Smart Tag naming/runtime-metadata update is deployed; live /health reported smart_tag with Python 3.12.16 and scikit-learn 1.10.0. Inspect Render Metrics during real requests. A 14 MB artifact does not prove RAM below 512 MB.
Do not claim independent PH validation, measured cold-start latency or production
readiness from these checks. See README.md to reproduce local QA.


Issue #13 local verification
- Expense form now provides the shared ten category buttons and explicit-tap Smart Tag. Suggestions require confirmation; confidence is secondary information. Manual choices win, stale responses are discarded, and unavailable API does not block saving.
- Category helpers keep one prefix when saving/editing; names allow 60 characters; long expense rows use ellipsis. SQLite schema unchanged.
- All 28 Flutter tests pass. Android debug APK builds; focused analysis has only material import deprecation infos.
- Physical Infinix X6873 (Android 16): installed without clearing data; created isolated QA_SmartTagi wallet; live Render suggestion for Jollibee lunch / PHP 150 returned Food, confidence 97%; confirmed and saved as [Food] Jollibee lunch. Screenshot inspected with no category layout overflow. QA wallet and one test expense remain on the device.
- Offline/stale-response/manual/edit cases were automated widget tests, not physical offline tests. Apple device and Render memory dashboard checks remain pending. Issue #14 warning UI has not been implemented. Issues #11?#13 are included in this change.
