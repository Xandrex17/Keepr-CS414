# Product Requirements Document (PRD): Keepr Intelligence — Data Science & AI Integration

| Field | Details |
| :--- | :--- |
| **Product** | Keepr (Flutter Personal & Group Expense Tracker) |
| **Extension Scope** | Unified Data Science Analytics & AI Expense Intelligence Backend + Flutter UI Integration |
| **Course Deliverables** | 4th-Year Data Science Final Project (Data Science Explorer) & 4th-Year AI Final Project |
| **Baseline App** | Keepr (3rd-year App Dev / Mobile Computing CS-312 Flutter project) |
| **Timeline** | 1-Day Sprint |
| **Source Context** | [Context.md](./Context.md) |

---

## 1. Executive Summary & Objectives

**Keepr** is an existing offline-first Flutter mobile application originally built by 3rd-year students for their App Dev / Mobile Computing (CS-312) course. It tracks personal (**Solo**) and shared (**Group**) wallets in Philippine pesos (`₱`) using local SQLite (`sqflite`) storage.

This PRD defines the requirements for our **4th-year team** to extend Keepr within a **1-day sprint** to satisfy two **4th-year final course projects** through **one unified Python FastAPI backend** (`backend/`):

1. **Data Science Deliverable (Data Science Explorer):**
   - Clean, normalize, and analyze a real-world Kaggle transaction dataset (`Daily Household Transactions.csv`).
   - Enrich dataset analytics with live macroeconomic APIs (**Frankfurter** exchange rates and **World Bank** Philippine CPI inflation) with cached offline fallbacks.
   - Export publication-ready EDA visualizations and expose reusable analytics endpoints (`/api/ds/*`) consumed by Keepr.
2. **AI Deliverable (Model, Integration & Evaluation Findings):**
   - Train and evaluate a leak-free NLP expense classifier (`FeatureUnion` TF-IDF + `LogisticRegression`) and a category-aware spending anomaly detector (per-category IQR upper fence).
   - Expose real-time inference via `/api/ai/predict` and integrate smart categorization + non-blocking anomaly alerts directly into Keepr's transaction entry flow.
   - Export reproducible evaluation metrics (`metrics.json`, confusion matrix, ablation study, domain-shift & latency notes).

---

## 2. Target Users & User Stories

**Primary Persona:** Filipino university student or young adult using Keepr to track daily personal expenses (`Solo` wallet) and shared outings/household funds (`Group` wallet).

### Core User Stories
- **US-1 (Smart Expense Tagging):** As a user adding an expense (e.g., `"GrabFood lunch"`, `₱320.00`), I want Keepr to suggest a category tag with a confidence score so I can categorize transactions with one tap instead of typing prefixes manually.
- **US-2 (Spending Anomaly Warning):** As a user entering an unusually large expense for its category, I want a non-blocking warning banner before saving so I can catch typos or reconsider overspending without being blocked from saving.
- **US-3 (Live Financial & Macro Insights):** As a user viewing my Home screen, I want to open an **Insights** sheet showing my top spending category, payday vs. regular-day spending patterns, live `PHP` exchange rates, and Philippine CPI inflation impact.
- **US-4 (Offline Resilience):** As a mobile user with no backend connection, I want Keepr to degrade gracefully within 2–3 seconds so I can still record, edit, delete, and undo transactions normally.

---

## 3. System Architecture

