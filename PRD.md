# Product Requirements Document (PRD): Keepr Intelligence — Data Science & AI Integration

| Field | Details |
| :--- | :--- |
| **Product** | Keepr (Flutter Personal & Group Expense Tracker) |
| **Extension Scope** | Unified Data Science Benchmarking & AI Expense Intelligence Backend + Flutter UI Integration |
| **Course Deliverables** | This repo: AI Final Project (#6-#10). Separate DS submission: `jimcsy/Keepr-Data-Science-CS-412`. Shared DS runtime integration remains available. |
| **Baseline App** | Keepr (3rd-year App Dev / Mobile Computing CS-312 Flutter project) |
| **Timeline** | 1-Day Sprint (3-Member Team) |
| **Source Context** | [Context.md](./Context.md) · [ISSUES.md](./ISSUES.md) |

---

## 1. Executive Summary & Objectives

**Keepr** is an existing offline-first Flutter mobile application originally built by 3rd-year students for their App Dev / Mobile Computing (CS-312) course. It tracks personal (**Solo**) and shared (**Group**) wallets in Philippine pesos (`₱`) using local SQLite (`sqflite`) storage.

This PRD defines the requirements for our **4th-year team** to extend Keepr within a **1-day sprint** to satisfy two **4th-year final course projects** through **one unified Python FastAPI backend** (`backend/`), with **no Kaggle datasets**:

1. **Data Science Deliverable (Official Philippine Household Benchmarking):**
   - Clean and analyze the official **PSA OpenSTAT 2023 Family Income and Expenditure Survey (FIES Table 7)** (`backend/data/psa_fies_2023.csv`) covering **all 138 Philippine locations** (`PHILIPPINES`, all 17 regions including `NATIONAL CAPITAL REGION` and `REGION IVA - CALABARZON`, plus all provinces & HUCs including `BATANGAS`) across 41 expenditure groups and 11 income decile indicators (5,658 data rows).
   - Enrich household expenditure analysis with live **World Bank Open Data API** Philippine annual CPI inflation (`%`) with cached offline fallback.
   - Export 4 publication-ready EDA visualizations and expose reusable benchmarking endpoints (`/api/ds/*`) consumed by Keepr.
2. **AI Deliverable (Model, Localization, Integration & Evaluation Findings):**
   - Train and evaluate a leak-free NLP expense classifier (`FeatureUnion` TF-IDF + `LogisticRegression`) on the **Hugging Face synthetic bank transaction dataset** (`DoDataThings/us-bank-transaction-categories-v2`), supplemented on the training split with **~50 local Philippine merchant examples** (`Jollibee`, `Angkas`, `GrabFood`, `Meralco`, `PLDT`, `GCash`, `SM Supermarket`, `Puregold`, `Jeepney pamasahe`, etc.).
   - Add per-category IQR upper fence spending anomaly detection, expose real-time inference via `/api/ai/predict`, and integrate smart tagging + non-blocking anomaly alerts into Keepr's transaction modal.
   - Export reproducible evaluation findings (`metrics.json`, confusion matrix PNG, ablation comparison, PH domain-shift tests, and API latency).

---

## 2. Target Users & User Stories

**Primary Persona:** Filipino university student or young adult anywhere in the Philippines using Keepr to track daily personal expenses (`Solo` wallet) and shared household/outing funds (`Group` wallet).

### Core User Stories
- **US-1 (Smart Expense Tagging):** As a user adding an expense (e.g., `"Jollibee lunch"` or `"Jeepney pamasahe"`), I want Keepr to suggest a category tag with a confidence score so I can categorize transactions with one tap without altering Keepr's SQLite schema.
- **US-2 (Spending Anomaly Warning):** As a user entering an unusually large expense for its predicted category, I want a non-blocking warning banner before saving so I can catch typos or overspending without being prevented from saving.
- **US-3 (PSA FIES 2023 & CPI Insights):** As a user viewing my Home screen, I want to open an **Insights** sheet comparing my actual category budget shares (`%`) against official **PSA FIES 2023** benchmarks (default `PHILIPPINES`, selectable across all 138 regions, provinces, and HUCs) alongside live **World Bank PH CPI inflation** impact.
- **US-4 (Offline Resilience):** As a mobile user without backend access, I want Keepr to time out gracefully in 2–3 seconds so I can still record, edit, delete, and undo transactions normally.

---

## 3. System Architecture

```mermaid
flowchart LR
    subgraph Flutter["Keepr Flutter App (Android / iOS)"]
        UI1["TransactionForm\n(Smart Tag + Anomaly Banner)"]
        UI2["AppShell / Insights Sheet\n(PSA FIES Benchmark + PH CPI)"]
        SVC["KeeprIntelligenceService\n(HTTP Client, 2-3s timeout)"]
        DB[("SQLite (sqflite)\nUnchanged Schema")]
        UI1 --> SVC
        UI2 --> SVC
        UI1 --> DB
    end

    subgraph Backend["Unified Python FastAPI Backend (backend/)"]
        API["main.py + ds_routes.py\n/api/ds/* & /api/ai/*"]
        MODEL["artifacts/keepr_ai_bundle.joblib\n(TF-IDF + LogReg + IQR Fences)"]
        PSA["data/psa_fies_2023.csv\n(PSA OpenSTAT 2023 FIES Table 7)"]
        API --> MODEL
        API --> PSA
    end

    subgraph External["External Data & APIs"]
        WB["World Bank Open Data API\n(PHL Annual CPI %, cached fallback)"]
        HF["Hugging Face CSV (Training Only)\n+ ~50 PH Merchant Examples"]
    end

    SVC -- "HTTP JSON\n(Pesos = centavos / 100.0)" --> API
    API -- "Live fetch + cache" --> WB
    HF -. "Offline training\n(train_models.py)" .-> MODEL
```

---

## 4. Functional Requirements

### 4.1 Track 1 — Data Science Pipeline & REST API (`backend/`)

| ID | Requirement | Details |
| :--- | :--- | :--- |
| **FR-DS-1** | **PSA FIES 2023 Ingestion & Cleaning** | Load `backend/data/psa_fies_2023.csv` using `pd.read_csv(..., skiprows=2, encoding="cp1252", na_values=[".."])` (skipping PSA's 2 header title lines and handling `ñ` in `Las Piñas`/`Parañaque`). Cover all **138** Philippine locations (`PHILIPPINES`, 17 regions, provinces & HUCs), 41 Major Expenditure Groups, and 11 Indicators (`All Income Groups` + `1st`–`10th Decile`; 5,658 data rows). Separate `"Total Family Expenditure (in millions)"` from category rows and flag `".."` subcategories (plus `"Fish and Other Seafood"`) to prevent double-counting. |
| **FR-DS-2** | **Percentage Budget-Share Benchmarking** | Use PSA FIES category percentage shares (`0–100%`) directly for benchmarking (and compute `category_value / total_family_expenditure * 100` for any peso-valued totals, plus implied pesos in millions via `total_millions * (share_pct / 100.0)`). Map Keepr/AI expense categories cleanly to PSA major expenditure groups. |
| **FR-DS-3** | **Live World Bank CPI API & Caching** | Fetch Philippine annual CPI inflation (`%`) from `https://api.worldbank.org/v2/country/PHL/indicator/FP.CPI.TOTL.ZG?format=json&per_page=10` (1s connect/read timeout; successful responses cached for 1 hour, offline fallback cached for 15s to reduce repeated waits within Flutter’s 3s timeout). Scan `response[1]` for the **most recent non-null** `value` and retain the multi-year series. Cache in memory with a realistic hardcoded offline fallback (`3.2%`, `2024`). |
| **FR-DS-4** | **Exported EDA Visuals** | `backend/ds_pipeline.py` exports 4 PNG charts (`dpi=150`, non-interactive `Agg` backend) to `backend/artifacts/charts/`: (1) National & Regional Budget Shares Across the Philippines, (2) Engel's Law 1st–10th Decile Spending Shift, (3) Food at Home vs. Food Outside & Staples Breakdown, and (4) PH Annual CPI Trend & Purchasing Power Erosion. |
| **FR-DS-5** | **DS REST Endpoints** | Expose via `backend/ds_routes.py`: `GET /api/ds/locations`, `GET /api/ds/benchmarks`, `GET /api/ds/macro-benchmarks`, `GET /api/ds/insights`, and `POST /api/ds/analyze-live` (computes user category `%` shares from Keepr transactions, compares against PSA FIES 2023 benchmarks for any of the 138 Philippine locations — defaulting to `PHILIPPINES` — and merges live World Bank CPI erosion). |

---

### 4.2 Track 2 — AI Modeling, Inference & Evaluation (`backend/`)

| ID | Requirement | Details |
| :--- | :--- | :--- |
| **FR-AI-1** | **Hugging Face Dataset + PH Augmentation** | Download/load `transactions-synthetic.csv` from `https://huggingface.co/datasets/DoDataThings/us-bank-transaction-categories-v2/resolve/main/transactions-synthetic.csv`. Consolidate categories cleanly to align with Keepr/PSA expenditure buckets. Perform a stratified 80/20 train-test split **before** appending ~50 curated Philippine merchant examples (`Jollibee`, `Angkas`, `GrabFood`, `GrabCar`, `Meralco`, `PLDT`, `GCash`, `SM Supermarket`, `Puregold`, `Jeepney pamasahe`, etc.) to the **training split only**. |
| **FR-AI-2** | **Expense Categorization Pipeline** | Build a scikit-learn `Pipeline` using `FeatureUnion` combining `TfidfVectorizer(analyzer="word", ngram_range=(1, 2))` and `TfidfVectorizer(analyzer="char_wb", ngram_range=(2, 4))`, fed into `LogisticRegression(class_weight="balanced", max_iter=1000)`. |
| **FR-AI-3** | **Category-Aware Anomaly Detection** | Fit per-category **IQR upper fence (`Q3 + 1.5 * IQR`)** on PHP-normalized expense amounts per category, with a global fallback fence for `"Others"` or sparse categories. |
| **FR-AI-4** | **AI Inference Endpoint** | Expose `POST /api/ai/predict` in `backend/main.py` accepting `{ "name", "amount", "wallet_type" }` (stripping any existing `[Category] ` prefix before classifying) and returning `{ "category", "confidence", "is_anomaly", "alert" }`. Load `backend/artifacts/keepr_ai_bundle.joblib` once at startup. |
| **FR-AI-5** | **Evaluation Artifacts** | Export `backend/artifacts/metrics.json` and `backend/artifacts/charts/05_confusion_matrix.png` covering: Precision, Recall, and **Macro F1-Score** on the untouched 20% Hugging Face test split; word-only vs. word+char TF-IDF ablation; before/after PH merchant smoke-test results (domain shift); and measured `/api/ai/predict` latency (ms). |

---

### 4.3 Flutter App Integration (`lib/`)

| ID | Requirement | Details |
| :--- | :--- | :--- |
| **FR-UI-1** | **Intelligence HTTP Service** | Create `lib/services/keepr_intelligence_service.dart` using `http` with platform-aware base URL (`10.0.2.2:8000` on Android, `127.0.0.1:8000` on iOS/Desktop, optional `--dart-define=KEEPR_API_URL` LAN override), 2–3s timeouts, and null-safe `try/catch` fallbacks. |
| **FR-UI-2** | **Accurate Unit & Metadata Mapping** | Always convert `Tx.amount` (`int` centavos) via `amount / 100.0` to PHP pesos before calling FastAPI. Map `Tx.type` to `'expense'`/`'income'`, `createdAt` to ISO-8601, and resolve `wallet_type` (`'group'`/`'solo'`) from `KeeprState.wallets`. |
| **FR-UI-3** | **Smart Tag & Anomaly Banner** | In `lib/widgets/transaction_form.dart`, add a **"Smart Tag"** trigger **only when `_type == TxType.expense`** (skip/clear for `TxType.income`). Render a suggestion chip (`Suggested: Food (91%)`) that prepends `[Category] ` to `name` on tap (stripping any prior `[...]` prefix on edit/re-tag). If `is_anomaly == true`, show a non-blocking warning banner above **Save**. |
| **FR-UI-4** | **Tag Length & Overflow Safety** | Raise `LengthLimitingTextInputFormatter(30)` in `lib/widgets/transaction_form.dart` to `60`, and wrap the left title `Column` in `lib/widgets/expense_row.dart` with `Expanded` + `TextOverflow.ellipsis`. |
| **FR-UI-5** | **Insights Modal Bottom Sheet** | Add an **Insights** icon button in `lib/app_shell.dart`'s `AppBar` actions on the Home tab opening `lib/widgets/insights_sheet.dart`, displaying total `₱` spend, top category, user budget share vs. **PSA FIES 2023** benchmark (default `PHILIPPINES`, selectable across all 138 locations), live **World Bank PH CPI** erosion, and an offline fallback state with **Retry**. |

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
  "region": "PHILIPPINES",
  "decile": "All Income Groups",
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
  "region": "PHILIPPINES",
  "decile": "All Income Groups",
  "total_expense_php": 245.5,
  "total_income_php": 0.0,
  "top_category": "Food",
  "category_comparison": [
    {
      "category": "Food",
      "user_spend_php": 245.5,
      "user_share_pct": 100.0,
      "psa_benchmark_pct": 40.9,
      "variance_pct": 59.1
    }
  ],
  "inflation_erosion_php": 7.86,
  "macro": {
    "ph_cpi_inflation_pct": 3.2,
    "cpi_year": 2024,
    "is_cached_fallback": false
  }
}
```

---

## 6. Non-Functional Requirements & Guardrails

1. **Zero SQLite Schema Changes:** `wallets` and `transactions` tables in `lib/data/keepr_database.dart` remain untouched so wallet resets, cascades, and Undo-delete keep working without regression.
2. **Offline-First Guarantee:** All Flutter HTTP requests enforce a 2–3 second timeout. If FastAPI is unreachable, Insights displays an offline fallback and transaction CRUD works 100% locally.
3. **Cross-Platform Network Config:**
   - **Android:** Add `android.permission.INTERNET` and `android:usesCleartextTraffic="true"` to `android/app/src/main/AndroidManifest.xml`.
   - **iOS:** Add `NSAppTransportSecurity` → `NSAllowsArbitraryLoads = true` to `ios/Runner/Info.plist`.
   - **macOS (optional):** Add `com.apple.security.network.client = true` to `macos/Runner/DebugProfile.entitlements`.
   - **FastAPI:** Enable `CORSMiddleware` in `backend/main.py`.
4. **Repository Isolation:** All Python code, datasets, venvs, and artifacts live inside `backend/`. Add `backend/.venv/`, `backend/__pycache__/`, and `*.pyc` to `.gitignore`.
5. **Performance:** `POST /api/ai/predict` responds in `< 100 ms` locally (model loaded once at startup).

---

## 7. Acceptance Criteria

- [ ] `backend/ds_pipeline.py` parses `backend/data/psa_fies_2023.csv` (`skiprows=2`, `encoding="cp1252"`, `na_values=[".."]`) across all 138 Philippine locations cleanly and exports all 4 EDA PNG charts to `backend/artifacts/charts/`.
- [ ] `backend/train_models.py` trains on the Hugging Face CSV + training-only PH merchant examples, exports `keepr_ai_bundle.joblib`, `metrics.json`, and `05_confusion_matrix.png` with zero test-set leakage.
- [ ] All `/api/ds/*` and `/api/ai/predict` endpoints return valid `200 OK` JSON in Swagger UI (`/docs`) and survive offline disconnects via cached World Bank CPI fallback.
- [ ] Adding an expense in Keepr displays a Smart Tag suggestion chip and flags extreme amounts with a non-blocking warning banner; adding an income skips both.
- [ ] Editing a `[Category] Name` transaction strips/replaces the tag cleanly without duplication or UI text overflow.
- [ ] Tapping **Insights** in Keepr shows live user spending shares vs. PSA FIES 2023 benchmarks + World Bank PH CPI erosion, and falls back gracefully when offline.
- [ ] `flutter test` passes with zero regressions.

---

## 8. 1-Day Sprint Execution Plan (3-Member Parallel Tracks)

| Track / Owner | Issues | Key Deliverables |
| :--- | :--- | :--- |
| **Member 1 (`jimcsy`) — Data Science** | `#1–#5` | `backend/` scaffold, `psa_fies_2023.csv` cleaning, World Bank CPI fetcher, 4 EDA charts, `/api/ds/*` routes |
| **Member 2 (`Xandrex17`) — AI & Backend Core** | `#6–#10` | Hugging Face + ~50 PH merchants TF-IDF+LogReg model, IQR fences, `metrics.json` + confusion matrix, `main.py` + `/api/ai/predict`, latency/QA |
| **Member 3 — Flutter Integration** | `#11–#15` | `http` + platform network configs, `KeeprIntelligenceService`, Smart Tag + anomaly banner in `TransactionForm`, `ExpenseRow` overflow fix, `InsightsSheet` + `flutter test` |

> **Scope-Cut Fallback (if behind schedule):** Defer `POST /api/ds/analyze-live` and point `InsightsSheet` directly at `GET /api/ds/insights` + `GET /api/ds/macro-benchmarks`. Full DS + AI rubric coverage remains intact.
