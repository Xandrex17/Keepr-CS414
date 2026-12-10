# Project Context: Keepr — Data Science & AI Integration

## 1. Overview & Timeline
- **Goal:** As **4th-year students**, extend **Keepr** (an existing Flutter personal and group expense-tracking app originally built by 3rd-year students for their App Dev / Mobile Computing course) to fulfill two **4th-year final course deliverables** within a **1-day sprint**:
  1. **Data Science Final Project:** Exploratory data analysis (Data Science Explorer format) backed by a real Kaggle dataset, live public macroeconomic APIs, and a reusable REST API integrated into Keepr.
  2. **AI Final Project:** Automated expense categorization (and optional spending anomaly detection) trained on real transaction descriptions, integrated into Keepr's transaction workflow, with documented model evaluation findings.
- **Core Strategy:** Build **one unified Python FastAPI backend** (`backend/`) that serves both the Data Science analytics endpoints and the AI inference endpoint over HTTP, keeping Keepr's Flutter frontend lightweight and offline-resilient.

---

## 2. Existing Codebase Baseline (Keepr)
- **Framework:** Flutter & Dart (Mobile Computing CS-312 course build; `provider` for state).
- **Local Storage:** SQLite (`sqflite`) storing `wallets` and `transactions` locally on-device, plus `shared_preferences` for active wallet filter (`selectedWalletId`) and balance visibility (`balanceHidden`).
- **Important Model Details:**
  - `Tx.amount` is stored as an **`int` in centavos** (e.g., `32000` = `₱320.00`), not `double`. **Always convert `tx.amount / 100.0` to pesos before sending to FastAPI.**
  - `Tx` stores `walletId` (not `wallet_type`) and `type` (`TxType.expense` / `TxType.income`). Resolve `'group'` vs `'solo'` by looking up `wallet.isGroup` from `KeeprState.wallets`.
  - `TransactionForm` currently enforces `LengthLimitingTextInputFormatter(30)` on `name`, and `ExpenseRow` does not wrap the left title `Column` in `Expanded`.
- **Core Features Already Implemented:**
  - Create/edit/delete/reset **Solo** and **Group** wallets (group wallets require 2+ members and display per-member balances).
  - Record **Income** and **Expenses** in Philippine pesos (`₱`) with `name`, `amount`, and optional `date`/`time`.
  - Filter home totals and transaction history by wallet or `All Wallets`; edit/delete transactions with immediate **Undo**.
  - System light/dark theme support.

---

## 3. Engineering Guardrails (1-Day Deadline)
1. **Isolate Python from Flutter:** Place all datasets, training scripts, notebooks, and FastAPI files inside a top-level `backend/` folder so Dart builds and tests do not scan Python environments. Add `backend/.venv/`, `backend/__pycache__/`, and `*.pyc` to `.gitignore`.
2. **Preserve Existing SQLite Schemas:** Avoid altering existing SQLite table columns or database migrations so wallet resets, DAO queries, and undo-delete behavior remain intact.
   - *Category Persistence Workaround:* When saving an AI-predicted category into SQLite, prepend a concise bracketed tag to the existing `name` string (e.g., `[Food] Jollibee`) and strip any existing `[...]` prefix on edit so tags do not duplicate.
   - *UI Guardrails for Tagged Names:* Increase `LengthLimitingTextInputFormatter(30)` in `lib/widgets/transaction_form.dart` to `60` so tagged names are not truncated, and wrap the left `Column` in `lib/widgets/expense_row.dart` with `Expanded` + `TextOverflow.ellipsis` to prevent horizontal overflow.
3. **Maintain Offline-First Fallback:** Wrap all Flutter HTTP calls in short timeouts (2–3 seconds) and `try/catch` blocks. If the FastAPI server is unreachable, Keepr must still allow manual transaction entry and normal wallet usage without errors.
4. **Local Network & Platform Configuration:**
   - Android Emulator base URL: `http://10.0.2.2:8000`
   - iOS Simulator / Desktop base URL: `http://127.0.0.1:8000`
   - Physical device over hotspot/LAN: `http://<HOST_LAN_IP>:8000`
   - **Android:** Add `<uses-permission android:name="android.permission.INTERNET"/>` to `android/app/src/main/AndroidManifest.xml` (currently only in `debug/`) and enable cleartext HTTP (`android:usesCleartextTraffic="true"`).
   - **iOS:** Add `NSAppTransportSecurity` → `NSAllowsArbitraryLoads` (`true`) in `ios/Runner/Info.plist` for local HTTP testing.
   - **macOS Desktop (if used):** Add `com.apple.security.network.client` (`true`) to `macos/Runner/DebugProfile.entitlements`.
   - **FastAPI:** Enable `CORSMiddleware` in `backend/main.py` so Flutter Web or local tooling requests are not blocked.