```mermaid
flowchart LR
    subgraph Flutter["Keepr Flutter App (Android / iOS)"]
        UI1["TransactionForm\n(Smart Tag + Anomaly Banner)"]
        UI2["AppShell / Insights Sheet\n(DS Summary + Macro Rates)"]
        SVC["KeeprIntelligenceService\n(HTTP Client, 2-3s timeout)"]
        DB[("SQLite (sqflite)\nUnchanged Schema")]
        UI1 --> SVC
        UI2 --> SVC
        UI1 --> DB
    end

    subgraph Backend["Unified Python FastAPI Backend (backend/)"]
        API["main.py\n/api/ds/* & /api/ai/*"]
        MODEL["artifacts/keepr_ai_bundle.joblib\n(TF-IDF + LogReg + IQR Fences)"]
        DATA["data/Daily Household Transactions.csv"]
        API --> MODEL
        API --> DATA
    end

    subgraph External["Public Macro APIs (Cached Fallback)"]
        FX["Frankfurter API\n(INR -> PHP, USD -> PHP)"]
        WB["World Bank API\n(PHL Annual CPI %)"]
    end

    SVC -- "HTTP JSON\n(Pesos = centavos / 100.0)" --> API
    API -- "Live fetch + cache" --> FX
    API -- "Live fetch + cache" --> WB
```

---

## 4. Functional Requirements

### 4.1 Track 1 — Data Science Pipeline & REST API (`backend/`)

