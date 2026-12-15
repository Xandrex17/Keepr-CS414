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


Issue #13 checkpoint (superseded by the #14 verification below)
- Expense form now provides the shared ten category buttons and explicit-tap Smart Tag. Suggestions require confirmation; confidence is secondary information. Manual choices win, stale responses are discarded, and unavailable API does not block saving.
- Category helpers keep one prefix when saving/editing; names allow 60 characters; long expense rows use ellipsis. SQLite schema unchanged.
- All 28 Flutter tests pass. Android debug APK builds; focused analysis has only material import deprecation infos.
- Physical Infinix X6873 (Android 16): installed without clearing data; created isolated QA_SmartTagi wallet; live Render suggestion for Jollibee lunch / PHP 150 returned Food, confidence 97%; confirmed and saved as [Food] Jollibee lunch. Screenshot inspected with no category layout overflow. QA wallet and one test expense remain on the device.
- Offline/stale-response/manual/edit cases were automated widget tests, not physical offline tests. Apple device and Render memory dashboard checks remain pending. Issue #14 was pending at that checkpoint.


## Flutter issues #11-#14 verification

- All 41 Flutter tests pass (13 new warning tests); Android debug APK builds. Full analysis has 22 Material import deprecation infos and no errors/warnings. Existing Gradle/AGP/Kotlin future-support notices remain; no validation bypass was used.
- Existing networking, strict typed responses, centavo conversions, three-second cancellation, manual choice, category prefixes and row/header overflow checks pass alongside #14.
- Frontend-design skill applied: preserve Quicksand, indigo/lavender palette and rounded controls; prioritize Smart Tag with manual options collapsed by default. Theme-aware warning with live-region semantics sits above Save; 320px light/dark widget tests and rendered screenshots reviewed.
- Spending checks debounce 500ms, use only earlier same-wallet/category expense history, exclude the edited entry and cap history at 1,000. Minimum five; no allowance guessed. Manual selection is sent explicitly, preserving the user's category.
- Pending/late checks, category clearing, wallet/type changes, insufficient history and unavailable requests cannot block saving or restore stale warnings.
- Infinix X6873: installed without clearing data. Added four marked QA history rows; five PHP 150 entries produced the live API upper fence of PHP 225 and a warning at PHP 900. Saved with the warning, edited that entry to PHP 150 and confirmed the warning cleared and saved. The QA_SmartTagi wallet now contains six PHP 150 QA expenses (including the original #13 lunch). No unrelated data changed.
- Final APK primary flow also passed on Infinix: Jollibee lunch -> Smart Tag Food suggestion -> confirmation -> personal warning at PHP 900 -> Discard without adding an entry.
- Hosted health probe passed. Physical offline failure is covered by simulated network/widget tests, not phone connectivity toggling. Apple execution, Render memory measurement and #15 Insights UI remain pending.
- Issue #14 changes are local, uncommitted and unpushed. QA screenshots/scripts stay in ignored .cleanup-archive/issue14; AI_HANDOFF_CONTEXT.txt stays excluded.


### Literal peso entry and Home category follow-up

- Home expense rows display the description without the internal prefix, then amount / Expenses / confirmed category on the right. Untagged entries and income do not invent categories. Amount text scales down rather than overflowing narrow rows.
- Replaced implicit centavo-shifting entry with explicit decimal pesos: 100 -> 10000 cents, 120.10 -> 12010 cents, 100.00 -> 10000 cents. Optional decimal keyboard, at most two fractional digits, integer parsing without floating-point rounding, selection/cursor editing retained. Existing stored amounts and SQLite schema unchanged.
- All 48 tests pass, including three requested input examples, decimal edit round-trip, formatter boundaries and Home category placement. Full analysis has 23 Material import deprecation infos, no errors/warnings. Android debug APK builds; new Home and warning screenshots rendered with real Quicksand font and reviewed.
- The Infinix disconnected before this follow-up APK could be installed. Prior #14 phone QA remains valid for that earlier build; the latest amount-entry/Home layout is verified by automated tests/screenshots only. No commit or push.


### Fresh-device reset and form order

At the user's explicit request, the latest APK was installed on Infinix and
`pm clear com.example.keepr` succeeded. All Keepr wallets, transactions and
preferences were cleared; no new test entries were added afterward. App opened
at zero balance with no transactions. The form order is Amount -> Name -> Date
-> Smart Tag/manual options. All 48 regression tests and real-font visual checks
pass; Android debug build succeeds. The earlier phone-disconnection note is
superseded for installation: this latest build is now installed for user testing.


### Personalization, obvious meal names and pinned entry actions

- Smart Tag precedence: exact normalized saved manual preference -> built-in clear meal names -> hosted classifier. Case/whitespace/trailing punctuation normalize; no substring guesses. Local source captions replace model confidence for local matches. Confirmation is still required.
- Device-only SharedPreferences memory holds up to 500 descriptions; latest manual correction wins, even over meal seeds. Add/edit callers pass learning intent; state records only after successful SQLite writes. Income, discarded/failed saves and accepted automatic suggestions do not teach memory. No fake expense rows or classifier retraining.
- Entry wallet defaults to the selected filter or the last successful entry wallet, with a safe fallback if unavailable. Preference survives reload. Smart Tag dismisses the keyboard; Save/Discard are pinned outside the scrolling form.
- All 62 tests pass, including preference persistence/override, seed boundaries, corrupted preferences, cap eviction, successful-save-only learning, editing corrections, last-wallet reload/fallback, discard and Save visibility with keyboard/small screens. Full analysis: 24 Material import deprecation infos, no errors/warnings. Debug APK builds. Real-font light/dark/meal screenshots reviewed.
- Updated APK installed on Infinix with install -r, preserving user data. The phone displayed Breakfast -> Food and the local-source caption. The screen returned to Home and the expense total changed during automation before its confirmation/discard checks could finish, so further device input was stopped; no automated Save was issued and no user entry was deleted. Do not claim a completed device confirmation/discard or persistence test. Those behaviors are covered by automated tests. No app-data clear was run for this update.
- When a suggestion is pending, the pinned action reads Apply & Save and explicitly confirms that category on saving. This prevents a displayed suggestion from being silently dropped while retaining explicit confirmation. This final refinement is regression-tested and included in the final APK installed on Infinix without clearing data. No commit/push.


## Readiness audit of #11-#15

Current suite:62 tests pass, analyze succeeds with24 Material deprecation infos,
no errors/warnings. No product code changed in this audit. Android #11-#13 are
ready on the tested scope; Apple execution remains unverified.

#14 is NOT ready to close. The new Apply & Save path uses _pendingCategory
inside _save and closes directly, bypassing _selectCategory and its scheduled
history check. Reproduced in ignored audit_shortcut_test.dart: Dinner/PHP900,
five earlier same-wallet Food entries, seed suggestion, Apply & Save -> saved
[Food] Dinner with ZERO analyzeTransaction calls. Existing chip-confirmation tests
pass but do not cover this shortcut's warning behavior. Keep local saving
non-blocking when fixing; do not treat a pending network request as save failure.

#15 is NOT implemented: AppShell has no Insights action and there is no
insights_sheet.dart. Typed insights models/client exist, but the sheet, location
picker/client, fresh-data refresh and empty/offline UI acceptance are unfinished.
No push or device mutation performed by this audit.

## PR #16 review and handoff reconciliation — 13 December 2026

This checkpoint supersedes the earlier baseline's statement that #14 is unfixed and #15 is absent. Source reviewed: implementation commit `af771b6` from `ken/dev`, reconciled with `remaining-work` (`afb7162`).

- Source review confirms provisional suggestion history checks, category preservation, stale-response guards and pinned spending feedback. The Insights action/sheet and bounded typed locations catalog are present. Immediate Save remains non-blocking and may precede the debounced check.
- Independent rerun: `flutter test --concurrency=1 --reporter expanded` passed all **92 tests**, exit 0. An initial parallel run and the first serial attempt hit Dart out-of-memory crashes; the five expense-entry tests then passed separately and the final complete serial run passed in about 25 seconds. These initial crashes are environment/runtime evidence, not silently discarded passing runs.
- Independent rerun: `flutter analyze --no-fatal-infos` returned exit 0, **26 Material deprecation infos, no errors or warnings**. No product changes were needed for this reconciliation.
- `REMAINING_WORK.md` was removed as requested; `docs/project/HANDOFF.md` retains the implementation checkpoint, pending checks and independent AI evaluation/calibration plan. Its local Markdown links and code-fence balance were checked. `docs/project/ISSUES.md` now points to the retained handoff.
- The PR author's 38 passing backend tests and Android debug build remain author-reported evidence; neither was rerun for this documentation-only reconciliation. No training, model/policy replacement, deployment or phone mutation occurred.
- Still pending: physical Infinix shortcut and Insights/unavailable checks; Apple runtime checks; hosted memory/cold starts; independent PH evaluation, calibrated score evidence and empirical warning-usefulness validation. The draft PR is not certified ready to merge solely by these automated checks.

## Common PH expense-name suggestions — 13 December 2026

Commit `c1a5f9c` on `ken/dev` (PR #16) adds a built-in list of common Philippine expense names, `CategoryMemory.commonNames` (about 230 names across all ten categories).

- Smart Tag precedence is now: exact normalized saved manual preference -> built-in clear meal names -> exact common PH expense names -> hosted classifier. Examples: Meralco bill -> Utilities & Housing, Globe load -> Communication, Beep load and Jeepney -> Transport, Netflix -> Entertainment, Biogesic -> Health, Tuition fee -> Education, Gupit -> Personal Care.
- Matching is exact on the whole normalized description, as for meal names. `Meralco bill for lola` goes to the classifier. No substring rules.
- Names with an unsettled category are left out on purpose: water refill, pet food, laundry, PhilHealth, SSS, Pag-IBIG, maintenance, bare `load` or `gas`.
- The form shows `Common expense name. Tap to apply.` with no confidence value. The suggestion makes no classifier call and still needs confirmation. A saved manual choice overrides it. These matches are not model confidence observations and must stay out of classifier calibration.
- Motivation: a read-only probe of the hosted classifier found low confidence on PH billers, transport cards and food words. The list covers clear cases without retraining or changing the model.
- Verification: `flutter test` passed all **96 tests** (new: one name per category, exact-only and excluded names, every value in `keeprCategories`, saved choice overrides a common name, form caption without API call). `flutter analyze --no-fatal-infos`: 26 Material deprecation infos, no errors or warnings. Not yet checked on the emulator or the Infinix phone.

## PR #16 review and verification — 16 December 2026

- GitHub showed one merge conflict in the README between PR head `01d5edd` and `main` at `37c0a72`. The reconciled README covers Smart Tag, its model and evaluation, the personal spending rule, and the category data used by Insights. GitHub issues #14 and #15 are closed. The PR had no inline review threads. [PR #16](https://github.com/Xandrex17/Keepr-CS414/pull/16)
- The PR comments record the Android emulator's provisional warning and Apply & Save flow, Insights and offline Retry, and exact common Philippine expense-name suggestions. They used earlier revisions `af771b6` and `e4fe656`. [Warning and Insights check](https://github.com/Xandrex17/Keepr-CS414/pull/16#issuecomment-7673999037) · [Common-name check](https://github.com/Xandrex17/Keepr-CS414/pull/16#issuecomment-7674975899)
- The spending history chart now scales its vertical axis to include the median of the eligible history when that median exceeds every displayed amount. A new widget test reproduces that case and verifies the line stays within the plot. Spending-warning thresholds and saved amounts use their existing calculations.
- The resolved checkout passed **97 Flutter tests** and **38 backend tests**. Flutter analysis reported 29 Material-import deprecation infos with zero errors or warnings. The Android debug APK built successfully. The deployment preflight matched the bundled classifier hash and pinned scikit-learn version without training.
- The hosted health route returned `smart_tag`, `model_loaded: true` and the bundled classifier hash. One observed health request took 37.9 seconds. A follow-up synthetic prediction took 1.0 second and returned Food with confirmation required. Server idle state was unavailable, so these are request observations. They leave controlled cold-start and memory measurements open.
- Physical Infinix and Apple runtime checks remain open. No physical Android device was connected during this review.
