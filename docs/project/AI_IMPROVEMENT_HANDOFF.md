# Keepr AI improvement handoff

Prepared 14 December 2026 from local `ken/dev`. This is an implementation plan,
not evidence of new model improvements. No training, testing, deployment or
device installation was performed for this document.

## Goal and scope

Improve the reliability of Philippine expense suggestions, uncertainty handling
and personal spending warnings. Start with trustworthy evaluation, then change
the model only where measured failures justify it. Keep the existing Keepr app
and reusable API; no new application is required.

This is the focused AI follow-up to `HANDOFF.md`, especially sections 7–8.
It does not replace that integration handoff or
`PROJECT_SUBMISSION_CHECKLIST.md`. When older checkpoints disagree, inspect
current code and the latest dated entry in `backend/QA_REPORT.md`.

## Current baseline

| Area | What exists | Limitation |
| --- | --- | --- |
| Classifier | Balanced Logistic Regression, word (1,2) and character `char_wb` (2,4) TF-IDF; ten categories | Synthetic source data and curated PH data do not establish population accuracy. |
| PH fitting | 480 examples, localization-weight selection | Author/template/merchant overlap can make results optimistic. |
| Source test | Saved accuracy 99.23%, macro F1 99.32% | Source-domain result, not PH deployment accuracy. |
| PH regression | 70/74 accepted correct, 94.59%; 26 abstentions out of 100 | Previously exposed set; not a new blind test. |
| User round | 48/49 accepted correct, 97.96% | Training-exposed regression. |
| Suggestion policy | Evidence filter and threshold `0.5262604286304396` | Scores are uncalibrated; evidence filter is a heuristic. |
| Release | `smart_tag_release.json` enables confirmation-required suggestions | Saved policy `deployment_enabled: false` remains intentional; runtime enablement is not validation. |
| App routing | Saved manual preference → exact meal name → exact common PH expense name → classifier | Rule/memory success is not classifier accuracy. |
| Warnings | Same-category personal-history IQR, optional backend allowance | Deterministic rules; empirical usefulness is unmeasured. |

The saved policy identifies classifier SHA256
`86d25a9c254447d19b4e1fedb118758315ec14ee4520e6a94c411d736be41975`.
Verify actual hashes before using any baseline or candidate.

## Code map

| Files | Responsibility |
| --- | --- |
| `backend/train_models.py`, `backend/localization.py` | Preparation, splits, TF-IDF/classifier fitting and PH weighting |
| `backend/model_evaluation.py` | Classification metrics, suggestion statistics, threshold selection and plots |
| `backend/evaluate_independent.py` | Existing external-input evaluator; needs the safeguards below |
| `backend/prediction_policy.py` | Category-evidence filter and effective scores |
| `backend/ai_runtime.py`, `backend/main.py` | Runtime normalization, warning rules and inference/API integration |
| `backend/data/ph_*.json` | Existing PH fitting/evaluation/localization examples |
| `backend/artifacts/` | Served model/policy, saved reports and charts |
| `lib/services/`, `lib/models/intelligence.dart` | API client, local suggestion memory and response models |
| `backend/test_independent.py`, `backend/test_evaluation.py`, `backend/test_api.py`, `test/` | Evaluation/API/app regressions |

## Priority 1 — establish an honest independent benchmark

Deliver data protocol and evaluator changes before retraining.

1. Freeze a baseline snapshot in a new experiment directory: model, policy,
   release config, metrics, software versions, Git revision and SHA256 manifest.
   Preserve the working tree's existing changes. Do not overwrite served artifacts.
2. Define annotation instructions for the ten existing categories. Label genuinely
   ambiguous descriptions `choose_category`; examples such as bare `load`, `gas`
   or `maintenance` need a declared context policy, not arbitrary forced labels.
3. Collect anonymized, consented PH descriptions from independent contributors:
   Taglish, terse entries, misspellings, unseen merchants and generic transfers.
   Use two labelers and adjudicate without showing predictions. Record agreement.
4. Proposed dataset fields: `id`, `description`, `category`, `contributor_id`,
   `merchant_family`, `template_family`, `language`, `source`, `partition`.
   Keep identities/consent records outside public datasets. These fields are a
   proposed schema; the current evaluator does not support them yet.
5. Audit normalized duplicates, conflicting labels and near-duplicate families
   against every PH corpus, round-two examples and the original HF partitions.
   The current overlap loader does not cover the HF source descriptions.
6. Assign fitting, calibration, threshold-selection and final-test partitions
   before tuning. Keep contributors separate and audit merchant/template overlap;
   reserve an unseen-merchant challenge slice. Save immutable split manifests.
