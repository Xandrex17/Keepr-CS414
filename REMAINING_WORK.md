# Remaining work: Smart Tag, spending warnings and Insights

Status: 2026-12-13 (Asia/Manila), branch `ken/dev`

Issue #14's Apply & Save fix and issue #15's Insights sheet are implemented and pass automated tests and an Android debug build. Physical-device checks for both are still pending, so neither is marked fully closed here. Main was last updated with issues #11-#13 at `1c2f674`.

## Current readiness

| Issue | Readiness | Remaining work |
| --- | --- | --- |
| #11 Networking | Go for tested Android scope | iOS/macOS execution remains unverified. |
| #12 Typed API client | Go | Locations lookup (`fetchLocations`) added for #15. |
| #13 Smart Tag UI | Go | Retain category confirmation, clean Home labels, literal peso input and prefix compatibility. |
| #14 Spending warnings | Fixed, automated tests pass | Recheck the Apply & Save path on Infinix with isolated test data. |
| #15 Insights | Implemented, automated tests pass | Verify on Infinix, including with the API stopped. |

## 1. Fix #14 before closing it

### Confirmed defect

`lib/widgets/transaction_form.dart` has two different confirmation paths:

- Tapping the suggestion chip calls `_selectCategory`, which schedules a personal-history spending check.
- **Apply & Save** uses `_pendingCategory` inside `_save` and closes the form directly. It never starts that check.

Reproduction: use a wallet with at least five earlier tagged Food expenses, enter Dinner at PHP 900, tap Smart Tag, then Apply & Save. The entry saves as `[Food] Dinner`, but the reproduced path made **zero** `analyzeTransaction` calls. The built-in meal suggestion handles classification locally, so no request happens unless the warning flow starts it.

### Required work

- [x] Make the shortcut participate in spending checks for both local and API suggestions. A possible approach is checking the proposed category while its suggestion is visible, without applying or saving that category until explicit confirmation.
- [x] Preserve the user's manual choice and the distinction between provisional suggestions and confirmed categories.
- [x] Keep Save available during requests, API failures and warnings. Do not add a mandatory network wait to local saving.
- [x] Show checking/unavailable information accurately; do not imply that no warning means an expense was checked and found normal.
- [x] Clear obsolete warnings/results when description, amount, wallet, category, date or transaction type changes, and on close/dispose.
- [x] Keep the warning visible enough to notice in the pinned-actions layout, including small screens and keyboard transitions.
- [x] Add a regression test for the exact **Smart Tag -> Apply & Save** path with five matching prior expenses. Existing tests cover chip confirmation but miss this warning-check requirement.
- [x] Cover seed suggestions, remembered preferences, hosted suggestions, normal amounts, insufficient history, stale responses and unavailable API behavior.
- [ ] Recheck on Infinix using isolated test data or an unsaved form; preserve the user's current data.

Continue using earlier same-wallet, same-category expenses; exclude the edited entry, income, future entries and uncategorized rows. Require five positive expenses and cap the submitted history at the latest 1,000. Amounts remain integer centavos locally and convert to PHP only at the API boundary. Do not treat wallet balance as an allowance.

## 2. Settle #15's small product decisions

- [x] Confirm the default reporting period: **This month** (local calendar month to date) with an **All time** option, chosen 2026-12-13. Future-dated entries are excluded.
- [x] Follow the wallet selected on Home, including All Wallets, and label the selected period clearly.
- [x] Keep advanced comparison options secondary: default Philippines / All Income Groups, with location and income-decile controls available.
- [x] Present PSA comparisons as household expenditure benchmarks, not personalized spending limits or anomaly thresholds.

## 3. Implement #15 Insights

The typed `fetchLiveInsights` method and response models already exist. The actual Home action and `lib/widgets/insights_sheet.dart` do not.

