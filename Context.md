# Project Context: Keepr — Data Science & AI Integration

**Current submission boundary:** `Xandrex17/Keepr` is the AI Final Project repo
(#6-#10); the separate DS submission is
[`jimcsy/Keepr-Data-Science-CS-412`](https://github.com/jimcsy/Keepr-Data-Science-CS-412).
The integration plan below retains shared DS runtime dependencies, not a combined
course submission. Current behavior and QA supersede historical planning details:
see `backend/SMART_TAG.md` and `backend/QA_REPORT.md`.

## 1. Overview & Timeline
- **Goal:** As **4th-year students**, extend **Keepr** (an existing Flutter personal and group expense-tracking app originally built by 3rd-year students for their App Dev / Mobile Computing CS-312 course) to fulfill two **4th-year final course deliverables** within a **1-day sprint**:
  1. **Data Science Final Project (ASEAN Data Science Explorers / Official PH Data Format):** Exploratory data analysis backed by the official **PSA OpenSTAT 2023 Family Income and Expenditure Survey (FIES Table 7)** dataset, enriched with the live **World Bank Philippine CPI Inflation API**, and exposed through a reusable REST API integrated into Keepr.
  2. **AI Final Project:** Automated expense categorization and category-aware spending anomaly detection trained on the **Hugging Face synthetic bank transaction dataset** supplemented with ~50 local Philippine merchant examples, integrated into Keepr's transaction workflow, with documented leak-free evaluation findings.
- **Core Strategy:** Build **one unified Python FastAPI backend** (`backend/`) that serves both the Data Science benchmarking endpoints (`/api/ds/*`) and the AI inference endpoint (`/api/ai/*`) over HTTP, keeping Keepr's Flutter frontend lightweight and offline-resilient. **No Kaggle datasets are used.**

---

## 2. Existing Codebase Baseline (Keepr)
- **Framework:** Flutter & Dart (Mobile Computing CS-312 course build; `provider` for state).
- **Local Storage:** SQLite (`sqflite`) storing `wallets` and `transactions` locally on-device, plus `shared_preferences` for active wallet filter (`selectedWalletId`) and balance visibility (`balanceHidden`).
- **Important Model Details:**
  - `Tx.amount` is stored as an **`int` in centavos** (e.g., `32000` = `₱320.00`), not `double`. **Always convert `tx.amount / 100.0` to pesos before sending to FastAPI.**
  - `Tx` stores `walletId` (not `wallet_type`) and `type` (`TxType.expense` / `TxType.income`). Resolve `'group'` vs `'solo'` by looking up `wallet.isGroup` from `KeeprState.wallets`.
  - `TransactionForm` (`lib/widgets/transaction_form.dart`) currently enforces `LengthLimitingTextInputFormatter(30)` on `name`, and `ExpenseRow` (`lib/widgets/expense_row.dart`) does not wrap the left title `Column` in `Expanded`.
- **Core Features Already Implemented:**
  - Create/edit/delete/reset **Solo** and **Group** wallets (group wallets require 2+ members and display per-member balances).
  - Record **Income** and **Expenses** in Philippine pesos (`₱`) with `name`, `amount`, and optional `date`/`time`.
  - Filter home totals and transaction history by wallet or `All Wallets`; edit/delete transactions with immediate **Undo**.
  - System light/dark theme support.

---

## 3. Engineering Guardrails (1-Day Deadline)
1. **Isolate Python from Flutter:** Place all datasets, training scripts, and FastAPI files inside a top-level `backend/` folder so Dart builds and tests do not scan Python environments. Add `backend/.venv/`, `backend/__pycache__/`, and `*.pyc` to `.gitignore`.
2. **Preserve Existing SQLite Schemas:** Avoid altering existing SQLite table columns or database migrations so wallet resets, DAO queries, and undo-delete behavior remain intact.
   - *Category Persistence Workaround:* When saving an AI-predicted category into SQLite, prepend a concise bracketed tag to the existing `name` string (e.g., `[Food] Jollibee`) and strip any existing `[...]` prefix on edit so tags do not duplicate.
   - *UI Guardrails for Tagged Names:* Increase `LengthLimitingTextInputFormatter(30)` in `lib/widgets/transaction_form.dart` to `60` so tagged names are not truncated, and wrap the left `Column` in `lib/widgets/expense_row.dart` with `Expanded` + `TextOverflow.ellipsis` to prevent horizontal overflow.
3. **Maintain Offline-First Fallback:** Wrap all Flutter HTTP calls in short timeouts (2–3 seconds) and `try/catch` blocks. If the FastAPI server is unreachable, Keepr must still allow manual transaction entry and normal wallet usage without errors.
4. **Local Network & Platform Configuration:**
   - Android Emulator base URL: `http://10.0.2.2:8000`
   - iOS Simulator / Desktop base URL: `http://127.0.0.1:8000`
   - Physical device over hotspot/LAN: `http://<HOST_LAN_IP>:8000`
   - **Android:** Add `<uses-permission android:name="android.permission.INTERNET"/>` and `android:usesCleartextTraffic="true"` to `android/app/src/main/AndroidManifest.xml`.
   - **iOS:** Add `NSAppTransportSecurity` → `NSAllowsArbitraryLoads` (`true`) in `ios/Runner/Info.plist` for local HTTP testing.
   - **macOS Desktop (if used):** Add `com.apple.security.network.client` (`true`) to `macos/Runner/DebugProfile.entitlements`.
   - **FastAPI:** Enable `CORSMiddleware` in `backend/main.py` so Flutter Web or local tooling requests are not blocked.

---

## 4. Target Directory Layout
```text
<keepr-repo-root>/
├── Context.md
├── PRD.md
├── ISSUES.md
├── pubspec.yaml                              # Add `http` package
├── lib/
│   ├── services/
│   │   └── keepr_intelligence_service.dart   # HTTP client for DS & AI endpoints
│   └── ...                                   # Existing screens/widgets (Home, Add Transaction)
└── backend/
    ├── requirements.txt                      # fastapi, uvicorn, pandas, scikit-learn, joblib, requests, matplotlib, seaborn
    ├── data/
    │   ├── psa_fies_2023.csv                 # Already downloaded: PSA OpenSTAT 2023 FIES Table 7
    │   └── transactions-synthetic.csv        # Downloaded from Hugging Face during training/setup
    ├── macro.py                              # Live World Bank PH CPI fetcher with cached offline fallback
    ├── ds_pipeline.py                        # Cleans PSA FIES 2023, computes budget shares & exports 4 EDA charts
    ├── ds_routes.py                          # FastAPI APIRouter for /api/ds/*
    ├── train_models.py                       # Trains & evaluates AI pipeline + anomaly fences, exports artifacts
    ├── main.py                               # Unified FastAPI server (/health, /api/ds/*, /api/ai/*)
    └── artifacts/
        ├── keepr_ai_bundle.joblib            # Serialized TF-IDF + LogisticRegression + per-category IQR fences
        ├── metrics.json                      # Classification report, ablation study, PH domain shift & latency
        └── charts/                           # Exported PNG charts for Data Science & AI reports
```

---

## 5. Track 1: Data Science Plan (PSA FIES 2023 + World Bank CPI)

### A. Data Sources (No Kaggle)
- **Primary Dataset (Already Downloaded):** `backend/data/psa_fies_2023.csv` — **PSA OpenSTAT 2023 Family Income and Expenditure Survey (Table 7)** (Full Nationwide Export).
  - **Geographic Scope (138 entities):** Nationwide (`"PHILIPPINES"`), all 17 regions (e.g., `"NATIONAL CAPITAL REGION"`, `"REGION IVA - CALABARZON"`), and all provinces & HUCs (e.g., `"BATANGAS"`, `"City of Manila"`, `"Quezon City"`, `"City of Las Piñas"`, `"City of Parañaque"`).
  - **Row, Encoding & Column Structure (5,661 lines total; 5,658 data rows):**
    - Contains **2 header/title lines** above the column header and uses **`cp1252` (Windows-1252) encoding** due to `ñ` characters (`Las Piñas`, `Parañaque`) → parse with `pd.read_csv("backend/data/psa_fies_2023.csv", skiprows=2, encoding="cp1252", na_values=[".."])`.
    - **11 Indicator Columns:** `All Income Groups`, `1st Decile` through `10th Decile`.
    - **41 Major Expenditure Group Rows per location (138 × 41 = 5,658 rows):**
      - Row 1 (`"Total Family Expenditure (in millions)"`) reports aggregate expenditure in **millions of pesos** (e.g., `₱7,091,080.55M` PH, `₱1,335,720.46M` CALABARZON, `₱227,519.31M` Batangas).
      - The remaining 40 rows report **percentage budget shares (`0–100%`)** of total family expenditure. Top-level expenditure groups sum to `~100%`; rows prefixed with `".."` (plus `"Fish and Other Seafood"`) are subcategories. Missing values are encoded as `".."`.
      - *Benchmarking Math:* Compare a user's Keepr category share (`user_category_spend / user_total_expense * 100`) directly against the PSA FIES percentage share for their selected location (default `"PHILIPPINES"`), and compute implied peso expenditure in millions via `total_expenditure_millions * (share_pct / 100.0)` when plotting peso-value comparisons.
- **Live Public Inflation API (with Cached Fallback):**
  - **World Bank Open Data API:** `https://api.worldbank.org/v2/country/PHL/indicator/FP.CPI.TOTL.ZG?format=json&per_page=10`
  - Retrieves Philippine annual CPI inflation (`%`) to measure real purchasing power erosion against nominal `₱` spending.
  - *Parser note:* Scan `response[1]` for the **most recent non-null** `value` (latest year entries are often `null`) and retain a multi-year series + realistic hardcoded fallback (e.g., `3.2%`, year `2024`) so offline demos never break.

### B. Cleaning & Feature Engineering (`backend/ds_pipeline.py`)
1. **Parse PSA OpenSTAT Format:** Load with `skiprows=2`, `encoding="cp1252"`, and `na_values=[".."]`; normalize whitespace and support case-insensitive lookup across all **138** Philippine locations (`PHILIPPINES`, all 17 regions, provinces & HUCs; default `"PHILIPPINES"`).
2. **Separate Totals, Major Groups, and Subcategories:**
   - Extract `"Total Family Expenditure (in millions)"` per location and decile into a totals lookup.
   - Flag top-level major expenditure groups vs. `".."` subcategories (and `"Fish and Other Seafood"`) so pie/bar totals never double-count subcategories.
   - Merge PSA's split `"..Ready Made Food and Other Food Not Elsewhere Classified"` / `"..Ready Made Food and Other Food nec"` rows cleanly.
3. **Budget-Share Benchmarking Table:** Produce a clean mapping from Keepr/AI expense categories (`Food`, `Utilities & Housing`, `Transport`, `Communication`, `Health`, `Education`, `Shopping & Clothing`, `Entertainment`, `Personal Care`, `Others`) to PSA FIES 2023 major expenditure groups across all **138** locations and **11** income indicators.
4. **Inflation Erosion Metric:** Compute real purchasing power erosion (`nominal_php * (cpi_pct / 100.0)`) and real-value equivalent (`nominal_php / (1 + cpi_pct / 100.0)`) using the live/cached World Bank PH CPI rate.

### C. Exploratory Data Analysis Visuals (Exported to `backend/artifacts/charts/`)
1. **`01_regional_budget_comparison.png` — National & Regional Budget Shares Across the Philippines:** Grouped horizontal bar chart comparing top major expenditure shares (`Food`, `Housing & Utilities`, `Transport`, `Health`, `Education`, `Communication`) across `PHILIPPINES` and major regions (e.g., `NATIONAL CAPITAL REGION`, `REGION IVA - CALABARZON`, `REGION VII - CENTRAL VISAYAS`, `REGION XI - DAVAO REGION`, plus nationwide top/bottom province highlights).
2. **`02_engels_law_decile_curve.png` — Income Decile Spending Shift (1st to 10th Decile):** Line/area chart demonstrating Engel's Law across `1st Decile` to `10th Decile` nationwide (`PHILIPPINES`, where Food share drops from `57.6%` → `26.7%` while Housing, Transport, Health, and Financial Services rise).
3. **`03_food_subcategory_breakdown.png` — Food at Home vs. Food Outside the Home & Staples:** Stacked bar chart comparing `Food Consumed at Home` vs. `Food Regularly Consumed Outside the Home` and key food staples (`Bread and Cereals`, `Meat`, `Fish and Other Seafood`) across key Philippine regions/deciles.
4. **`04_ph_cpi_inflation_erosion.png` — Philippine Annual CPI Trend & Purchasing Power Erosion:** Multi-year World Bank PH CPI `%` line chart paired with estimated annual purchasing power erosion on a typical Philippine household budget.

### D. Reusable REST API Contract (`/api/ds/*`)
- `GET /api/ds/locations` — Returns the list of all 138 available PSA FIES 2023 locations (`PHILIPPINES`, regions, provinces, HUCs) so Keepr users can select their local benchmark.
- `GET /api/ds/benchmarks?region=PHILIPPINES&decile=All+Income+Groups` — Returns cleaned PSA FIES 2023 total expenditure (in millions) and major expenditure group percentage shares for any of the 138 locations and 11 income deciles.
- `GET /api/ds/macro-benchmarks` — Returns live/cached Philippine annual CPI inflation `%`, `cpi_year`, multi-year CPI history, and `is_cached_fallback`.
- `GET /api/ds/insights?region=PHILIPPINES&decile=All+Income+Groups` — Returns aggregated PSA FIES insights (top expenditure categories, Food vs. Housing vs. Transport shares, 1st vs. 10th decile gap, and CPI purchasing power erosion).
- `POST /api/ds/analyze-live` — Accepts Keepr's local SQLite transaction list (`[{ "name", "amount", "type", "timestamp", "wallet_type" }]`) plus optional `region` (default `"PHILIPPINES"`) and `decile` (default `"All Income Groups"`), computes the user's actual category percentage shares (`category_spend / total_expense * 100`), compares them against PSA FIES 2023 benchmarks, and merges live World Bank CPI inflation erosion.

---

## 6. Track 2: AI Plan (Hugging Face + PH Merchants, Evaluation & Inference)

### A. Training Data & Selected Algorithms (No Kaggle)
1. **Primary — Automated Expense Categorization:**
   - **Base Dataset (Direct CSV from Hugging Face):** `https://huggingface.co/datasets/DoDataThings/us-bank-transaction-categories-v2/resolve/main/transactions-synthetic.csv` (downloaded/cached to `backend/data/transactions-synthetic.csv`).
   - **Local Philippine Merchant Augmentation (~50 curated examples):** Supplement the **training split only** with ~50 realistic Philippine transaction descriptions mapped to the unified Keepr/PSA categories — e.g., `Jollibee`, `Angkas`, `GrabFood`, `GrabCar`, `Meralco`, `PLDT`, `GCash`, `SM Supermarket`, `Puregold`, `Jeepney pamasahe`, `LRT/MRT fare`, `7-Eleven`, `Mercury Drug`, `Globe load`, `Converge fiber`, `Shopee`, `Lazada`, `McDonald's`, `Mang Inasal`, `Water bill Maynilad`, etc.
   - **Pipeline:** `FeatureUnion` combining `TfidfVectorizer(analyzer="word", ngram_range=(1, 2))` + `TfidfVectorizer(analyzer="char_wb", ngram_range=(2, 4))`, fed into `LogisticRegression(class_weight="balanced", max_iter=1000)` (provides calibrated probabilities via `predict_proba`).
   - **Leak-Free Evaluation:** Perform a stratified 80/20 train-test split on the Hugging Face dataset *before* appending the ~50 Philippine merchant examples to `X_train`. Report primary classification metrics on the untouched 20% Hugging Face test split, and evaluate Philippine localization separately on a dedicated PH smoke-test set.
2. **Secondary — Category-Aware Spending Anomaly Detection:**
   - **Method:** Per-category **IQR upper fence (`Q3 + 1.5 * IQR`)** fitted on normalized PHP-scale expense amounts per category, with a global fallback fence for `"Others"` or small categories. Fast, deterministic, interpretable, and zero-tuning for a 1-day sprint.

### B. AI REST API Contract (`/api/ai/*`)
- `POST /api/ai/predict`
  - **Request JSON:** `{ "name": "GrabFood lunch", "amount": 320.0, "wallet_type": "solo" }`
  - **Response JSON:**
```json
{
  "category": "Food",
  "confidence": 0.91,
  "is_anomaly": false,
  "alert": null
}
```

### C. Required Evaluation Findings (Exported to `backend/artifacts/metrics.json`)
- **Classification Metrics:** Precision, Recall, and **Macro F1-Score** across consolidated categories on the untouched stratified 80/20 Hugging Face test split.
- **Confusion Matrix (`05_confusion_matrix.png`):** Highlight overlapping categories (e.g., food delivery vs. transport/groceries).
- **Ablation Comparison:** Compare plain word-level TF-IDF against combined `word + char_wb` n-grams on the exact same 80/20 split.
- **Domain Shift & Latency Notes:** Document before/after prediction quality on Philippine merchant terms (`Jollibee`, `Angkas`, `Meralco`, `Jeepney pamasahe`, etc.) and measure `/api/ai/predict` response latency (ms).

---

## 7. Flutter UI Integration Specification
1. **Service Layer (`lib/services/keepr_intelligence_service.dart`):**
   - `analyzeTransaction({required String name, required int amountCents, required String walletType})` → converts `amountCents / 100.0` to PHP pesos and calls `POST /api/ai/predict` (2–3s timeout).
   - `fetchLiveInsights({required List<Tx> transactions, required List<Wallet> wallets, String region = 'PHILIPPINES', String decile = 'All Income Groups'})` → calls `POST /api/ds/analyze-live` (falling back to `GET /api/ds/insights` if local list is empty). Converts `tx.amount / 100.0`, maps `tx.type` to `'expense'`/`'income'`, formats `tx.createdAt.toIso8601String()`, and resolves `wallet_type` (`'group'`/`'solo'`) from `KeeprState.wallets`.
2. **Add Transaction Modal (`lib/widgets/transaction_form.dart`):**
   - Only trigger `analyzeTransaction` when `_type == TxType.expense` (skip for `TxType.income`).
   - Trigger via a **"Smart Tag"** button; display a compact suggestion chip (`Suggested: Food (91%)`) that prepends `[Category] ` (stripping any prior `[...]` prefix on edit/re-tag).
   - Raise `LengthLimitingTextInputFormatter(30)` to `60`, and wrap `ExpenseRow`'s left `Column` in `Expanded` + `TextOverflow.ellipsis`.
   - If `is_anomaly == true`, render a non-blocking warning banner above the **Save** button.
3. **Insights Entry Point (`lib/app_shell.dart`):**
   - Add an **Insights** icon button in `AppShell`'s `AppBar` actions on the Home tab opening a modal bottom sheet (`lib/widgets/insights_sheet.dart`) displaying:
     - Top spending category & total `₱` spend
     - User's category budget share vs. **PSA FIES 2023 benchmark** (default `PHILIPPINES`, selectable across all 138 regions/provinces/HUCs)
     - Live **World Bank PH CPI inflation `%`** & estimated purchasing power erosion
     - Clean offline fallback UI with **Retry** when the backend is unreachable