7. Let an evaluator hold final labels. Freeze the chosen model, calibrator,
   preprocessing, evidence filter and threshold before evaluating the final set.
   Once results influence development, retire that set to regression.

Proposed final-test collection goal: 500 clear descriptions with at least 30 per
category, 100 ambiguous descriptions and 20 independent contributors. Agree on
feasible targets before inspecting results. Smaller pilots are useful but must
report their limited support rather than claiming these gates passed.

### Evaluator implementation tickets

- [ ] Add explicit schema/manifest loading and contributor/group integrity checks
  to `evaluate_independent.py`; reject conflicting labels and partition overlaps.
- [ ] Separate development evaluation from final evaluation. The current tool
  random-splits rows and emits validation plus `blind_test` predictions together;
  the docstring's blindness claim is stronger than the actual workflow.
- [ ] Verify model/policy/calibrator/data hashes and policy compatibility before
  inference; record software versions and model class order.
- [ ] Report top-1 accuracy, macro F1, class precision/recall/support, confusion
  matrix, accepted accuracy, clear-input coverage, abstention and ambiguous
  false-suggestion rate. Count accepted ambiguous inputs as suggestion errors.
- [ ] Add Wilson intervals and contributor-cluster bootstrap intervals; report
  unsupported slices explicitly. Prevent zero/rare-class splits from passing.
- [ ] Test split isolation, duplicate conflicts, overlap detection, missing groups,
  artifact mismatch, all-abstain input, ambiguous errors and insufficient support.

Acceptance: a repeatable development report and a separately controlled final
evaluation whose data/labels cannot silently become tuning inputs. Do not claim
that a CLI flag alone makes a test blind; access and team workflow matter.

## Priority 2 — improve the classifier using measured failures

Use development errors only. Keep a frozen unchanged baseline and compare a small
number of candidates on identical manifests.

- [ ] Group errors into weak classes, ambiguous names, spelling/Taglish variants,
  unseen merchants and taxonomy disagreement. Resolve labeling problems first.
- [ ] Add diverse PH fitting examples for supported failure groups; avoid simply
  repeating the same merchant templates or moving final-test rows into fitting.
- [ ] Compare the current model against controlled changes to PH weighting,
  regularization and word/character features. Change one factor at a time, then
  evaluate the selected combination. Do not add a more complex algorithm solely
  to increase algorithm count; one well-evaluated algorithm meets the stated brief.
- [ ] Review the evidence filter on development ambiguity/false-rejection cases.
  Any gate change is part of the candidate pipeline and requires fresh selection.
- [ ] Fit candidate calibration using a separate calibration partition; select
  thresholds on separate selection data after calibration and evidence filtering.
  Check the pinned scikit-learn API before implementing calibration.
- [ ] Compare top-label ECE with fixed 10 equal-width bins, reliability diagrams,
  multiclass Brier score and log loss. Preserve full probability vectors and class
  order; exclude ambiguous rows from ten-class calibration and score their
  abstention separately. Exclude manual/rule/memory responses entirely.
- [ ] Save every candidate separately with configuration, dataset hashes, seed,
  report and rejection/selection reason. Evaluate one frozen winner on final data.

### Proposed success gates — agree before final testing

These are engineering targets inherited from `HANDOFF.md`, not measured results
or extra instructor requirements. Report each as pass, fail or unmeasured.

| Gate | Proposed target |
| --- | --- |
| Accepted suggestions | Accuracy ≥95%, two-sided 95% Wilson lower endpoint ≥90%, at least 300 accepted cases |
| Useful coverage | Suggestions on ≥70% of clear inputs |
| Class performance | Macro F1 ≥0.85; each class recall ≥0.70 with ≥30 clear examples/class |
| Ambiguity | False suggestions on ≤5% of at least 100 ambiguous descriptions |
| Calibration | ECE ≤0.05; at least 200 clear predictions scoring ≥0.80 with score/accuracy gap ≤0.05 |
| Calibration regression | Brier/log loss deterioration ≤0.01 absolute versus frozen baseline; report uncertainty |
| Robustness | Publish contributor/language/unseen-merchant slices and clustered uncertainty; investigate material regressions |

The existing evaluator's `target_met_95pct` output is not an implementation of
all these gates. Never present a higher abstention rate as an improvement without
also showing coverage, support and errors.

## Priority 3 — verify the actual end-to-end suggestion experience

