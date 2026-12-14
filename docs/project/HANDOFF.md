# Keepr technical handoff: issues #14, #15 and AI reliability

Prepared: **2026-12-13, Asia/Manila**. Audience: the teammate implementing the remaining Flutter work and the member owning AI evaluation.

The original preparation of this handoff was documentation-only: no product edits, retraining, push, deployment, GitHub issue edits or phone-data changes. The PR checkpoint below records subsequent implementation and documentation reconciliation; the original baseline follows it as historical context.

## PR #16 checkpoint — 2026-12-13

This checkpoint supersedes the original baseline's statements that #14 is unfixed and #15 is absent. The original technical plan and AI evaluation proposals below remain as historical implementation guidance; their baseline line numbers refer to commit `6d0b8e8`.

- [PR #16](https://github.com/Xandrex17/Keepr-CS414/pull/16), source `ken/dev`, contains implementation commit `af771b6`. The documentation reconciliation merges `remaining-work` so its removal of `REMAINING_WORK.md` is preserved. This file is the retained handoff; do not recreate the superseded document.
- Source inspection confirms `_checkCategory` resolves confirmed or provisional suggestions, `_categoryHistory(String category)` scopes history, and `_smartTag` schedules checks for both local and hosted suggestions. `_scheduleSpendingCheck` captures request values, rejects late results and reuses an identical completed check. `_spendingFeedback` is pinned above the actions. Save still does not wait for the 500ms debounce or network; an immediate save can precede any warning.
- `lib/widgets/insights_sheet.dart` now exists with `showInsightsSheet`, `InsightsSheet` and `insightsScope`. The Home-only action, typed `fetchLocations` and `LocationCatalog` are implemented. The sheet scopes current wallet data, handles loading/failure/Retry, and distinguishes user spending from benchmark fallback.
- Implementation choices recorded by the PR author: This month is the device-local calendar month to date; All time includes all past/present entries; both exclude future entries. Only spent categories appear for live data. Group wallets use recorded totals. These are PR implementation choices, not evidence of prior user approval; product review can still request a change.
- PR author reports 92 passing Flutter tests, 38 passing backend tests, analysis with no errors/warnings and a successful Android debug build. Independent review verification is recorded at the end of `backend/QA_REPORT.md`; do not confuse author-reported results with rerun results.
- Still open: Infinix shortcut and Insights/unavailable checks, Apple execution, hosted memory/cold-start measurements, and the independent AI evaluation/calibration/warning-usefulness work in sections 7–9. No model was retrained or score recalibrated by this PR.
- The PR remains a draft pending physical-device checks. Updating its source branch does not merge it into `main` or certify issue closure. All original implementation checklists below must be interpreted against this checkpoint and fresh evidence.

## 1. Starting point and evidence labels

| Item | Observed starting state |
| --- | --- |
| Local branch | `codex/smart-tag-remaining-work` |
| Local HEAD | `6d0b8e849776075c54486e8f67be9cba19183d01` |
| Configured origin | `https://github.com/Xandrex17/Keepr.git` |
| Canonical issue repository | Browser redirects the old issue URLs to `Xandrex17/Keepr-CS414`; do not change remotes based on this document alone. |
| API configuration | `lib/config/api_config.dart`: default `https://keepr-intelligence-api.onrender.com`, overridden by `KEEPR_API_URL`. No new hosted requests were needed for this handoff. |
| Classifier SHA256, freshly checked | `86d25a9c254447d19b4e1fedb118758315ec14ee4520e6a94c411d736be41975` |
| Existing tracked changes | Linux generated plugin registrant `.cc`/`.h` and `generated_plugins.cmake`; macOS `GeneratedPluginRegistrant.swift`; Windows generated plugin registrant `.cc`/`.h` and `generated_plugins.cmake`. These existed before this handoff. Preserve them and exclude unrelated generated noise from implementation diffs. |

Evidence labels used here:

- **Verified:** inspected in current local source/artifacts or the live GitHub issue pages while preparing this document. Source inspection establishes code behavior, not a new successful device run.
- **Historical:** prior test runs, audit reproductions and device/deployment reports. They retain their stated scope and must be rerun after implementation.
- **Proposal:** a recommended design, target or work sequence. It is not an existing feature or approved accuracy claim.
- **Unresolved:** a product, ownership or release decision that the implementation owner must record explicitly.

Line references below refer to the starting snapshot and may move. Function/class names are the primary lookup keys. Run `git status --short` and inspect the current branch before editing.

## 2. GitHub issue descriptions and discussion inspection

Read directly in the browser on 2026-12-13:

- [Issue #14: non-blocking spending anomaly warning](https://github.com/Xandrex17/Keepr-CS414/issues/14). The body requests an expense-only, theme-aware warning above Discard/Save when `is_anomaly` is true; switching to income or checking a normal amount clears it; Save stays clickable. Author shown: `jimcsy`. Status shown: Backlog. No assignee or linked development branch/PR was shown.
- [Issue #15: Insights action and modal](https://github.com/Xandrex17/Keepr-CS414/issues/15). The body requests `Icons.insights_outlined` on Home only; an Insights sheet using `fetchLiveInsights`; source identity, spend/top category, PSA comparisons across 138 locations, World Bank CPI and estimated effect; unavailable/Retry behavior; refresh when reopened; passing Flutter tests. Author shown: `jimcsy`. Status shown: Backlog. No assignee or linked development branch/PR was shown.

**Verified discussion scope:** both visible Activity sections contained the author's label-addition event and no discussion comments. There are no comment-derived decisions to quote. This is a public browser inspection, not an authenticated API export or a claim about inaccessible activity. Web lookup failed and `gh` was unavailable; browser navigation succeeded. The GitHub connector was discoverable but not installed; nothing was installed for this task.

The remote #14 description predates the more specific personal-history flow and shortcut defect recorded locally. Use [ISSUES.md](ISSUES.md), this handoff and the current source to understand that extension; do not describe it as a GitHub comment agreement. The final sections of [backend/QA_REPORT.md](../../backend/QA_REPORT.md) supersede earlier readiness statements in that same file.

## 3. Architecture, dependencies and boundaries

```text
Flutter local SQLite/state -> TransactionForm
  explicit Smart Tag tap
    -> exact saved manual preference -> exact meal-name seed
    -> exact common PH expense name -> hosted classifier
  spending check -> previous same-wallet/category expenses -> predict(selected_category)
  explicit confirmation/save -> caller -> SQLite -> optional device category memory

Home AppBar -> proposed Insights sheet -> scoped real local transactions
  -> typed intelligence client -> POST /api/ds/analyze-live
  -> PSA FIES 2023 + World Bank annual PH CPI
```

| Layer | Exact reference and responsibility |
| --- | --- |
| Form | `lib/widgets/transaction_form.dart`: `_TransactionFormState`, `_smartTag` (~291), `_selectCategory` (~158), `_categoryHistory` (~169), `_scheduleSpendingCheck` (~187), `_spendingNotice` (~225), `_pendingCategory` (~515), `_save` (~518), `_close` (~546), `dispose` (~478). |
| API client | `lib/services/keepr_intelligence_service.dart`: `analyzeTransaction` (~35), `fetchLiveInsights` (~81), `_post<T>` (~116). Owns PHP conversion, HTTP, timeout, cancellation and strict parsing. |
| Models | `lib/models/intelligence.dart`: `keeprCategories`, `AiPredictionResult.fromJson` (~44), `CategoryBenchmarkItem`, `MacroBenchmark`, `InsightsSource`, `InsightsResult.fromJson` (~171). |
| Personalization | `lib/services/category_memory.dart`: `CategoryMemory.suggest` (~58), `remember` (~74), `_normalize`; exact matches, 500-description bound. |
| App state | `lib/state/keepr_state.dart`: `wallets`, `transactions`, `selectedId`, `visible` (~75), `preferredEntryWalletId`, `addTransaction` (~124), `updateTransaction` (~160). Memory writes follow successful explicit manual expense saves. |
| Entry points | `lib/app_shell.dart`: `_AppShellState.build`, currently a title-only AppBar; add/save caller. `lib/screens/home_screen.dart`: `HomeScreen._edit` handles edits. `lib/widgets/insights_sheet.dart` does not exist. |
| Category storage | `lib/utils/category_tags.dart`: `categoryFromName`, `stripCategoryTags`, `nameWithCategory`. One internal `[Category]` prefix; no SQLite schema migration needed. |
| Predict API | `backend/main.py`: `PredictRequest` (~152), `PredictResponse` (~190), `predict` (~223), `load_artifacts` (~66), `health` (~206). |
| Warning algorithm | `backend/ai_runtime.py`: `_iqr_stats`, `check_personal_anomaly`; deterministic personal-history/allowance rules. |
| DS API | `backend/ds_routes.py`: `get_ds_locations` (~79), `AnalyzeLiveRequest`, `post_ds_analyze_live` (~153). `backend/ds_pipeline.py`: `resolve_location`, `resolve_decile`, `extract_category_from_name`, `get_region_benchmarks`. |
| CPI | `backend/macro.py`: `get_macro_benchmarks` (~97), `compute_inflation_erosion` (~133). |
| AI evaluation | `backend/evaluate_independent.py`: `load_existing_normalized_descriptions`, `parse_input_file`, `evaluate_partition`, `main`. `backend/model_evaluation.py`: `wilson_lower_bound`, `suggestion_statistics`, `select_confidence_policy`, `evaluate_classifier`. |
| Training, future separate work | `backend/train_models.py`: `prepare_expenses`, `split_expenses`, `build_classifier`, `assert_disjoint`, `train`. `backend/localization.py`: `fit_with_local_weight`, `choose_localization_weight`. Do not run training to implement #14/#15. |

Dependencies already declared in `pubspec.yaml`: Dart `^3.13.2`, Flutter, `http ^1.6.0`, `provider ^6.1.5+1`, `shared_preferences ^2.5.6`, `sqflite ^2.4.6`, `intl ^0.20.3`; tests use `flutter_test`. Preserve the lockfile-resolved versions unless an implementation requires a reviewed change. Backend uses Python 3.12 with the pins in `backend/requirements-runtime.txt`, notably scikit-learn 1.10.0; training/report tools are in `requirements.txt`, test dependencies in `requirements-dev.txt`. The local usable interpreter is `backend/.venv312/Scripts/python.exe`; the default system Python is a different version. `backend/verify_deployment.py:verify` checks version compatibility and trusted model/policy loading without training.

For future Insights UI implementation, apply the installed `frontend-design` skill as preserved in this handoff, retaining Quicksand, indigo/lavender, rounded surfaces and existing theme tokens. This documentation task does not implement UI or apply that skill.

Preserve these invariants:

- Local amounts are integer centavos. Literal input `100`, `120.10`, `100.00` means those peso amounts. Convert only at the API boundary; do not reinterpret existing SQLite values.
- Classification is explicit-tap only; suggestions require a chip confirmation or clearly labeled Apply & Save. A provisional warning check must not silently confirm the category or train memory.
- Latest successfully saved manual preference wins over exact meal seeds, then exact common PH expense names (`CategoryMemory.commonNames`), then hosted classification. No substring rules such as treating `Dinner table` or `Meralco bill for lola` as a seed match. Local matches have source captions (`Your saved category`, `Common meal name`, `Common expense name`), not fabricated model confidence.
- Names whose category the team has not settled stay out of `commonNames` and go to the classifier: water refill, pet food, laundry, PhilHealth, SSS, Pag-IBIG, maintenance, bare `load` or `gas`. Add a name only when it clearly belongs to one category; never add substring rules.
- Never learn from discarded/failed saves, income, or accepted automatic suggestions. Keep memory local and bounded; it is not hosted retraining.
- Save/Discard remain pinned and usable with keyboard/small screens. Network requests never become a prerequisite for local saving.
- Do not infer an allowance from balance, use PSA regional totals as personal anomaly fences, reset the user's phone, or alter unrelated transactions.
- Shared ten categories remain unchanged: Food; Utilities & Housing; Transport; Communication; Health; Education; Shopping & Clothing; Entertainment; Personal Care; Others.
- Keep the AI submission boundary separate from the DS submission described in README/PRD. Coordinate DS API contract changes with its owner.

## 4. Issue #14: confirmed defect and implementation proposal

### Verified code path

`_selectCategory` schedules a spending check. `_categoryHistory` selects positive expenses strictly earlier than `_when ?? DateTime.now()`, same wallet and confirmed `_category`, excludes the edited ID, sorts newest first, and takes 1,000. `_scheduleSpendingCheck` requires `_category != null`, positive amount, a nonempty name and five historical entries, then waits 500ms and calls `analyzeTransaction(selectedCategory: _category, historyAmountCents: history)`.

`_smartTag` returns after a local suggestion or stores a hosted suggestion; neither branch schedules a provisional spending check. `_save` uses `_category ?? _pendingCategory`, returns `TxInput` through `_close`, and `_close` cancels/invalidate checks. Consequently Apply & Save can store a tag without any history check. Hosted classification also omits history, so a classifier request is not proof that spending was checked.

**Historical reproduction:** five earlier Food expenses, Dinner at PHP 900, Smart Tag local seed, Apply & Save -> `[Food] Dinner` saved with zero `analyzeTransaction` calls. Recorded in the final QA audit and preserved in this handoff; the audit script is ignored, not a maintained regression test. The bypass is independently visible in current source; this handoff did not rerun the phone reproduction.

### Proposal: check a provisional category while retaining explicit confirmation

1. Add the exact shortcut regression before changing behavior, using a fake clock/service and five prior PHP 150 Food entries. Extend the service spy to capture request category/history and distinguish classification calls from warning calls.
2. Let history selection accept an explicit effective category, rather than reading only `_category`. Resolve the warning candidate as confirmed category first, otherwise the current valid local/hosted suggestion. Do not assign that provisional value to `_category` or `_rememberCategory`.
3. Schedule a warning check whenever either local or hosted Smart Tag produces a valid suggestion. Preserve the existing debounced path for manual/confirmed category changes. A local seed still needs no classifier inference; eligible history may now generate a separate warning request. Adjust old tests that assumed local suggestions always make zero API calls to distinguish no-history classification from eligible-history warning checks.
4. Capture an immutable request snapshot: description, centavos, wallet ID/type, effective category, expense date/cutoff and history. Increment a generation token on any relevant change. After awaiting, require mounted, not closing, matching generation and matching scope before presenting a result. Preserve the selected category even if the response contradicts it; the client already rejects that mismatch.
5. Show eligibility/pending state immediately when a check is scheduled, including its debounce window. Label a provisional result as applying to the proposed category. Distinguish checked-normal, insufficient-history, pending and unavailable; silence alone is not proof of a successful check. Avoid implying a check completed when `anomaly_detection_enabled` is false.
6. Keep Apply & Save as explicit confirmation and immediate local saving. Start the eligible check when the suggestion becomes visible, not after closing. A user who immediately saves can legitimately leave before the result arrives: never promise guaranteed pre-save warning delivery without blocking. Test and document this distinction. Do not add a mandatory network wait or an extra confirmation dialog.
7. On chip confirmation, reuse a still-valid provisional result or reschedule safely; do not unnecessarily duplicate an identical request. On manual override, clearing category, amount/name/date/wallet/type change, invalidate the prior result/timer. On close/dispose, ignore late completions.
8. Inspect `_spendingNotice` placement: it currently sits inside the scrolling content while actions are pinned outside. Ensure warning/status visibility near the actions at 320px, with keyboard and large text; move or adapt the notice using theme tokens if needed.

### Required regression matrix

| Scenario | Required result |
| --- | --- |
| Five PHP 150 Food rows; Dinner PHP 900; seed -> Apply & Save | Candidate Food triggers eligible warning check; completed result visible before delayed Save; saved name `[Food] Dinner`, amount 90000 cents, `rememberCategory == false`. |
| Same shortcut, immediate Save before debounce/response | Save succeeds once with no wait; stale result cannot update closed UI. Do not assert a completed request or warning for this instant-save case. |
| Remembered preference -> shortcut | Warning history uses remembered category, not a seed's Food category; accepted automatic suggestion does not rewrite memory. |
| Hosted suggestion -> shortcut | Separate classifier and warning requests; warning request supplies the effective selected category and correct history. |
| Chip confirmation and manual category selection | Existing warning behavior preserved; no silent category replacement or duplicate saves. |
| Normal PHP 150 with eligible history | Checked-normal clears a previous warning and is distinguishable from unavailable/not checked. |
| Four entries, income, nonpositive rows, other wallets/categories, uncategorized rows | Do not count ineligible history toward five; income never checks. |
| Edit, equal/future timestamps and historical date selection | Exclude edited row; only strictly prior expenses qualify; date change invalidates results. |
| More than 1,000 eligible rows | Latest 1,000 only, correct centavo-to-PHP conversion. |
| Input changes and out-of-order responses | Old success/failure cannot restore warnings or hide current status. |
| Timeout, null, malformed or contradictory response | Accurate unavailable status, selected category retained, Save enabled. |
| Discard/dispose during check; narrow light/dark, keyboard, large text | No late UI update, memory learning, overflow or unreachable actions. |

Test homes: `test/spending_warning_test.dart`, `test/smart_tag_form_test.dart`, `test/category_memory_test.dart`, `test/keepr_intelligence_service_test.dart`. Existing helpers include `openForm`, `fill`, `tapVisible`, `StubService` and warning fixtures; the current shortcut test in `category_memory_test.dart` verifies saved tagging, not eligible-history warning coverage. Keep standalone meal and memory tests with insufficient history asserting no unnecessary API request.

**#14 acceptance:** all above paths have passing automated evidence; no category is silently confirmed; warning calls receive the right history/category; saved local behavior stays independent of network; a completed eligible check has visible correct status; the immediate-save limitation is stated honestly; final physical Android check preserves the user's data.

## 5. API contracts the implementation must preserve

### HTTP behavior shared by mobile requests

`KeeprIntelligenceService` accepts injected clients and timeout durations greater than zero and at most three seconds. `_post` uses JSON and an abortable request with one deadline covering headers and body, returns null on non-200/Exception/invalid JSON or model parsing, closes internally created clients and leaves injected clients caller-owned. There are no automatic retries or startup requests. Add bounded GET support for locations with equivalent validation, cancellation and ownership behavior; do not use an unbounded convenience GET or change `_post` behavior incidentally.

### POST `/api/ai/predict`

Example spending check, PHP at the wire boundary:

```json
{
  "name": "Dinner",
  "amount": 900.0,
  "wallet_type": "solo",
  "selected_category": "Food",
  "history_amounts": [150.0, 150.0, 150.0, 150.0, 150.0]
}
```

- `PredictRequest`: name length 1..120, strips category prefix and rejects an empty result; finite nonnegative amount; wallet type solo/group; optional canonical `selected_category`; optional finite nonnegative `history_amounts` capped at 1,000; optional finite nonnegative `allowance_php`. Flutter form saves require positive amounts even though the API accepts zero.
- Selected category returns `action: "manual"`, matching category and `confidence_kind: "manual_choice"`, with `confidence: 1.0`. That 1.0 is an authority marker, not classifier accuracy. A provisional warning request can use this category-lock contract without claiming the user already confirmed the UI suggestion.
- Classification without selection returns `suggest` with a category and `requires_confirmation: true`, or `choose_category` with null category. `confidence_kind: "model_score"` is an informational, uncalibrated score.
- All responses carry `category`, `action`, `confidence`, `is_anomaly`, nullable `alert`, `deployment_enabled`, `anomaly_detection_enabled`, `release_stage`, `requires_confirmation`, `confidence_kind`.
- Five PHP 150 values give Q3=150, IQR=0, upper fence=225. PHP 900 warns; equality with the fence does not warn (`>`). With nonzero IQR use Q3 + 1.5 IQR. A positive explicit allowance can warn with fewer than five history entries; mobile currently supplies no inferred allowance.
- API validation errors are 422; unavailable artifacts produce 503, including selected-category requests under the current model-loaded guard. Global health `anomaly_detection_enabled: false` means no request-specific history exists there; inspect prediction metadata for individual checks.

### GET `/api/ds/locations` — mobile method/model still to implement

Response from `get_ds_locations`:

```text
count: integer
default_region: string                 # PHILIPPINES
default_decile: string                 # All Income Groups
income_deciles: string[]               # All Income Groups + 1st ... 10th Decile
locations: string[]                    # current dataset: 138 entries
```

Proposal: add typed `fetchLocations` and a catalog model in the existing service/model files. Validate nonempty unique lists, count consistency, known defaults contained in their lists, and string types. Bound the request by three seconds and a documented reasonable payload/list cap (proposal: 256 KiB body, 1,000 locations and 32 deciles). Check streamed bytes if implementing a true body-size bound, rather than only after reading an arbitrary body. Test malformed catalog, excessive size/count, timeouts and injected-client ownership. Display the complete API-provided catalog; do not hardcode a partial regional list. Current 138/11 counts are dataset checks, not a reason to crash on a future valid catalog revision. Preserve canonical submitted values, including source footnote/hierarchy markers and accented names; a friendlier display label must retain its canonical ID.

### POST `/api/ds/analyze-live`

`fetchLiveInsights(transactions:, wallets:, region:, decile:)` already exists. Example:

```json
{
  "region": "PHILIPPINES",
  "decile": "All Income Groups",
  "transactions": [
    {"name": "[Food] Lunch", "amount": 150.0, "type": "expense", "timestamp": "2026-12-13T04:00:00.000Z", "wallet_type": "solo"},
    {"name": "Allowance", "amount": 1000.0, "type": "income", "timestamp": "2026-12-12T04:00:00.000Z", "wallet_type": "solo"}
  ]
}
```

- Client resolves each transaction's wallet by ID; missing wallet or duplicate wallet IDs fail rather than assuming solo or dropping transactions. Converts cents to PHP and timestamps to UTC ISO-8601. Preserve tagged names for category extraction.
- The backend does **not** filter by wallet, reporting dates or timezone. Scope the transaction list in Flutter first. Income contributes to income total only, never expense shares. Untagged names use the DS alias mapping; unmatched names map to Others. Insights does not call the classifier to recategorize saved rows.
- Response: `source` (live/dataset_fallback), `region`, `decile`, `total_expense_php`, `total_income_php`, canonical `top_category`, `category_comparison[]`, `inflation_erosion_php`, `real_value_php`, `macro`.
- Each comparison row: `category`, `user_spend_php`, `user_share_pct`, `psa_benchmark_pct`, `variance_pct`. Variance is the difference in **percentage points**. Live responses currently include only categories with recorded spending; do not assume ten rows. If a ten-row presentation is wanted, specify an additional benchmark request/contract rather than inventing missing benchmark percentages.
- Zero total expenses, including income-only or zero-amount inputs, returns `dataset_fallback`, zero personal expense/shares, preserved income total, and a benchmark top category. Never present that top category as the user's top category.
- `macro`: `ph_cpi_inflation_pct`, integer `cpi_year`, `is_cached_fallback` are parsed by the typed client. Backend also includes country/indicator/history. CPI may be negative; parsing must not assume only positive inflation.
- Unsupported location/decile is 400; invalid transaction fields are 422. The mobile service returns null for either. GET `/api/ds/insights` is a different schema with a PHP 360,000 sample annual budget; do not use it as personal totals or parse it as the POST response.
- `macro.is_cached_fallback` can mean stale previously fetched data **or** a bundled fallback. It does not identify an offline cache of the user's wallet Insights. A successful response with `source: live` means real wallet input, not necessarily fresh World Bank data.

## 6. Issue #15: implementation sequence and acceptance

**Verified:** no Insights action in `AppShell`, no sheet file, and no typed locations method/catalog. Typed live Insights and response models are present.

### Proposed implementation

1. Add the catalog request/model and meaningful parsing/deadline tests first. Let catalog failure show a recoverable selector-unavailable state; defaults may still request Insights if clearly labeled. Do not replace missing catalog data with a fabricated partial list.
2. Add an accessible Insights IconButton with tooltip/semantic label in `AppShell.build`, only when `_index == 0`. Open a scrollable, safe-area modal sheet in the app's visual language; inject the service/clock or otherwise make state and date boundaries testable.
3. Resolve scope from `KeeprState.selectedId` (`null` = All Wallets), `transactions`, and `wallets`. `visible` handles wallet filtering only; it does not implement a reporting period. Do not confuse `preferredEntryWalletId` (new-entry convenience) with the selected reporting wallet.
4. Record the reporting-period decision before coding it. Proposal: This month plus All time; monthly interval is local calendar month start inclusive to next month start exclusive, then serialize selected rows to UTC. Define the policy for future-dated entries explicitly. Test midnight, month/year rollover and UTC conversion. Do not hardcode Asia/Manila into app behavior merely because this handoff uses that timezone.
5. Send the real scoped list through `fetchLiveInsights`. Keep Philippines/All Income Groups as the initial comparison defaults, with advanced location and decile controls secondary. Selectors use the API catalog's exact values.
6. Use request generations keyed to wallet, period, region and decile. Filter changes invalidate old results immediately; close/dispose ignores late completions. Reopen reads fresh app state after add/edit/delete. Avoid retaining an old scope's results under new labels during loading/failure.
7. Render expense total, income if included in the design, actual top category for live positive expense data, and budget shares beside PSA FIES 2023 household expenditure benchmarks. Explain these are comparison shares, not personalized limits or anomaly thresholds. Group-wallet input amounts remain recorded wallet totals; do not divide by member count without a new reporting decision.
8. For no expenses, present an empty personal state and explicitly labeled benchmark information. For no wallets, do not invent a wallet. A null response shows unavailable/Retry with the chosen scope retained. `dataset_fallback` is a successful benchmark response, not proof the device is offline.
9. CPI display includes year and fallback indication. Backend computes `erosion_php = amount * annual_rate / 100` and `real_value_php = amount / (1 + annual_rate / 100)`; they are different quantities and are not necessarily additive complements. Label as an illustrative annual-rate comparison applied to the selected amount, not money actually lost this month. Do not silently prorate annual inflation or promise household-specific inflation.
10. Audit parser/display integrity. Existing `InsightsResult.fromJson` does not reject duplicate comparison categories or require every category. If strengthening validation, add contract tests and do not require ten rows when the current live API intentionally returns fewer. PSA source shares can have rounding/source irregularities (historically IFUGAO 1st decile sums to 101.6%); do not silently normalize source figures or reject them merely for not summing to exactly 100%.

### Required tests and acceptance

| Area | Required evidence |
| --- | --- |
| Entry point | Home-only action, correct accessible name; Wallets has no Insights action. |
| Scope | Selected wallet vs All Wallets, income/expense distinction, correct wallet types, month boundary and All time policy; no missing-wallet assumptions. |
| Units | Stored 15000 cents -> PHP 150.00 once; fixture totals/shares/percentage-point variance match request scope. |
| Catalog | Complete API list, accented/marked identifiers, valid deciles/defaults; malformed/duplicate/count mismatch/oversized/unavailable catalog handled. |
| Source identity | Live positive expenses vs empty, income-only, no-wallet and dataset fallback; benchmark top category never attributed to user. |
| Lifecycle | Rapid filters with out-of-order replies, dismissal during request, Retry; reopen after add/edit/delete uses fresh data. |
| Macro | Correct CPI year/fallback label, negative CPI, annual interpretation and distinct formulas; no invented freshness claim. |
| Failure | HTTP 400/422/503, timeout, malformed JSON/model, missing fields and null result have stable recoverable UI; local CRUD remains available. |
| Layout | 320px/light/dark, large text (proposal: 2x), keyboard/safe area, long location/category names and scrollability; no overflow or inaccessible Retry/selectors. |

Add `test/insights_sheet_test.dart` (proposed) and extend `test/keepr_intelligence_service_test.dart`; cover AppShell visibility with a suitable widget test. Use deterministic mocked HTTP/fixtures for correctness, not a hosted endpoint dependency in unit/widget tests. **#15 closes only after the UI and its state/failure paths pass**, not because a typed client or API already exists.

## 7. AI reliability: baseline and limitations

These are **verified saved artifact contents**, not freshly rerun model evaluation:

| Saved evidence | Result | Permissible interpretation |
| --- | --- | --- |
| `artifacts/metrics.json:primary_test` | Synthetic-source HF test n=6,909; accuracy 99.23%, macro F1 99.32% | Performance on that source distribution, not Philippine production accuracy. |
| `classification_policy.json:validation_results` | Curated PH validation n=120; 94 accepted correct, 26 abstained; 78.33% coverage; Wilson lower endpoint 96.07% | Threshold-selection evidence on curated examples, not independent calibration. |
| `metrics.json:localization.fresh_holdout` | n=100; 74 accepted, 70 correct, 4 incorrect, 26 abstained; accepted accuracy 94.59%, Wilson lower endpoint 86.91% | Previously exposed development regression despite the field name `fresh_holdout`; artifact explicitly says it is no longer a new blind test. |
| `metrics.json:user_round2` | 48/49 accepted correct (97.96%) in the recorded user round | Training-exposed learned-example regression; not independent deployment evidence. |
| Anomaly evaluation | Artifact says not empirically evaluated by classifier evaluation | IQR/allowance warnings have no measured real-world anomaly accuracy. |

Current policy threshold is `0.5262604286304396`, uses the category-evidence filter in `backend/prediction_policy.py`, and retains `deployment_enabled: false` in the saved validated policy. `smart_tag_release.json` separately enables confirmation-required suggestions. This separation is intentional: enabling Smart Tag does not establish independent validation. Do not flip the saved validated flag simply to make the project appear ready.

The model is word (1,2) + character `char_wb` (2,4) TF-IDF with balanced Logistic Regression. Fitting includes 480 PH examples. Existing normalized deduplication does not eliminate near-duplicate templates, shared merchant vocabulary or same-author bias. Saved scores are uncalibrated model outputs; manual-choice 1.0 and local preferences/seeds are not model confidence observations.

**Score interpretation:** the earlier 72/100 was a subjective engineering readiness assessment with no frozen scoring rubric. It is not measured AI accuracy and must not be compared numerically with a new rubric as if performance rose by a known amount. Completing #14/#15 improves integration and usability; it does not by itself improve classifier accuracy or calibrate probabilities.

## 8. Proposed measurable AI evaluation and calibration gates

All numerical targets below are **proposals for the owner to preregister**, not existing results or guarantees. If evidence is missing, record the gate as unmeasured/failed; do not substitute the synthetic or exposed sets. Keep the confirmed editable suggestion flow while evidence is insufficient.

### A. Data, labels and blind evaluation protocol

1. Gather consented, anonymized PH expense descriptions from multiple contributors/users distinct from the current corpus author. Include actual terse/Taglish entries, local merchants, misspellings, payment-only descriptions, ambiguous words such as maintenance, and all ten categories. No private raw bank/receipt data in public artifacts; record source/consent and safe IDs.
2. Separate clear canonical categories from genuinely insufficient-context examples labeled `choose_category`. Use two independent human labelers, adjudicate disagreements without viewing model predictions, and report agreement and ambiguity rate. Do not force an uncertain description into a convenient category.
3. Compare against all historical fitting, validation, evaluation and round-two examples, **plus the HF source partitions**. Remove exact normalized overlaps and review near duplicates/templates. The current overlap loader covers PH corpus/round-two entries but does not load the HF descriptions; hashes alone cannot prove absence of example overlap.
4. Create development, calibration, threshold-selection and blind final-test partitions before fitting/tuning. Use contributor/user groups for splits and audit merchant/template-family overlap; include a separate unseen-merchant challenge slice. Save stable IDs, split manifests, group counts and dataset hashes. A row-random split is insufficient evidence of cross-user generalization.
5. Freeze model/preprocessing/calibrator/evidence gate/threshold/software versions before final predictions. Keep blind labels with a teammate evaluator. Report the blind result once. If it informs another candidate or threshold, retire it to regression and obtain a new final test for the next claim.
6. Proposed minimum final-test support: **500 clear descriptions, at least 30 per category, 100 additional ambiguous descriptions and 20 independent contributors**, with a declared sampling strategy. Broad collection may require more than one member's curated list. Publish class/group counts; balanced challenge results and deployment-like frequency results must be reported separately. These minima do not establish population representativeness.

### B. Classifier/abstention gates

Report top-1 accuracy, macro F1, per-category precision/recall/F1/confusion matrix on clear rows; accepted-correct/accepted-total accuracy, clear-input suggestion coverage, abstention rate, and ambiguous false-suggestion rate for the complete suggestion policy. Include all ambiguous false suggestions as errors in overall accepted accuracy.

| Proposed release gate | Definition |
| --- | --- |
| Accepted suggestion accuracy | At least 95% point accuracy and at least 90% lower endpoint of the two-sided 95% Wilson interval, with at least 300 accepted suggestions in the blind set. |
| Useful coverage | At least 70% of clear final-test descriptions receive a suggestion, so accuracy cannot be inflated by abstaining on almost everything. Also report coverage including ambiguous inputs. |
| Category robustness | Macro F1 at least 0.85 on clear rows; every category recall at least 0.70 with at least 30 clear test examples per category. Publish support and intervals rather than hiding weak classes in a mean. |
| Ambiguity handling | At most 5% of the 100+ ambiguous final-test inputs receive a suggestion; report count, denominator and uncertainty. |
| Group robustness | Report per-contributor/language/merchant-slice results where support permits and a contributor-cluster bootstrap interval. Flag material regressions; Wilson's row-level interval alone assumes independence and is insufficient for repeated-user data. |

Freeze these rules before final testing. The existing `target_met_95pct` helper only checks point accuracy >=95% and 30 accepted cases; it does **not** implement the gates above. Passing a targeted benchmark is evidence for its declared scope, not a promise of future accuracy for every Filipino user.

### C. Calibration gates

1. Compare the unchanged classifier against candidate calibration on a separate calibration partition, never on the final test. Consider a simple calibration method first; select the method on development/selection data. Fit preprocessing/classifier on fitting data only and document any cross-validation groups. Confirm the pinned scikit-learn API before implementation.
2. Freeze bin edges and metric definitions. For clear inputs, compute top-label ECE with 10 equal-width bins: `sum(n_bin/N * abs(mean_top_score - empirical_top1_accuracy))`. Show reliability plots, bin counts and bootstrap intervals. Also report multiclass Brier score `mean(sum_k((p_k - onehot_k)^2))` and multiclass log loss using the full probability vector.
3. Proposed gate: final-test ECE <=0.05 and at least 200 clear predictions with calibrated top score >=0.80; for that high-score subset, the gap between average score and observed correctness <=0.05. Sparse bins/subsets are unmeasured, not automatically passing. Candidate Brier/log loss must not worsen by more than 0.01 absolute versus the frozen uncalibrated baseline on the same final set; report uncertainty. Do not choose among candidates after seeing final results.
4. Evaluate the **deployed selection pipeline**, not just the calibrator: recalibrate first, apply the evidence gate, then the separately selected threshold. Report accepted-only reliability alongside all-clear reliability, with sufficient support. Ambiguous inputs have no valid ten-class one-hot truth; evaluate their abstention separately rather than contaminating multiclass calibration metrics.
5. Exclude manual-choice responses and local-memory/seed matches from classifier calibration. Report their end-to-end behavior separately. Do not rename `confidence_kind` or advertise a calibrated correctness probability until the actual served score has the measured interpretation and the response contract/tests are updated.

### D. Warning usefulness and service gates

- Keep deterministic rule tests for boundaries: fewer than five references, zero/nonzero IQR, equality to fence, positive allowance, invalid references, 1,000-row limit and category isolation. Five identical PHP 150 references must give PHP 225 fence.
- For empirical warning usefulness, collect a separate consented labeled set of prior-history/candidate events, preserving chronology and separating users between tuning/test. Ground truth should reflect user-confirmed unexpected/typo-like spend, not whether the rule itself fired; an unusual legitimate expense is not automatically an error.
- Proposed support: at least 200 final events across 20 users, including 50 confirmed unusual events. Report warning precision, recall, false-positive rate and confidence intervals; proposed pilot gates precision >=0.80 and false-positive rate <=0.10. Publish recall, including a proposed >=0.60 pilot target, and failure slices. If support is missing, report unmeasured usefulness, not validated anomaly detection. Do not claim fraud detection.
- Proposed operational pilot: at least 100 warmed real-device requests per interactive endpoint on a documented representative network, >=95% successful valid responses within the existing three-second client deadline, no corrupted/blocked local saves under injected failures, and request p50/p95/error counts. Measure at least 10 separate cold wakes and report success/timeout latency separately; do not hide cold failures inside warm averages.
- Measure hosted resident memory at idle, warm inference, cold load and declared concurrent load; proposed headroom target <80% of the actual plan's memory limit. The artifact's file size does not establish RAM use. Record service plan, concurrency, runtime/hash and measurement method. These are future measurements, not deployment work authorized by this handoff.

### E. Changes needed in evaluation tooling before new claims

`backend/evaluate_independent.py` currently parses description/category only, excludes exact known PH overlaps, random-splits cleaned rows, and emits both validation and `blind_test` predictions/mistakes in one invocation. It lacks contributor groups, near-duplicate/HF checks, separate calibration/selection data, a sealed-test mode, calibration metrics and the statistical gates above. Running it repeatedly does not preserve blindness.

Proposed follow-up: add explicit manifest/group inputs and validation-only vs final-evaluation modes; validate frozen model/policy/calibrator hashes; reject conflicting duplicate labels; guard empty/under-supported/rare-label splits; emit counts/intervals/full agreed metrics; keep blind labels/results out of iterative tuning. Add meaningful tests in `backend/test_independent.py` and `backend/test_evaluation.py` for split isolation, overlap detection, ties/null thresholds, ambiguous errors, calibration formulas, minimum support and artifact identity. The current CLI may still be used for disclosed development diagnostics, never as proof of the stronger protocol.

Only after collecting and partitioning data should the AI owner investigate failure-driven training augmentation, weighting or calibration in an isolated experiment. Add new training examples to fitting only. Preserve old model/policy/metrics as a baseline, save candidates separately, and keep a rollback path. Replacing the served artifact requires renewed hash/runtime checks, API contract QA and a separate release decision. Nothing in #14/#15 requires retraining or modification of saved accuracy numbers.

## 9. Proposed readiness scorecard

Use this only after the owner adopts it. It replaces informal readiness impressions; it is not an accuracy percentage. Award each row's points only with linked evidence satisfying its gate; otherwise 0 and an explanation. Do not assign the current branch a retroactive score from undocumented assumptions.

| Evidence-backed criterion | Points |
| --- | ---: |
| Independent data, labels, group splits, overlap audit and frozen final protocol (8A) | 15 |
| Accepted accuracy, coverage and support gates (8B) | 15 |
| Category and ambiguity gates (8B) | 10 |
| Calibration gates and honest served-score semantics (8C) | 15 |
| #14 full regression/acceptance matrix | 10 |
| Warning empirical usefulness gates (8D) | 10 |
| #15 scope/source/API/lifecycle/layout acceptance | 10 |
| Real-device latency, cold-start and memory evidence (8D) | 10 |
| Reproducible artifacts, current documentation and regression checks | 5 |
| **Total possible** | **100** |

A high total cannot waive a failing data-integrity gate, broken local saving, silently applied categories or fabricated personal benchmark results. Targets can fail; record that result and retain conservative behavior rather than adjusting the rubric after testing.

## 10. Work order, ownership and unresolved decisions

Suggested delivery units, with ownership to assign explicitly:

1. **Flutter owner: #14 fix + regressions.** Depends on current client and category memory; does not depend on model work.
2. **Flutter owner: #15 catalog client + sheet + tests.** Depends on reporting scope decision and DS catalog/POST contracts. Coordinate API changes with DS owner rather than duplicating modules or changing submission ownership.
3. **AI/evaluation owner: independent dataset protocol + evaluator changes.** Start collection alongside UI work. Depends on labelers, contributor consent and a blind-test custodian.
4. **AI owner: isolated calibration/training experiments, only if needed.** Depends on separated data and frozen evaluation protocol. No production model replacement during Flutter fixes.
5. **QA/release owner: final checks and truthful documentation.** Depends on the actual final code/artifacts. A future PR should explain the final behavior and verification; pushing, merging or deploying requires its own authorized task.

Unresolved decisions to record before dependent implementation:

| Decision | Suggested default; current authority |
| --- | --- |
| Reporting period | This month with All time; proposal preserved in this handoff, not a selected user decision. |
| Calendar and future entries | Device-local calendar boundaries; explicitly choose whether All time includes future dates and whether This month means month-to-date or the full month. Proposal only. |
| Scope changes while sheet is open | Follow current Home selection, invalidate/reload if it changes; reopening must always use current data. Record exact behavior. |
| Ten-category display | Existing API returns spent categories only; choose sparse display or an explicit additional benchmark request. |
| Warning timing | Provisional precheck with immediate Save preserved; owner must acknowledge that instant Save may precede any warning. |
| AI targets and sample availability | Adopt preregistered targets above or revise before data inspection; name labelers, evaluator and dataset custodian. No target implies a promised gain. |
| Group reporting | Retain recorded total amounts initially; no implicit per-member division. |
| Release scope | Android is the historically tested target; Apple execution remains pending unless actually performed. |

## 11. Verification commands and limits

Run from repository root on the final implementation. These are instructions for the teammate, **not commands executed to implement this documentation task**:

```powershell
git status --short
flutter test
flutter analyze --no-fatal-infos
flutter build apk --debug
backend/.venv312/Scripts/python.exe -m unittest backend.test_api backend.test_training backend.test_localization backend.test_evaluation backend.test_independent backend.test_ds_pipeline backend.test_ds_validation -v
backend/.venv312/Scripts/python.exe -m backend.verify_deployment
```

Use focused suites while iterating (`flutter test test/spending_warning_test.dart`, and the new Insights tests), then the complete suite for final acceptance. `--no-fatal-infos` permits existing deprecation infos, not errors/warnings. Do not weaken tests, bypass Android build validation or run `train_models` merely to regenerate a report. The backend test suite fits small test fixtures; it should not replace the production artifact. The deployment preflight is local validation, not deployment.

**Historical execution evidence and current limitations:**

- Latest saved project handoff reports 62 Flutter tests passing, analysis with 24 Material deprecation infos and no errors/warnings, and Android debug build success. It also records the shortcut defect despite that green suite.
- The preceding review in this conversation attempted the seven-module backend command: 38 tests ran, 37 passed, one errored in `ComparisonIsolationTests.test_comparisons_fit_only_allowed_partitions_and_export_consistent_counts` because `TemporaryDirectory` fixture file creation/cleanup was denied. Retrying with a workspace temporary directory gave the same permission error. This is not a fully passing rerun or established model failure. Resolve the environment and rerun; do not mark the test as passed/skipped to hide it.
- That preceding review's `flutter test` produced no output and was stopped. A fresh Flutter result is therefore unavailable here. No fresh suites/build/device tests were run while authoring this handoff.
- Historical Infinix checks verified chip-confirmed warning display, saving despite warning and clearing on a normal amount. Later personalization checks observed Breakfast -> Food but did not finish physical confirmation/discard/persistence; do not claim they did. Current user data must remain intact.
- Historical warm loopback API p95 was about 4.26ms in Smart Tag mode. This excludes Render wake time, device networks, concurrency and hosted memory. The currently deployed revision was not reverified for this document.

Future physical Android acceptance should use an isolated QA wallet/unsaved form with explicitly identified test rows, preserve personal data, and record which build/hash was tested. Never reset the app or clear its data. Apple checks need Apple hardware/tooling; Windows/Android success is not Apple evidence.

## 12. Completion evidence and final teammate handback

- [ ] #14 fix and eligible-history shortcut tests pass; immediate-save behavior remains non-blocking and honestly described.
- [ ] #15 actual UI, catalog, scope, source identity, Retry, reopening and layouts pass.
- [ ] Full Flutter tests, analysis and Android build have fresh logs/revision; backend suite/preflight have actual outcomes.
- [ ] New independent data and evaluation protocol are documented, or explicitly remain blocked/unmeasured.
- [ ] Classifier/calibration/warning metrics are reported separately with support, uncertainty, hashes and frozen-test provenance. Exposed examples remain labeled regression.
- [ ] Hosted memory/cold starts and physical/Apple checks are measured or explicitly pending; no borrowed local timings presented as hosted results.
- [ ] Update `ISSUES.md`, this handoff, root README, `backend/README.md`, `backend/SMART_TAG.md` and `backend/QA_REPORT.md` to the final state. Backend README/Smart Tag contract currently contain obsolete statements about deployment/mobile integration; older QA sections also contain superseded milestones.
- [ ] Review diff and artifact identity. Keep generated noise, `.cleanup-archive/`, private corpora, screenshots/build outputs and `AI_HANDOFF_CONTEXT.txt` out of commits by default. Do not rewrite original model metrics to reflect UI completion.
- [ ] Teammate handback names implemented changes, exact test commands/results, remaining decisions/gates, limitations and rollback procedure for any future artifact change. GitHub acceptance boxes change only after the corresponding evidence exists and an authorized GitHub update task is given.

No acceptance box above is marked complete by this documentation. The next implementer should be able to reproduce the defect, implement each delivery unit and assess the measured result without interpreting a subjective readiness score as model confidence.