---

## 4. Target Directory Layout
```text
<keepr-repo-root>/
├── Context.md
├── pubspec.yaml                  # Add `http` package
├── lib/
│   ├── services/
│   │   └── keepr_intelligence_service.dart   # HTTP client for DS & AI endpoints
│   └── ...                       # Existing screens/widgets (Home, Add Transaction)
└── backend/
    ├── requirements.txt          # fastapi, uvicorn, pandas, scikit-learn, joblib, requests, matplotlib, seaborn
    ├── data/
    │   └── Daily Household Transactions.csv  # Kaggle dataset
    ├── train_models.py           # Cleans data, trains & serializes AI pipeline, exports EDA charts & metrics
    ├── main.py                   # Unified FastAPI server (/api/ds/* and /api/ai/*)
    └── artifacts/
        ├── keepr_ai_bundle.joblib
        ├── metrics.json          # Exported classification report, ablation & latency findings
        └── charts/               # Exported PNG charts for Data Science Explorer report
```

---

## 5. Track 1: Data Science Plan (Data Science Explorer)

### A. Data Sources
- **Primary Dataset:** Kaggle **Daily Transactions Dataset** (`prasad22/daily-transactions-dataset` — `Daily Household Transactions.csv`, ~2,461 rows).
  - Columns: `Date`, `Mode`, `Category`, `Subcategory`, `Note`, `Amount`, `Income/Expense`, `Currency`.
  - Schema Mapping: `Note` → transaction `name`, `Mode` → wallet mode (`Cash`, `Credit Card`, `Bank`), `Amount` → numeric value, `Date` → timestamp.
- **Public Live APIs (with Cached Fallback):**
  - **Frankfurter API** (`https://api.frankfurter.dev/v1/latest?base=INR&symbols=PHP,USD`): Converts native dataset amounts (`INR`) to Philippine pesos (`₱`) using live exchange rates.
  - **World Bank Open Data API** (`https://api.worldbank.org/v2/country/PHL/indicator/FP.CPI.TOTL.ZG?format=json`): Retrieves Philippine annual CPI inflation (%) to evaluate real purchasing power erosion against nominal `₱` spend. *Parser note:* Scan the response array for the **most recent non-null** `value` (current/latest year entries are often `null`), and cache both API responses with realistic hardcoded fallbacks so demos never break offline.

### B. Cleaning & Feature Engineering (`backend/train_models.py`)
1. **Filter Transaction Types:** Separate `Expense` and `Income`; exclude internal `Transfer-Out` rows so transfers do not inflate spending metrics.
2. **Handle Missing Values (No AI Data Leakage):** Impute `"Unspecified"` for missing `Subcategory` values. For **EDA and REST display only**, fall back to `Category` when `Note` is null (`display_note`). **Never** use `Category`-imputed notes for AI model training—filter strictly to rows with original non-null `Note` before splitting/training.
3. **Currency Normalization:** Convert `Amount` into `PHP` (`₱`) using the live/cached Frankfurter rate.
4. **Temporal Features:** Parse mixed date strings with `pd.to_datetime(df['Date'], dayfirst=True, format='mixed')` to compute `day_of_week`, `month`, and `is_payday_window` (dates around the 15th and 30th/31st). *(Omit `hour_of_day` from primary charts since many rows lack time components and default to `00:00`.)*
5. **Consolidate Rare Categories:** Group expense categories with very few records (<15 rows) into `"Others"` for cleaner visualizations and balanced modeling.

### C. Exploratory Data Analysis Visuals (for Video & Report)
1. **Category Concentration (Pareto Chart):** Top expense categories driving total `₱` outflow.
2. **Payday & Day-of-Week Trends (Line/Bar Chart):** Median spend and transaction volume across pay-cycle windows vs. mid-month days.
3. **Payment Mode / Wallet Distribution (Box Plot):** Spending spread across cash vs. bank/card modes (analogous to solo vs. group wallets).
4. **Monthly Cashflow vs. CPI Inflation Erosion:** Net monthly balance (`Income - Expense`) alongside inflation-adjusted purchasing power impact.

