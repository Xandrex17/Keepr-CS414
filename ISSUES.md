# Sprint Backlog & Team Issues: Keepr Data Science & AI Integration

This backlog splits the 1-day sprint into **15 focused issues across 3 parallel member tracks** derived strictly from [Context.md](./Context.md) and [PRD.md](./PRD.md). Every issue includes a step-by-step guide, exact expected deliverables, and verifiable acceptance criteria.

> **Parallel File Ownership (Zero Merge Conflicts):**
> - **Member 1 (`jimcsy`):** `backend/requirements.txt`, `.gitignore`, `backend/macro.py`, `backend/ds_pipeline.py`, `backend/ds_routes.py`
> - **Member 2 (`Xandrex17`):** `backend/train_models.py`, `backend/main.py` (mounts `ds_routes.router`)
> - **Member 3 (Flutter):** `pubspec.yaml`, Android/iOS/macOS network configs, `lib/services/keepr_intelligence_service.dart`, `lib/widgets/transaction_form.dart`, `lib/widgets/expense_row.dart`, `lib/app_shell.dart`, `lib/widgets/insights_sheet.dart`

---

## Track 1 — Data Science & DS API (Member 1: `jimcsy`)

### Issue #1: `[Setup] Initialize backend/ Python scaffold, requirements.txt, .gitignore & verify PSA FIES 2023 CSV`
- **Labels:** `track:data-science`, `setup`
- **References:** `Context.md` (§3.1, §4, §5.A) · `PRD.md` (FR-DS-1, NFR #4)
- **Goal:** Establish the isolated `backend/` Python environment and verify `backend/data/psa_fies_2023.csv` loads cleanly so all team members can work immediately.
- **Step-by-Step Guide:**
  1. Ensure directories `backend/data/` and `backend/artifacts/charts/` exist.
  2. Create `backend/requirements.txt` with: `fastapi`, `uvicorn`, `pandas`, `scikit-learn`, `joblib`, `requests`, `matplotlib`, `seaborn`.
  3. Update `.gitignore` at repo root to ignore `backend/.venv/`, `backend/__pycache__/`, and `*.pyc`.
  4. Verify `backend/data/psa_fies_2023.csv` loads via `pd.read_csv("backend/data/psa_fies_2023.csv", skiprows=2, encoding="cp1252", na_values=[".."])` (5,658 data rows across all 138 Philippine locations).
  5. Create venv (`python3 -m venv backend/.venv`), install `requirements.txt`, and push scaffold to `origin/main` to unblock Member 2.
- **Expected Result:** Working Python venv, `backend/requirements.txt`, updated `.gitignore`, and verified nationwide `psa_fies_2023.csv`.
- **Acceptance Criteria:**
  - [x] `backend/requirements.txt` contains all 8 packages and installs cleanly.
  - [x] `backend/data/psa_fies_2023.csv` parses cleanly with `skiprows=2, encoding="cp1252", na_values=[".."]` (138 unique locations, 5,658 rows).
  - [x] `.gitignore` excludes `backend/.venv/`, `backend/__pycache__/`, and `*.pyc`.

---

### Issue #2: `[DS] Implement PSA FIES 2023 cleaning, budget-share parsing & category mapping (ds_pipeline.py)`
- **Labels:** `track:data-science`, `enhancement`
- **References:** `Context.md` (§5.A, §5.B) · `PRD.md` (FR-DS-1, FR-DS-2)
- **Goal:** Clean `backend/data/psa_fies_2023.csv` into structured regional/decile benchmark tables ready for both EDA charts and `/api/ds/*` endpoints.
- **Step-by-Step Guide:**
  1. Create `backend/ds_pipeline.py` loading `psa_fies_2023.csv` with `skiprows=2, encoding="cp1252", na_values=[".."]`.
  2. Normalize location names across all **138** Philippine entities (`PHILIPPINES`, all 17 regions, provinces & HUCs; case-insensitive lookup with `"PHILIPPINES"` as default) and strip extra whitespace from `Major Expenditure Group`.
  3. Separate `"Total Family Expenditure (in millions)"` rows into a totals table; keep the 40 category rows as percentage shares (`0–100%`) and add helper math to compute implied peso expenditure in millions (`total_millions * (share_pct / 100.0)`) and user budget shares (`category_spend / total_expense * 100`).
  4. Flag top-level expenditure groups vs. `".."` subcategories (and `"Fish and Other Seafood"`) so totals sum to `~100%` without double-counting, and coalesce the split `"..Ready Made Food..."` rows.
  5. Define a clean mapping dictionary linking Keepr/AI expense categories (`Food`, `Utilities & Housing`, `Transport`, `Communication`, `Health`, `Education`, `Shopping & Clothing`, `Entertainment`, `Personal Care`, `Others`) to PSA FIES major expenditure groups.
- **Expected Result:** Reusable `load_psa_fies()`, `list_locations()`, and `get_region_benchmarks(region, decile)` functions in `backend/ds_pipeline.py`.
- **Acceptance Criteria:**
  - [x] All 138 Philippine locations (including `City of Las Piñas` and `City of Parañaque` with `cp1252` encoding) and all 11 income columns (`All Income Groups` + `1st`–`10th Decile`) parse without errors.
  - [x] Top-level major expenditure group shares sum to `~100%` per location/decile (no subcategory double-counting).
  - [x] `".."` missing markers are converted to `NaN` / handled safely.
  - [x] Keepr-to-PSA category mapping covers all AI output categories.

---

### Issue #3: `[DS] Integrate World Bank PH CPI Inflation API with null-safe parser & cached fallback (macro.py)`
- **Labels:** `track:data-science`, `enhancement`
- **References:** `Context.md` (§5.A, §5.B.4) · `PRD.md` (FR-DS-3)
- **Goal:** Fetch live Philippine annual CPI inflation (`%`) from the World Bank Open Data API with cached offline fallback to calculate real purchasing power erosion.
- **Step-by-Step Guide:**
  1. Create `backend/macro.py` calling `https://api.worldbank.org/v2/country/PHL/indicator/FP.CPI.TOTL.ZG?format=json&per_page=10` (3–5s timeout).
  2. Iterate through `response[1]` to extract the **most recent non-null** `value` and its `date` (`cpi_year`), plus a clean multi-year list `[{"year": ..., "cpi_pct": ...}]` for Chart 4.
  3. Cache the successful response in memory and provide a realistic hardcoded fallback (`ph_cpi_inflation_pct: 3.2`, `cpi_year: 2024`, recent PH CPI history, `is_cached_fallback: true`) if offline or timed out.
  4. Add helper `compute_inflation_erosion(amount_php, cpi_pct)` returning nominal erosion (`amount_php * cpi_pct / 100.0`) and real purchasing power (`amount_php / (1 + cpi_pct / 100.0)`).
- **Expected Result:** `get_macro_benchmarks()` returning live/cached PH CPI JSON and `compute_inflation_erosion()` ready for charts and APIs.
- **Acceptance Criteria:**
  - [x] Live World Bank call succeeds when online and skips any `null` recent-year entries without crashing.
  - [x] Returns multi-year PH CPI history alongside latest `ph_cpi_inflation_pct` and `cpi_year`.
  - [x] Disconnecting internet / forcing timeout returns cached/hardcoded fallback with `"is_cached_fallback": true`.

---

### Issue #4: `[DS] Export 4 PSA FIES & CPI EDA visualization PNGs to backend/artifacts/charts/`
- **Labels:** `track:data-science`, `enhancement`
- **References:** `Context.md` (§5.C) · `PRD.md` (FR-DS-4)
- **Goal:** Generate 4 clean, report-ready PNG charts directly from `backend/ds_pipeline.py` for the Data Science final report and presentation.
- **Step-by-Step Guide:**
  Using `matplotlib` (`matplotlib.use("Agg")`) and `seaborn` (`dpi=150`, `bbox_inches="tight"`), export:
  1. `01_regional_budget_comparison.png` — Grouped horizontal bar chart comparing top major expenditure shares (`%`) across `PHILIPPINES` and major regions (`NATIONAL CAPITAL REGION`, `REGION IVA - CALABARZON`, `REGION VII - CENTRAL VISAYAS`, `REGION XI - DAVAO REGION`, plus nationwide provincial highlights).
  2. `02_engels_law_decile_curve.png` — Line/area chart of expenditure shares across `1st Decile` → `10th Decile` nationwide (highlighting Food share declining while Housing, Transport, Health, and Financial Services increase).
  3. `03_food_subcategory_breakdown.png` — Stacked bar chart comparing `Food Consumed at Home` vs. `Food Regularly Consumed Outside the Home` and key staples (`Bread and Cereals`, `Meat`, `Fish and Other Seafood`).
  4. `04_ph_cpi_inflation_erosion.png` — Multi-year World Bank PH annual CPI `%` trend paired with estimated annual purchasing power erosion on a typical Philippine household budget.
- **Expected Result:** 4 readable, high-resolution PNG charts in `backend/artifacts/charts/`.
- **Acceptance Criteria:**
  - [x] Running `python backend/ds_pipeline.py` generates all 4 PNGs headlessly without errors.
  - [x] All charts include clear titles, axis labels (`%` or `₱`), legends, and zero clipped text.
  - [x] Numbers match `psa_fies_2023.csv` and World Bank PH CPI data accurately.

---

### Issue #5: `[DS] Implement /api/ds/* FastAPI router (locations, benchmarks, macro-benchmarks, insights, analyze-live)`
- **Labels:** `track:data-science`, `enhancement`
- **References:** `Context.md` (§5.D) · `PRD.md` (FR-DS-5, §5 API Contracts)
- **Goal:** Expose all 5 reusable Data Science endpoints via `backend/ds_routes.py` (`APIRouter(prefix="/api/ds")`) for Keepr and Swagger `/docs`.
- **Step-by-Step Guide:**
  1. `GET /api/ds/locations` — Returns all 138 available PSA FIES 2023 locations (`PHILIPPINES`, regions, provinces, HUCs).
  2. `GET /api/ds/benchmarks?region=PHILIPPINES&decile=All+Income+Groups` — Returns PSA FIES 2023 total expenditure (millions) and major expenditure group `%` shares for any of the 138 locations.
  3. `GET /api/ds/macro-benchmarks` — Returns live/cached World Bank PH CPI `%`, `cpi_year`, history, and `is_cached_fallback`.
  4. `GET /api/ds/insights?region=PHILIPPINES&decile=All+Income+Groups` — Returns aggregated PSA FIES insights (top categories, 1st vs. 10th decile Food share shift, CPI erosion benchmark).
  5. `POST /api/ds/analyze-live` — Accepts `{ "region", "decile", "transactions": [...] }` (amounts in PHP pesos), extracts `[Category]` tags (or maps uncategorized), computes user budget shares (`category_spend / total_expense * 100`), compares each against PSA FIES 2023 benchmarks (`variance_pct`), and attaches live World Bank CPI erosion. If `transactions` is empty, return PSA dataset insights with `"source": "dataset_fallback"`.
- **Expected Result:** `backend/ds_routes.py` ready to mount into `backend/main.py` via `app.include_router(ds_router)`.
- **Acceptance Criteria:**
  - [ ] All 5 `/api/ds/*` endpoints return `200 OK` with schemas matching `PRD.md` §5.
  - [ ] `POST /api/ds/analyze-live` handles empty transaction lists and untagged names without 500 errors.
  - [ ] `region` and `decile` query/body params work for any of the 138 locations and default safely to `PHILIPPINES` and `All Income Groups`.

---

## Track 2 — AI Model, Evaluation & Backend Core (Member 2: `Xandrex17`)

### Issue #6: `[AI] Build leak-free 80/20 split & FeatureUnion (word+char) TF-IDF + LogisticRegression classifier`
- **Labels:** `track:ai-backend`, `enhancement`
- **References:** `Context.md` (§6.A.1) · `PRD.md` (FR-AI-1, FR-AI-2)
- **Goal:** Train an automated expense categorization model in `backend/train_models.py` on the Hugging Face bank transaction dataset plus ~50 training-only Philippine merchant examples.
- **Step-by-Step Guide:**
  1. Download/cache `https://huggingface.co/datasets/DoDataThings/us-bank-transaction-categories-v2/resolve/main/transactions-synthetic.csv` to `backend/data/transactions-synthetic.csv`.
  2. Inspect columns, filter to expense/debit rows with non-null description & category, and map raw labels cleanly into Keepr/PSA-aligned categories (`Food`, `Utilities & Housing`, `Transport`, `Communication`, `Health`, `Education`, `Shopping & Clothing`, `Entertainment`, `Personal Care`, `Others`).
  3. Perform a **stratified 80/20 train-test split** (`random_state=42`) on the Hugging Face dataset *first* — keep the 20% test split untouched for primary metrics.
  4. Append **~50 curated Philippine merchant examples** (`Jollibee`, `Angkas`, `GrabFood`, `GrabCar`, `Meralco`, `PLDT`, `GCash`, `SM Supermarket`, `Puregold`, `Jeepney pamasahe`, etc.) to `X_train` / `y_train` **only**.
  5. Build `Pipeline([("features", FeatureUnion([("word", TfidfVectorizer(analyzer="word", ngram_range=(1, 2))), ("char", TfidfVectorizer(analyzer="char_wb", ngram_range=(2, 4)))])), ("clf", LogisticRegression(class_weight="balanced", max_iter=1000, random_state=42))])`.
- **Expected Result:** Trained scikit-learn `Pipeline` predicting `(category, confidence)` with zero test-set leakage.
- **Acceptance Criteria:**
  - [ ] Uses Hugging Face `transactions-synthetic.csv` (zero Kaggle data).
  - [ ] Stratified 80/20 split is performed before adding the ~50 PH merchant examples to `X_train` only.
  - [ ] Pipeline uses `FeatureUnion` (`word (1,2)` + `char_wb (2,4)`) + `LogisticRegression(class_weight="balanced", max_iter=1000)`.

---

### Issue #7: `[AI] Implement per-category IQR upper fence anomaly detector & serialize keepr_ai_bundle.joblib`
- **Labels:** `track:ai-backend`, `enhancement`
- **References:** `Context.md` (§6.A.2, §6.B) · `PRD.md` (FR-AI-3, FR-AI-4)
- **Goal:** Fit deterministic per-category IQR upper fences on PHP-normalized expense amounts and bundle them with the classifier into `backend/artifacts/keepr_ai_bundle.joblib`.
- **Step-by-Step Guide:**
  1. Convert synthetic USD transaction amounts to realistic PHP-scale expense amounts (or calibrate per-category PHP distributions) and compute per-category `q1`, `q3`, `iqr = q3 - q1`, `median`, and `upper_fence = q3 + 1.5 * iqr`.
  2. Compute a global fallback fence (`"__global__"`) for `"Others"` or sparse categories, handling `iqr == 0` edge cases cleanly.
  3. Implement `check_anomaly(category, amount_php, fences)` returning `(is_anomaly: bool, alert: str | None)`.
  4. Serialize `{ "classifier": pipe, "anomaly_fences": fences, "categories": classes }` to `backend/artifacts/keepr_ai_bundle.joblib` using `joblib.dump`.
- **Expected Result:** `backend/artifacts/keepr_ai_bundle.joblib` verified via a load-and-predict smoke test.
- **Acceptance Criteria:**
  - [ ] Per-category IQR fences (`Q3 + 1.5 * IQR`) + global fallback are computed and stored in `keepr_ai_bundle.joblib`.
  - [ ] Normal PH expense (e.g., `₱320` Food) returns `is_anomaly=False, alert=None`.
  - [ ] Extreme outlier (e.g., `₱50,000` Food) returns `is_anomaly=True` with a clear alert string.

---

### Issue #8: `[AI] Export evaluation artifacts: metrics.json, confusion matrix PNG, ablation & PH domain-shift notes`
- **Labels:** `track:ai-backend`, `documentation`
- **References:** `Context.md` (§6.C) · `PRD.md` (FR-AI-5)
- **Goal:** Export reproducible classification metrics, confusion matrix, TF-IDF ablation study, and Philippine domain-shift findings during `train_models.py`.
- **Step-by-Step Guide:**
  1. Evaluate on the untouched 20% Hugging Face test split and save `accuracy`, `macro_precision`, `macro_recall`, `macro_f1`, `weighted_f1`, and per-class `classification_report` into `backend/artifacts/metrics.json`.
  2. Plot and save `backend/artifacts/charts/05_confusion_matrix.png`.
  3. Run an **ablation study** comparing word-only `TfidfVectorizer(analyzer="word", ngram_range=(1, 2))` vs. combined `word + char_wb` on the exact same 80/20 split; save both scores in `metrics.json`.
  4. Run a dedicated **PH merchant smoke-test** (held-out PH descriptions like `"Jollibee chickenjoy"`, `"Angkas to Batangas"`, `"Meralco electric bill"`, `"Jeepney pamasahe"`, `"SM Supermarket grocery"`) before vs. after the ~50 PH training examples; record results in `metrics.json`.
- **Expected Result:** `backend/artifacts/metrics.json` and `backend/artifacts/charts/05_confusion_matrix.png`.
- **Acceptance Criteria:**
  - [ ] Primary Precision, Recall, and Macro F1 are computed strictly on the untouched 20% Hugging Face test split.
  - [ ] Word-only vs. word+char ablation scores are recorded in `metrics.json`.
  - [ ] `05_confusion_matrix.png` is exported and readable.
  - [ ] Before/after PH merchant domain-shift test results are documented in `metrics.json`.

---

### Issue #9: `[Backend] Build FastAPI app skeleton (main.py), CORSMiddleware, model loader & /api/ai/predict`
- **Labels:** `track:ai-backend`, `enhancement`
- **References:** `Context.md` (§3.4, §4, §6.B) · `PRD.md` (FR-AI-4, §5, NFR #3 & #5)
- **Goal:** Build the unified FastAPI server entry point (`backend/main.py`) that loads `keepr_ai_bundle.joblib` once at startup, serves `/health` and `/api/ai/predict`, and mounts Member 1's `/api/ds/*` router.
- **Step-by-Step Guide:**
  1. Create `backend/main.py` with `FastAPI(title="Keepr Intelligence API")` and `CORSMiddleware` (`allow_origins=["*"]`).
  2. Load `backend/artifacts/keepr_ai_bundle.joblib` once on startup.
  3. Implement `GET /health` → `{"status": "ok", "model_loaded": true}`.
  4. Implement `POST /api/ai/predict` accepting `{ "name": str, "amount": float, "wallet_type": str = "solo" }`:
     - Strip any leading `[...]` tag before classifying `name`.
     - Return `{ "category", "confidence", "is_anomaly", "alert" }`.
  5. Mount `ds_routes.router` (`app.include_router(ds_router)`).
- **Expected Result:** `uvicorn main:app --host 0.0.0.0 --port 8000` serves `/health`, `/docs`, `/api/ai/predict`, and `/api/ds/*`.
- **Acceptance Criteria:**
  - [ ] Server starts cleanly and loads `keepr_ai_bundle.joblib` once at startup.
  - [ ] `GET /health` returns `200 OK`.
  - [ ] `POST /api/ai/predict` strips existing `[Category] ` tags and returns valid JSON matching `PRD.md` §5.
  - [ ] `CORSMiddleware` is enabled and `ds_routes.router` is mounted.

---

### Issue #10: `[QA] Benchmark API latency (<100ms), verify Swagger /docs & test offline fallback`
- **Labels:** `track:ai-backend`, `documentation`
- **References:** `Context.md` (§6.C) · `PRD.md` (FR-AI-5, NFR #5, §7 Acceptance Criteria)
- **Goal:** Verify all backend endpoints in Swagger `/docs`, benchmark `/api/ai/predict` latency for the AI report, and verify offline World Bank CPI fallback.
- **Step-by-Step Guide:**
  1. Start FastAPI and test `/health`, `/api/ds/benchmarks`, `/api/ds/macro-benchmarks`, `/api/ds/insights`, `/api/ds/analyze-live`, and `/api/ai/predict` in `/docs`.
  2. Send 50 requests to `POST /api/ai/predict` and record mean, p50, and p95 latency (ms) under `"api_latency_ms"` in `backend/artifacts/metrics.json`.
  3. Test with Wi-Fi disabled (or mocked timeout) to confirm `/api/ds/macro-benchmarks` and `/api/ds/insights` return `200 OK` with `"is_cached_fallback": true`.
- **Expected Result:** Verified Swagger `/docs`, `< 100 ms` latency recorded in `metrics.json`, and confirmed offline fallback.
- **Acceptance Criteria:**
  - [ ] All 6 endpoints return `200 OK` with valid JSON.
  - [ ] Mean `/api/ai/predict` latency is `< 100 ms` and saved in `metrics.json`.
  - [ ] Offline test succeeds with cached World Bank CPI fallback.

---

## Track 3 — Flutter App Integration (Member 3)

### Issue #11: `[Flutter] Add http package & configure Android, iOS, and macOS local HTTP permissions`
- **Labels:** `track:flutter`, `setup`
- **References:** `Context.md` (§3.4, §4) · `PRD.md` (FR-UI-1, NFR #3)
- **Goal:** Add `http` to `pubspec.yaml` and enable cleartext local HTTP across Android, iOS, and macOS.
- **Step-by-Step Guide:**
  1. Add `http: ^1.2.2` to `pubspec.yaml` and run `flutter pub get`.
  2. Add `<uses-permission android:name="android.permission.INTERNET"/>` and `android:usesCleartextTraffic="true"` to `android/app/src/main/AndroidManifest.xml`.
  3. Add `NSAppTransportSecurity` → `NSAllowsArbitraryLoads = true` to `ios/Runner/Info.plist`.
  4. Add `com.apple.security.network.client = true` to `macos/Runner/DebugProfile.entitlements`.
- **Expected Result:** Keepr builds cleanly and can reach `GET /health` over local `http://`.
- **Acceptance Criteria:**
  - [ ] `http` is installed and `flutter test` passes.
  - [ ] Android, iOS, and macOS local HTTP permissions are configured.

---

### Issue #12: `[Flutter] Implement KeeprIntelligenceService with centavo conversion, wallet_type & offline timeouts`
- **Labels:** `track:flutter`, `enhancement`
- **References:** `Context.md` (§2, §3.3, §7.1) · `PRD.md` (FR-UI-1, FR-UI-2, NFR #2)
- **Goal:** Build `lib/services/keepr_intelligence_service.dart` with accurate centavo-to-peso conversion, `wallet_type` lookup, and 2–3s offline-safe timeouts.
- **Step-by-Step Guide:**
  1. Create `lib/services/keepr_intelligence_service.dart` with typed models (`AiPredictionResult`, `InsightsResult`, `CategoryBenchmarkItem`).
  2. Set platform-aware base URL (`http://10.0.2.2:8000` on Android, `http://127.0.0.1:8000` on iOS/Desktop, overridable via `--dart-define=KEEPR_API_URL=...`).
  3. Implement `analyzeTransaction({required String name, required int amountCents, required String walletType})` converting `amountCents / 100.0` → PHP pesos (`POST /api/ai/predict`, 3s timeout, returns `null` on error).
  4. Implement `fetchLiveInsights({required List<Tx> transactions, required List<Wallet> wallets, String region = 'PHILIPPINES', String decile = 'All Income Groups'})` calling `POST /api/ds/analyze-live` (or `GET /api/ds/insights` if empty), converting `tx.amount / 100.0` and resolving `wallet.isGroup ? 'group' : 'solo'`.
- **Expected Result:** Null-safe, offline-resilient `KeeprIntelligenceService`.
- **Acceptance Criteria:**
  - [ ] `Tx.amount` is always divided by `100.0` before sending to FastAPI.
  - [ ] `wallet_type` is accurately resolved from `KeeprState.wallets`.
  - [ ] All requests enforce a 2–3s timeout and return `null` on offline/network errors without throwing.

---

### Issue #13: `[Flutter] Add Smart Tag chip, [Category] tag handling & overflow guards in TransactionForm & ExpenseRow`
- **Labels:** `track:flutter`, `enhancement`
- **References:** `Context.md` (§2, §3.2, §7.2) · `PRD.md` (FR-UI-3, FR-UI-4, NFR #1)
- **Goal:** Add AI Smart Tagging to `TransactionForm` without touching SQLite schemas, while guarding against tag duplication and text overflow.
- **Step-by-Step Guide:**
  1. Do **not** alter `lib/data/keepr_database.dart`. Add tag helpers to strip leading `^\[[^\]]+\]\s*` and prepend `[Category] ` cleanly.
  2. In `lib/widgets/transaction_form.dart`: raise `LengthLimitingTextInputFormatter(30)` to `60`; add a **"Smart Tag"** button visible **only when `_type == TxType.expense`**; show a suggestion chip (`Suggested: Food (91%)`) that updates `_name` on tap.
  3. In `lib/widgets/expense_row.dart`: wrap the left `Column` in `Expanded` and set `maxLines: 1, overflow: TextOverflow.ellipsis` on `Text(tx.name, ...)`.
- **Expected Result:** One-tap Smart Tagging for expenses, clean edit behavior, zero SQLite changes, zero overflow errors.
- **Acceptance Criteria:**
  - [ ] `Name` input accepts up to 60 characters.
  - [ ] Smart Tag is hidden/skipped when `_type == TxType.income`.
  - [ ] Accepting or editing a tagged transaction never duplicates `[Category]`.
  - [ ] `ExpenseRow` renders long tagged names cleanly with ellipsis.

---

### Issue #14: `[Flutter] Add non-blocking spending anomaly warning banner in TransactionForm`
- **Labels:** `track:flutter`, `enhancement`
- **References:** `Context.md` (§6.B, §7.2) · `PRD.md` (FR-UI-3, US-2)
- **Goal:** Display a non-blocking warning banner above **Save** when `is_anomaly == true` on an expense.
- **Step-by-Step Guide:**
  1. Store `AiPredictionResult?` in `TransactionForm` state.
  2. When `_type == TxType.expense && prediction?.isAnomaly == true`, render a theme-aware warning banner (`Icons.warning_amber_rounded` + `prediction.alert`) above **Discard / Save**.
  3. Clear the banner when switching to `TxType.income` or re-running Smart Tag with a normal amount.
  4. Keep **Save** enabled at all times.
- **Expected Result:** Clear, light/dark-mode-safe anomaly warning banner that never blocks saving.
- **Acceptance Criteria:**
  - [ ] Banner displays above **Save** when `is_anomaly == true` on an `Expense`.
  - [ ] Banner never shows for `TxType.income`.
  - [ ] **Save** remains clickable while the warning is visible.

---

### Issue #15: `[Flutter] Add Insights button in AppShell AppBar, modal bottom sheet UI & run flutter test`
- **Labels:** `track:flutter`, `enhancement`
- **References:** `Context.md` (§7.3) · `PRD.md` (FR-UI-5, §7 Acceptance Criteria)
- **Goal:** Add the **Insights** modal bottom sheet comparing user spending against PSA FIES 2023 benchmarks + World Bank PH CPI inflation, and verify `flutter test`.
- **Step-by-Step Guide:**
  1. In `lib/app_shell.dart`, add an `Icons.insights_outlined` `IconButton` in `AppBar.actions` on the Home tab (`_index == 0`).
  2. Create `lib/widgets/insights_sheet.dart` calling `KeeprIntelligenceService.fetchLiveInsights(...)` and displaying:
     - Source badge (`Live Wallet Insights` vs. `PSA FIES 2023 Benchmark`)
     - Total `₱` spend & top spending category
     - User category budget share (`%`) vs. **PSA FIES 2023** (default `PHILIPPINES`, selectable across all 138 locations) comparison
     - Live **World Bank PH CPI `%`** & estimated purchasing power erosion
     - Offline fallback UI with **Retry** button if `null`
  3. Run `flutter test` and confirm all tests pass.
- **Expected Result:** Working Insights sheet with PSA FIES 2023 + World Bank CPI data, offline fallback, and passing `flutter test`.
- **Acceptance Criteria:**
  - [ ] Insights icon button appears on the Home tab `AppBar`.
  - [ ] Sheet displays total `₱` spend, top category, PSA FIES 2023 benchmark comparison, and World Bank PH CPI erosion.
  - [ ] Adding a transaction updates live insights when reopened.
  - [ ] Stopping FastAPI displays the offline fallback state cleanly without crashing.
  - [ ] `flutter test` passes with zero regressions.
