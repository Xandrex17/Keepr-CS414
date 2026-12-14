# Keepr Intelligence — Artificial Intelligence Integration

### *Smart Expense Categorization for Student Budget Tracking*

Keepr extends the [original Flutter budget tracker](https://github.com/ry6969/Keepr) with **Smart Tag**, a supervised expense-text classifier integrated through FastAPI. Classification uses a fitted scikit-learn pipeline; device-local preferences and statistical spending checks complement its predictions. Users confirm categories before local persistence.

## At a Glance

| **Model** | **Categories** | **PH Holdout Result** |
| :---: | :---: | :---: |
| Word + character TF-IDF and Logistic Regression | 10 expense categories | 94.59% accepted accuracy at 74% coverage |

The holdout contains curated examples, not representative real-user transactions. Its accepted accuracy is below the project's 95% target.

---

## 1. Problem & AI Objectives

Given description `d`, predict one category `y` from ten supported labels, or **abstain** when the input does not support a suggestion. The integration must preserve explicit manual choices and local saving during API failure.

The learned task is text classification. Exact-description personalization is a lookup mechanism; amount warnings are deterministic statistical rules. Neither mechanism updates classifier parameters at runtime.

---

## 2. Training Data & Preparation

| Data | Purpose |
| --- | --- |
| Synthetic US bank transaction descriptions | 34,542 cleaned expenses: 22,106 fitting, 5,527 validation, and 6,909 test rows |
| Authored Philippine English/Taglish examples | 480 fitting examples, 120 validation inputs, and 100 holdout inputs |
| Legacy Philippine evaluation examples | 30 previously inspected regression examples |

The synthetic source is `DoDataThings/us-bank-transaction-categories-v2`. Its download URL, hashes, and partition counts are recorded in [training_summary.json](backend/artifacts/training_summary.json).

**Preprocessing:** retain debit expenses, exclude income/transfers, map source labels to Keepr categories, and normalize text. Remove all conflicting-label rows and deduplicate by normalized description before stratified splitting: **64% fitting / 16% validation / 20% test**, seed **42**.

Philippine examples enter fitting only. Validation compares sample weights **1, 10, and 30**; the saved model uses **30**, alongside `class_weight="balanced"`. Weight and threshold selection exclude holdout labels. Exact-description disjointness is checked, but related merchant templates can remain.

---

## 3. How the AI Works

### Integration Flow

```mermaid
flowchart TD
    A["Expense description"] --> B{"Local category match?"}
    B -->|Yes| C["Suggested category"]
    B -->|No| D["API: TF-IDF + Logistic Regression"]
    D -->|Passes suggestion policy| C
    D -->|Uncertain or unavailable| E["Manual category selection"]
    C --> F["User reviews and confirms"]
    E --> F
    F --> G["Save to local SQLite"]
```

On a **Smart Tag** tap, the app first checks saved manual preferences, then built-in meal/common-name mappings. Only unmatched descriptions go to the hosted classifier.

### Classification Pipeline

1. **Normalize:** the API removes a leading bracketed prefix; the shared normalizer strips debit/credit markers, case-folds text, and collapses whitespace.
2. **Vectorize:** concatenate two sparse TF-IDF branches using `FeatureUnion`:

| Branch | Configuration | Purpose |
| --- | --- | --- |
| Word | `analyzer="word", ngram_range=(1, 2)` | Terms and phrases such as `tuition fee` |
| Character | `analyzer="char_wb", ngram_range=(2, 4)` | Within-word fragments supporting familiar spelling variants |

Each branch uses smoothed inverse-document frequency and L2 normalization. Conceptually:

```text
idf(t) = log((1 + N) / (1 + df(t))) + 1
x = concatenate(L2_normalize(tf_word × idf_word),
                L2_normalize(tf_char × idf_char))
P(y=k | x) = exp(w_k·x + b_k) / Σ_j exp(w_j·x + b_j)
```

Here, `N` is the fitting-document count, `df(t)` counts documents containing feature `t`, and the fitted classifier learns `w` and `b`.

3. **Classify:** `LogisticRegression(class_weight="balanced", max_iter=1000, random_state=42)` selects `argmax predict_proba(x)`. Balanced class weights reduce majority-class dominance; the sparse linear model supports efficient inference but cannot recover missing purchase context.
4. **Apply policy:** preserve a supplied manual category; otherwise require enabled suggestions, category evidence, and an effective score meeting **0.5262604286304396**. Generic-only text such as `GCash payment` receives score zero and triggers abstention.
5. **Confirm:** accepted predictions return `requires_confirmation: true`.


**Categories:** Food, Utilities & Housing, Transport, Communication, Health, Education, Shopping & Clothing, Entertainment, Personal Care, and Others.

The model uses **description text only**; amount and wallet type are not features. The threshold maximizes validation coverage subject to **at least 30 accepted inputs** and a **95% Wilson lower bound ≥ 0.95** for accepted accuracy. Model scores are not calibrated probabilities of correctness.

### Local Personalization

SharedPreferences stores up to **500 normalized description/category pairs**. Precedence is saved manual preference → meal mapping → common-name mapping → classifier. Only successful manual-category expense saves update preferences. Accepted automatic suggestions do not update memory or retrain the model.

### Personal Spending Warnings

The client supplies the latest **5–1,000 positive expenses** in the same wallet/category, strictly before the candidate timestamp and excluding the edited entry. The server computes pandas quartiles:

```text
IQR = Q3 - Q1
Upper fence = Q3 + 1.5 × IQR
If IQR is zero, upper fence = 1.5 × Q3
```

Warn when `amount > upper_fence > 0`. Five PHP 150 references yield a PHP 225 fence; PHP 900 is flagged. An optional positive allowance is checked first, but the current form supplies none.

Checks use a **500 ms debounce** and reject stale responses. Saving never waits; a fast save may precede the check. IQR flags unusual amounts, not proven errors or fraud.

---

## 4. Evaluation & Limitations

Saved results are available in [metrics.json](backend/artifacts/metrics.json).

| Evaluation | Result | Meaning |
| --- | --- | --- |
| Synthetic test: 6,909 rows | 99.23% accuracy; 99.32% macro F1 | Performance on the synthetic source distribution |
| Word-only comparison | 98.06% synthetic-test accuracy | Character features improved this controlled comparison |
| Curated PH holdout: 80 clear inputs | 92.50% top-1 accuracy | Accuracy before suggestion filtering |
| Full PH holdout: 100 inputs | 70 correct out of 74 suggestions; 74% coverage | Accepted accuracy: 94.59%; 26 inputs received no suggestion |
| Ambiguous PH subset: 20 inputs | All 20 abstained | Behavior on this small authored ambiguity set |

**Accepted accuracy = correct suggestions / all suggestions**; **coverage = suggestions / all inputs**. Macro F1 averages per-class F1 equally. The PH accepted-accuracy 95% Wilson lower bound is **86.91%**, indicating substantial uncertainty despite the 94.59% point estimate.

Important limits:

- Synthetic and authored examples are not independent real-user validation. The inspected holdout should not be repeatedly reused as a fresh final test.
- High-confidence errors remain possible. Warning usefulness and user time savings have not been independently established.
- The saved policy keeps `deployment_enabled: false`. A separate [release configuration](backend/smart_tag_release.json) enables experimental suggestions with mandatory confirmation.
- The system does not perform receipt OCR, use a generative language model, or learn continuously from API requests.

---

## 5. API & Application Integration

**Route:** `POST /api/ai/predict`

```json
{
  "name": "Jollibee chickenjoy",
  "amount": 150,
  "wallet_type": "solo"
}
```

| Response action | App behavior |
| --- | --- |
| `suggest` | Display a category for confirmation |
| `choose_category` | Offer manual category selection |
| `manual` | Preserve the supplied `selected_category`; optionally check spending |

Optional fields: `selected_category`, `history_amounts`, `allowance_php`. Pydantic enforces a nonempty name ≤120 characters, finite nonnegative amounts, supported category/wallet values, and ≤1,000 history values. Invalid inputs return **422**; unloaded-model requests return **503**.

Responses include `category`, `confidence`, `confidence_kind`, `requires_confirmation`, `is_anomaly`, and `anomaly_detection_enabled`. Manual responses use `confidence_kind: manual_choice`; their score of 1.0 denotes category preservation, not verified correctness.

The Dart client converts integer **centavos to pesos**, validates typed responses, and enforces a **three-second headers/body deadline**. Network/status/schema failures return null without blocking SQLite saves. Confirmed categories persist as a single `[Category]` name prefix.

Transactions remain in device SQLite; preferences use SharedPreferences. Hosted requests transmit expense details, so local persistence does not mean all processing stays on the device. The shown API has no application authentication or rate limiting.

The companion Insights feature aggregates spending against PSA/CPI references. Those comparisons are separate from classifier inference.

| File | Responsibility |
| --- | --- |
| [transaction_form.dart](lib/widgets/transaction_form.dart) | Smart Tag, confirmation, and spending feedback |
| [category_memory.dart](lib/services/category_memory.dart) | Local mappings and saved manual preferences |
| [keepr_intelligence_service.dart](lib/services/keepr_intelligence_service.dart) | API calls, deadlines, and money conversion |
| [main.py](backend/main.py) | Request validation, artifact loading, and prediction |
| [train_models.py](backend/train_models.py) | Feature pipeline and classifier training |
| [ai_runtime.py](backend/ai_runtime.py) | Normalization and spending rules |
| [model_evaluation.py](backend/model_evaluation.py) | Metrics, threshold selection, and evaluation charts |

---

## 6. Quick Start

Use **Python 3.12** and Flutter/Dart compatible with [pubspec.yaml](pubspec.yaml). From the repository root in PowerShell:

```powershell
py -3.12 -m venv backend/.venv
backend/.venv/Scripts/python.exe -m pip install -r backend/requirements-dev.txt
backend/.venv/Scripts/python.exe -m backend.verify_deployment
backend/.venv/Scripts/python.exe -m uvicorn backend.main:app --host 0.0.0.0 --port 8000
```

Open `http://127.0.0.1:8000/docs` for Swagger. In another terminal, run the app against the local backend on an Android emulator:

```powershell
flutter pub get
flutter run --dart-define=KEEPR_API_URL=http://10.0.2.2:8000
```

Without an override, the client uses its configured hosted HTTPS URL. A physical phone needs the host's reachable LAN address for local development.

**Checks:**

```powershell
backend/.venv/Scripts/python.exe -m unittest backend.test_api -v
flutter test --concurrency=1
```

Startup loads `classifier.joblib` once, verifies its policy SHA-256 and ten-class contract, and rejects incompatible scikit-learn serialization. No training occurs at startup. See the [backend guide](backend/README.md) for full tests and isolated training; candidate artifacts must use a separate output directory.

---

## 7. Credits & Further Documentation

| Contribution | Members |
| --- | --- |
| 4th-year extension team | Genesis Jim C. Cuasay; Keirk Xandrex M. Brual; Ken Patrick Joshua N. Gaa |
| Original Keepr application | Harry Canalita; Shanlee Yvonne Gupilan; John Laurence Mendoza |

- [Smart Tag API and mobile contract](backend/SMART_TAG.md)
- [QA evidence and remaining checks](backend/QA_REPORT.md)
- [Project documentation and submission checklist](docs/README.md)
- [Original project usage terms](docs/project/BASELINE_TERMS.md)