### D. Reusable REST API Contract (`/api/ds/*`)
- `GET /api/ds/transactions?category=&mode=&limit=50` — Returns cleaned, `₱`-normalized records.
- `GET /api/ds/macro-benchmarks` — Returns live/cached `INR -> PHP` rate, `USD -> PHP` rate, and Philippine CPI inflation `%`.
- `GET /api/ds/insights` — Returns aggregated EDA metrics (category totals, payday vs. regular spend averages, inflation erosion estimate).
- `POST /api/ds/analyze-live` — Accepts Keepr's local SQLite transaction list (`[{ "name", "amount", "type", "timestamp", "wallet_type" }]`) and computes live summary stats merged with macro benchmarks so Keepr's UI updates dynamically when new entries are added during demos.

---

## 6. Track 2: AI Plan (Model, Integration & Findings)

### A. Selected Algorithms
1. **Primary — Automated Expense Categorization:**
   - **Pipeline:** `FeatureUnion` combining `TfidfVectorizer(analyzer="word", ngram_range=(1, 2))` + `TfidfVectorizer(analyzer="char_wb", ngram_range=(2, 4))`, fed into `LogisticRegression(class_weight="balanced", max_iter=1000)` (produces calibrated probabilities directly via `predict_proba`).
   - **Training Data & Leak-Free Evaluation:** Filter to `Expense` rows with **original non-null `Note`** → `Category` pairs and perform a stratified 80/20 train-test split first. Report all primary evaluation metrics on the untouched Kaggle 20% test split. To handle regional vocabulary shift in live demos, optionally append a small, documented set of Philippine merchant examples (`Jollibee`, `Angkas`, `GrabFood`, `GrabCar`, `Meralco`, `GCash`, `SM Supermarket`) to the **training set only** (never the Kaggle test split) and document behavior on a separate PH smoke-test list.
2. **Secondary — Category-Aware Spending Anomaly Detection:**
   - **Method:** Per-category **IQR upper fence (`Q3 + 1.5 * IQR`)** (or Modified Z-Score via MAD) fitted on normalized `₱` expense amounts, with a global fallback fence for `"Others"` or small categories. Fast, deterministic, interpretable, and well-suited for 1D skewed spending amounts without the variance/overhead of per-category `IsolationForest`.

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

### C. Required Evaluation Findings (Exported During Training)
- **Classification Metrics:** Precision, Recall, and **Macro F1-Score** across consolidated categories on a stratified 80/20 train-test split.
- **Confusion Matrix:** Highlight overlapping categories (e.g., transport vs. food delivery).
- **Ablation Comparison:** Compare plain word-level TF-IDF against combined character + word n-grams on noisy/abbreviated user notes.
- **Domain Shift & Latency Notes:** Document behavior on Philippine vs. Kaggle Indian merchant terms and measure API response latency (ms).

---

## 7. Flutter UI Integration Specification
1. **Service Layer (`lib/services/keepr_intelligence_service.dart`):**
   - `analyzeTransaction({required String name, required double amountPesos, required String walletType})` → calls `POST /api/ai/predict` (caller passes `cents / 100.0`).
   - `fetchLiveInsights(List<Map<String, dynamic>> localTransactions)` → calls `POST /api/ds/analyze-live` (falling back to `GET /api/ds/insights` if local list is empty). Each map converts `tx.amount / 100.0` to pesos, maps `tx.type` to `'expense'`/`'income'`, formats `tx.createdAt.toIso8601String()`, and resolves `wallet_type` (`'group'`/`'solo'`) from `KeeprState.wallets`.
2. **Add Transaction Modal (`lib/widgets/transaction_form.dart`):**
   - Only trigger `analyzeTransaction` when `_type == TxType.expense` (skip for `TxType.income` so salaries/allowances are not misclassified or flagged as spending anomalies).
   - Trigger via a **"Smart Tag"** button (preferred for a 1-day sprint to avoid noisy debounced requests on mobile keyboards) or a 500ms debounce after `name` is non-empty.
   - Display a compact suggestion chip (`Suggested: Food (91%)`) that the user can accept or override.
   - If `is_anomaly == true`, render a non-blocking warning banner above the **Save** button.
3. **Insights Entry Point (`lib/app_shell.dart` or `lib/widgets/home_card.dart`):**
   - Add an **Insights** icon button in `AppShell`'s `AppBar` actions on the Home tab (recommended over crowding `HomeCard`'s fixed `1.8` aspect ratio) opening a modal bottom sheet that displays:
     - Top spending category & total `₱` spend
     - Payday vs. regular-day average comparison
     - Live `PHP` exchange rate & annual CPI inflation impact