- [ ] Report each route separately: saved manual memory, meal rule, common-name
  rule, model suggestion, model abstention and unavailable service. Record source
  labels and user corrections; do not pool these into classifier accuracy.
- [ ] Check conflicting manual preferences, exact-name boundaries, ambiguous
  descriptions, stale responses, API failure and edit/save persistence.
- [ ] Preserve explicit confirmation, manual category authority and source labels.
  Do not display rule matches as calibrated probabilities.
- [ ] Complete latest Android physical checks for common names, Apply & Save,
  spending warnings and Insights/unavailable states. Existing earlier device
  evidence does not cover every later change.
- [ ] Measure warm device-request p50/p95 and timeout/error counts separately from
  cold starts. Preserve the three-second client deadline and offline local saving.
  Proposed pilot: 100 warm requests/endpoint, ≥95% valid responses within deadline,
  plus 10 separately measured cold wakes. Measure hosted RAM under stated load;
  a small model file does not prove a small runtime memory footprint.

Use a separate experiment harness or consented pilot for new measurements.
Adding collection of private descriptions to normal app usage needs an explicit
data-collection design; it is not implied by this document.

## Priority 4 — evaluate warning usefulness independently

Keep chronological same-wallet/category history and exclude the current expense,
income and future entries. Preserve the minimum-five and 1,000-reference rules.
Five identical PHP 150 references should produce the PHP 225 upper fence.

- [ ] Build labeled history/candidate events with independent user judgments of
  unexpected or typo-like amounts. A legitimate large expense is not necessarily
  an error, and the IQR rule firing is not ground truth.
- [ ] Separate users between tuning/test and preserve chronology.
- [ ] Proposed pilot: 200 final events, 20 users, 50 confirmed unusual events;
  warning precision ≥0.80, false-positive rate ≤0.10, recall ≥0.60. Publish counts,
  uncertainty and slices; insufficient data means unmeasured usefulness.
- [ ] Tune only if evidence supports a change. Keep boundary tests and non-blocking
  saving; immediate Save may precede the debounced network check.

Do not use aggregate PSA expenditure totals as personal anomaly thresholds or
describe these warnings as validated fraud detection.

## Verification and release

Commands below are for the implementer; they were not run for this handoff.
Use the repository's compatible Python environment and inspect `git status` first.

```powershell
git status --short
backend/.venv312/Scripts/python.exe -m unittest backend.test_api backend.test_training backend.test_localization backend.test_evaluation backend.test_independent backend.test_ds_pipeline backend.test_ds_validation -v
flutter test --concurrency=1
flutter analyze --no-fatal-infos
```

If that interpreter is absent, follow `backend/README.md` for Python 3.12 setup.
Serial Flutter tests are useful here because previous parallel runs exhausted RAM.

For isolated training, the existing CLI supports a separate output directory:

```powershell
backend/.venv312/Scripts/python.exe -m backend.train_models --localize --classifier-only --output-dir backend/experiments/candidate_01
```

Inspect secondary output paths before running any training/evaluation command;
confirm it will not overwrite baseline corpora or reports. The existing
independent evaluator loads fixed served-artifact paths, so extend explicit
candidate-path support before using it for candidate comparisons.

Promotion requires: selected candidate report, regression checks, matching
model/policy/calibrator identity, runtime compatibility preflight, API contract
QA, device smoke check and a retained rollback bundle. A calibrated score needs
updated API semantics/tests before advertising a correctness probability.
Deployment and replacing served artifacts are a separate release action; this
handoff does not direct either. Do not flip the saved validation flag to simulate
passing evidence.

## Suggested work packages and completion artifacts

1. **Evaluation owner:** protocol, annotation guide, manifests, evaluator safeguards
   and meaningful tests. Can start now without training or production changes.
2. **Data owner/labelers:** consented collection, independent labels, adjudication,
   overlap audit and sealed final labels. Runs alongside evaluator development.
3. **Model owner:** error analysis, small candidate comparison and calibration
   after development/calibration data are ready.
4. **Integration/release owner:** route-specific QA, operational measurements,
   candidate preflight and documented release/rollback decision after selection.

Final handback: reproducible protocol, data card, split/hash manifests, frozen
baseline and candidate reports, class/ambiguity/calibration plots, test evidence,
measured operational limits, rejected experiments and an updated AI submission
README with dataset/algorithm references. Clearly separate measured improvements
from proposed targets and unresolved limitations. Name actual owners when the
team adopts the plan; no owner assignments or delegation were performed here.

The next implementer should begin with Priority 1's evaluator safeguards and data
protocol, not with retraining the served model.