| ID | Requirement | Details |
| :--- | :--- | :--- |
| **FR-DS-1** | **Dataset Ingestion & Cleaning** | Load `backend/data/Daily Household Transactions.csv` (~2,461 rows). Separate `Expense` and `Income`; exclude `Transfer-Out`. Impute `"Unspecified"` for missing `Subcategory`. Create `display_note` (fallback to `Category` when `Note` is null) **strictly for EDA/API display only**. |
| **FR-DS-2** | **Date Parsing & Feature Engineering** | Parse mixed date formats with `pd.to_datetime(df['Date'], dayfirst=True, format='mixed')`. Derive `day_of_week`, `month`, and `is_payday_window` (around 15th and 30th/31st). Omit `hour_of_day` from primary charts due to midnight defaults on dateless rows. Consolidate rare expense categories (<15 rows) into `"Others"`. |
| **FR-DS-3** | **Macro API Integration & Caching** | Fetch live `INR -> PHP` and `USD -> PHP` rates from Frankfurter (`https://api.frankfurter.dev/v1/latest?base=INR&symbols=PHP,USD`) to normalize `Amount` into `₱`. Fetch Philippine annual CPI (%) from World Bank (`FP.CPI.TOTL.ZG`), scanning for the **latest non-null** value. Cache responses in memory with realistic hardcoded fallbacks for offline demos. |
| **FR-DS-4** | **Exported EDA Visuals** | `backend/train_models.py` must export 4 PNG charts to `backend/artifacts/charts/`: (1) Category Concentration Pareto Chart, (2) Payday vs. Regular-Day Spending Trends, (3) Payment Mode / Wallet Distribution Box Plot, and (4) Monthly Cashflow vs. CPI Inflation Erosion. |
| **FR-DS-5** | **DS REST Endpoints** | Expose: `GET /api/ds/transactions?category=&mode=&limit=50`, `GET /api/ds/macro-benchmarks`, `GET /api/ds/insights`, and `POST /api/ds/analyze-live` (computes live summary stats from Keepr's local transactions merged with macro benchmarks). |

---

### 4.2 Track 2 — AI Modeling, Inference & Evaluation (`backend/`)

| ID | Requirement | Details |
| :--- | :--- | :--- |
| **FR-AI-1** | **Leak-Free Training Split** | Filter strictly to `Expense` rows with **original non-null `Note`** before performing a stratified 80/20 train-test split. Never include `Category`-imputed notes in training or evaluation. |
| **FR-AI-2** | **Expense Categorization Pipeline** | Build a scikit-learn `Pipeline` using `FeatureUnion` combining `TfidfVectorizer(analyzer="word", ngram_range=(1, 2))` and `TfidfVectorizer(analyzer="char_wb", ngram_range=(2, 4))`, followed by `LogisticRegression(class_weight="balanced", max_iter=1000)`. Optionally append documented PH merchant examples (`Jollibee`, `Angkas`, `GrabFood`, `GrabCar`, `Meralco`, `GCash`, `SM Supermarket`) to the **training split only**. |
| **FR-AI-3** | **Category-Aware Anomaly Detection** | Compute per-category **IQR upper fence (`Q3 + 1.5 * IQR`)** (or Modified Z-Score via MAD) on normalized `₱` expense amounts, with a global fallback fence for `"Others"` or small categories. |
| **FR-AI-4** | **AI Inference Endpoint** | Expose `POST /api/ai/predict` accepting `{ "name", "amount", "wallet_type" }` and returning `{ "category", "confidence", "is_anomaly", "alert" }`. Serialize the pipeline + fences to `backend/artifacts/keepr_ai_bundle.joblib`. |
| **FR-AI-5** | **Evaluation Artifacts** | Export `backend/artifacts/metrics.json` and a confusion matrix PNG covering: Precision, Recall, **Macro F1-Score** on the untouched Kaggle 20% test split; word-only vs. word+char TF-IDF ablation comparison; PH merchant smoke-test notes (domain shift); and measured API inference latency (ms). |

---

### 4.3 Flutter App Integration (`lib/`)

| ID | Requirement | Details |
| :--- | :--- | :--- |
| **FR-UI-1** | **Intelligence HTTP Service** | Create `lib/services/keepr_intelligence_service.dart` using the `http` package with platform-aware base URL (`http://10.0.2.2:8000` on Android, `http://127.0.0.1:8000` on iOS/Desktop, configurable LAN override), 2–3s timeouts, and `try/catch` null-safe fallbacks. |
| **FR-UI-2** | **Accurate Unit & Metadata Mapping** | Always convert `Tx.amount` (stored as `int` centavos) via `amount / 100.0` into PHP pesos before sending to FastAPI. Map `Tx.type` to `'expense'`/`'income'`, `createdAt` to ISO-8601, and resolve `wallet_type` (`'group'`/`'solo'`) from `KeeprState.wallets`. |
| **FR-UI-3** | **Smart Tag & Anomaly Banner** | In `lib/widgets/transaction_form.dart`, add a **"Smart Tag"** trigger (or 500ms debounce) **only when `_type == TxType.expense`**. Render a compact suggestion chip (`Suggested: Food (91%)`) that prepends `[Category] ` to `name` on tap (stripping any existing `[...]` prefix on edit/re-tag). If `is_anomaly == true`, render a non-blocking warning banner above **Save**. |
| **FR-UI-4** | **Tag Length & Overflow Safety** | Increase `LengthLimitingTextInputFormatter(30)` in `lib/widgets/transaction_form.dart` to `60`, and wrap the left title `Column` in `lib/widgets/expense_row.dart` with `Expanded` + `TextOverflow.ellipsis`. |
| **FR-UI-5** | **Insights Modal Bottom Sheet** | Add an **Insights** icon button in `lib/app_shell.dart`'s `AppBar` actions on the Home tab. Tapping it opens a modal bottom sheet displaying top spending category & total `₱` spend, payday vs. regular-day average, and live `PHP` exchange rate + Philippine CPI inflation impact (falling back cleanly if backend is offline). |

---

## 5. API Contracts

### `POST /api/ai/predict`
**Request:**
```json
{
  "name": "GrabFood lunch",
  "amount": 320.0,
  "wallet_type": "solo"
}
```
**Response (`200 OK`):**
```json
{
  "category": "Food",
  "confidence": 0.91,
  "is_anomaly": false,
  "alert": null
}
```

### `POST /api/ds/analyze-live`
**Request:**
```json
{
  "transactions": [
    {
      "name": "[Food] Jollibee",
      "amount": 245.5,
      "type": "expense",
      "timestamp": "2026-12-10T12:30:00.000",
      "wallet_type": "solo"
    }
  ]
}
```
**Response (`200 OK`):**
```json
{
  "source": "live",
  "total_expense_php": 245.5,
  "total_income_php": 0.0,
  "top_category": "Food",
  "payday_avg_php": 0.0,
  "regular_avg_php": 245.5,
  "macro": {
    "inr_to_php": 0.68,
    "usd_to_php": 58.2,
    "ph_cpi_inflation_pct": 3.2,
    "cpi_year": 2024,
    "is_cached_fallback": false
  }
}
```

---

## 6. Non-Functional Requirements & Guardrails

1. **Zero SQLite Schema Changes:** `wallets` and `transactions` tables in `lib/data/keepr_database.dart` remain untouched so existing wallet resets, cascades, and Undo-delete work without regression.
2. **Offline-First Guarantee:** All HTTP requests enforce a 2–3 second timeout. If FastAPI is unreachable, Keepr displays a subtle offline status in Insights and keeps transaction creation/editing 100% functional.
3. **Cross-Platform Network Config:**
   - **Android:** Add `android.permission.INTERNET` and `android:usesCleartextTraffic="true"` to `android/app/src/main/AndroidManifest.xml`.
   - **iOS:** Add `NSAppTransportSecurity` → `NSAllowsArbitraryLoads = true` to `ios/Runner/Info.plist`.
   - **macOS (optional):** Add `com.apple.security.network.client = true` to `macos/Runner/DebugProfile.entitlements`.
   - **FastAPI:** Enable `CORSMiddleware` for local/web testing.
4. **Repository Isolation:** All Python code, datasets, venvs, and artifacts live inside `backend/`. Add `backend/.venv/`, `backend/__pycache__/`, and `*.pyc` to `.gitignore`.
5. **Performance:** `POST /api/ai/predict` should respond in `< 100 ms` locally (model loaded once at server startup).

---

## 7. Acceptance Criteria

- [ ] `backend/train_models.py` runs end-to-end without errors and outputs `keepr_ai_bundle.joblib`, `metrics.json`, 4 EDA PNG charts, and 1 confusion matrix PNG.
- [ ] Reported AI metrics (Precision, Recall, Macro F1, Ablation) are computed strictly on untouched, non-null `Note` Kaggle test records (no data leakage).
- [ ] All `/api/ds/*` and `/api/ai/predict` endpoints return valid JSON in Swagger UI (`/docs`) and continue working when external internet is disconnected (cached fallback).
- [ ] Adding an expense in Keepr with backend running displays a suggested category chip and flags an unusually high amount (e.g., `₱50,000` for Food) with a non-blocking warning banner.
- [ ] Adding an income transaction does **not** trigger expense categorization or anomaly alerts.
- [ ] Editing a `[Category] Name` transaction strips/updates the tag cleanly without duplicating `[Category] [Category] ...` or causing UI text overflow.
- [ ] Tapping **Insights** in Keepr loads live summary metrics + macro rates; stopping the FastAPI server shows a graceful offline fallback without crashing.
- [ ] `flutter test` passes with zero regressions.

---

## 8. 1-Day Sprint Execution Plan & Scope Fallback

| Phase | Timebox | Deliverable |
| :--- | :--- | :--- |
| **1. Data & AI Training** | Hours 1–2 | Place Kaggle CSV in `backend/data/`, build & run `train_models.py`, verify charts + `metrics.json`. |
| **2. FastAPI Backend** | Hours 3–4 | Implement `backend/main.py` (`/api/ds/*` + `/api/ai/predict` + cached macro APIs), verify via `/docs`. |
| **3. Flutter Integration** | Hours 5–6 | Add `http`, `keepr_intelligence_service.dart`, Smart Tag + anomaly banner in `TransactionForm`, Insights sheet in `AppShell`, platform network configs. |
| **4. Demo & Documentation** | Hours 7–8 | End-to-end test (online + offline), record demo video, assemble DS & AI final reports using exported charts and metrics. |

> **Scope-Cut Fallback (if behind schedule):** Defer `POST /api/ds/analyze-live` and point the Insights sheet directly at `GET /api/ds/insights` + `GET /api/ds/macro-benchmarks`. This preserves full DS + AI rubric coverage while cutting integration time.