- [x] Add an accessible Insights action to the Home AppBar only.
- [x] Build a scrollable modal bottom sheet using Keepr's Quicksand typography, indigo/lavender palette, rounded surfaces and current theme tokens. (Built with Keepr's existing theme tokens; the frontend-design skill was not available in the implementing environment.)
- [x] Add a typed, bounded locations request for the existing `/api/ds/locations` endpoint, with safe parsing and failure handling. Populate the location picker from the API rather than inventing a partial list.
- [x] Add location and supported income-decile selectors and discard stale results after filter changes.
- [x] Submit the selected wallet's real transactions for the selected period. Resolve wallet types by wallet ID and convert centavos to PHP through the existing client.
- [x] Show personal expense total, top category, and category budget shares beside PSA FIES 2023 percentages.
- [x] Distinguish personal-wallet results from `dataset_fallback`. Never show a benchmark/sample budget as the user's own spending.
- [x] Show World Bank PH CPI with its year, cache status and clearly described estimated purchasing-power effect. Do not present an annual inflation estimate as an actual loss already incurred during a short reporting period.
- [x] Provide loading, empty-wallet/no-expense, unavailable and Retry states. Dataset fallback is not the same as an offline cache.
- [x] Refresh from current wallet data when reopened, including after add/edit/delete.
- [x] Avoid crashes or stuck loading when closed during a request, when filters change quickly or when the API is unavailable.
- [x] Add meaningful tests for wallet/period scope, selectors, fallback identity, malformed/unavailable responses, reopening and narrow/large-text layouts.
- [ ] Verify on Infinix and update #15 acceptance boxes only after the actual UI passes.

## 4. Preserve completed behavior

- Smart Tag classification runs only on explicit tap. A suggestion requires either chip confirmation or the clearly labeled Apply & Save action.
- Personalization is **device-local memory**, not hosted classifier retraining. Latest successfully saved manual choices override exact normalized descriptions; clear meal-name seeds are the next fallback, then the hosted classifier.
- Built-in examples include Breakfast, Lunch, Dinner, Brunch, Snacks, Almusal, Tanghalian, Hapunan and Merienda. They do not create fake expenses. Avoid broad substring rules such as classifying Dinner table as Food.
- Persist manual category memory only after a successful expense add/edit. Do not learn from discarded/failed saves, income or automatic suggestions. Keep memory bounded and robust to invalid preferences.
- Selected Home wallet takes priority; otherwise use the last successfully used wallet and fall back safely if it no longer exists.
- Keep Amount -> Name -> Date -> Smart Tag/manual options. Literal entries `100`, `120.10` and `100.00` mean those peso amounts; existing SQLite values must not be migrated or reinterpreted.
- Preserve one internal `[Category]` prefix and the shared ten-category mapping. Home shows a clean description with the category beneath Expenses.
- Keep Save/Discard pinned and dismiss the keyboard when Smart Tag is tapped.
- Do not change SQLite schemas, retrain the hosted model or alter its reported evaluation metrics for these UI tasks.

## 5. Final verification and handoff

Evidence after the #14/#15 work on `ken/dev` (2026-12-13): 92 Flutter tests pass, `flutter analyze --no-fatal-infos` reports 26 Material import deprecation infos and no errors/warnings, 38 backend tests pass, and the Android debug APK builds. No device checks were run for this work.

Earlier evidence before the remaining fixes:

- **62 Flutter tests pass.** A separate audit reproduction confirms the #14 shortcut defect despite that green suite.
- `flutter analyze --no-fatal-infos` succeeds with 24 Material import deprecation infos and no errors/warnings.
- Android debug APK builds; Gradle/AGP/Kotlin future-support notices remain. Do not bypass build validation.
- Prior physical #14 tests confirmed the chip-confirmation warning flow, saving with a warning and clearing it after editing. The latest personalization APK is installed on Infinix without clearing current data.
- Phone automation observed Breakfast -> Food, but confirmation/discard testing was interrupted by the screen returning to Home. Do not claim a completed physical personalization-persistence test; automated tests cover that behavior.

Before merging:

- [x] Fix #14 and complete #15, then rerun appropriate Flutter tests and analysis.
- [ ] Build/install the final Android version and verify the complete main user flow.
- [ ] Keep Apple runtime checks explicitly pending unless tested on Apple targets. Android readiness does not establish Apple readiness.
- [ ] Inspect Render's actual memory usage and cold-start behavior; model artifact size does not establish RAM usage. Preserve the three-second interactive timeout and offline saving.
- [ ] Update ISSUES.md, README.md and backend/QA_REPORT.md to reflect the final code, tests and known limits. (ISSUES.md and README.md updated for #14/#15; QA_REPORT.md still needs a final pass after device checks.)
- [ ] Review the branch diff before merging. #14 and #15 are implemented on `ken/dev`; device checks are still pending.

## Repository and device guardrails

- Keep `AI_HANDOFF_CONTEXT.txt` excluded from commits and pushes by default.
- Do not commit `.cleanup-archive/`, temporary QA scripts, screenshots, build outputs or generated-file line-ending noise.
- Do not reset the user's Infinix again without a new request. The user has added their own data after the earlier fresh-app reset.
- This handoff branch is separate from main. Do not merge or push directly to main without authorization.
