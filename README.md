# Keepr Intelligence — Artificial Intelligence (CS-414)

**Keepr uses supervised machine learning to suggest categories for student expenses.** Smart Tag turns short descriptions such as `Jollibee chickenjoy` into one of ten budget categories. A student reviews the suggestion before saving. Confirmed categories also give Keepr the inputs it needs to compare similar expenses over time and show where money goes.

This CS-414 project extends the existing Flutter budget tracker with a Python inference API and its in-app integration. The companion CS-412 project provides the household spending benchmarks and inflation context used in Insights. [Original Keepr](https://github.com/ry6969/Keepr) · [Companion Data Science project](https://github.com/jimcsy/Keepr-CS412)

## At a Glance

| Feature | In the app | How it works |
| :--- | :--- | :--- |
| **Smart Tag** | Edit a suggested expense category or choose one manually | On-device exact matches and a supervised text classifier |
| **Spending check** | See a warning with the usual upper range in pesos | An IQR rule uses earlier expenses in the same wallet and category |
| **Insights** | Compare wallet spending with Philippine household benchmarks | Saved tags feed category totals, with inflation context alongside |

## 1. Problem Statement & AI Objective

Make expense categorization easier while keeping the student in control. Transaction descriptions are short, often mix Filipino and English, and sometimes name only a payment method. The classifier ranks ten categories from the description. A decision policy withholds weak suggestions, and the Flutter form lets students choose, correct, or leave a category blank. Entries save to device SQLite even when the API is unavailable.

## 2. Training Data & Smart Tag Algorithm

### Training and Philippine localization

| Dataset | Examples | Split or purpose |
| :--- | ---: | :--- |
| Synthetic US bank transactions | 34,542 | 22,106 fitting · 5,527 validation · 6,909 test |
| Curated Philippine English and Taglish | 700 | 480 fitting · 120 validation · 100 holdout |
| Earlier Philippine descriptions | 30 | Regression comparison before and after localization |

The synthetic pipeline retains debit expenses, removes income and transfers, and maps source labels to Keepr's categories. It drops descriptions with conflicting labels and deduplicates normalized text before a stratified 64% / 16% / 20% split with seed 42. For localization, the team compared sample weights of 1, 10, and 30 on the Philippine validation split and selected 30.

The source dataset is published under the **MIT license**. The training summary records its source, hashes and partition counts. The split checks prevent exact normalized descriptions from crossing partitions. Related merchant templates can still occur in multiple partitions. [Hugging Face dataset card](https://huggingface.co/datasets/DoDataThings/us-bank-transaction-categories-v2) · [Philippine corpus](backend/data/ph_localization_corpus.json) · [Training summary](backend/artifacts/training_summary.json)

### Classification and suggestion policy

**Word and character TF-IDF with balanced multiclass logistic regression** fits this task because the output is one label from a fixed taxonomy and short descriptions contain useful words, phrases, and spelling fragments. The model operates on sparse features, which keeps inference lightweight, and the team can measure what character features add by training a word-only baseline on the same data.

| Stage | Method |
| :--- | :--- |
| **Normalize** | Strip the leading transaction tag, case-fold the text, and collapse whitespace |
| **Extract features** | Join word unigrams and bigrams with character 2–4-grams inside word boundaries (`char_wb`) |
| **Rank categories** | Use balanced logistic regression and convert its ten scores to a class distribution with softmax |
| **Decide whether to suggest** | Require a word outside the generic transaction vocabulary and an uncalibrated top score of at least **0.5263** (rounded) |

A scikit-learn `FeatureUnion` joins the two TF-IDF branches, each with smoothed inverse document frequency and L2 normalization. Word features capture phrases like `tuition fee`, and character fragments preserve partial matches across merchant spellings. The classifier uses `class_weight="balanced"`, `max_iter=1000`, and `random_state=42`. Balanced weights give rarer categories more influence during fitting. Generic descriptions such as `GCash payment` go to manual selection.

The classifier uses description text as its sole feature. Amount and earlier expenses are used separately to check spending. The ten labels are Food, Utilities & Housing, Transport, Communication, Health, Education, Shopping & Clothing, Entertainment, Personal Care, and Others. [Training pipeline](backend/train_models.py) · [Suggestion policy](backend/artifacts/classification_policy.json) · [scikit-learn TF-IDF](https://scikit-learn.org/stable/modules/feature_extraction.html#tfidf-term-weighting) · [scikit-learn logistic regression](https://scikit-learn.org/stable/modules/linear_model.html#logistic-regression)

The threshold was selected on the Philippine validation set to maximize coverage while accepting at least 30 inputs and keeping the lower endpoint of the 95% Wilson interval for accepted accuracy at or above 95%. The holdout supplied the final comparison against that target. [Threshold selection code](backend/model_evaluation.py) · [NIST confidence intervals](https://www.itl.nist.gov/div898/handbook/prc/section2/prc241.htm)

## 3. Key Model Evaluation Findings

### Classifier comparisons

| Evaluation set | Inputs | Change tested | Accuracy |
| :--- | ---: | :--- | ---: |
| Synthetic US test | 6,909 | Add character features to word features | 98.06% → **99.23%** |
| Earlier Philippine regression | 30 | Add Philippine fitting examples | 33.33% → **93.33%** |

Character features improved synthetic-test accuracy by **1.17 percentage points** and raised macro F1 from 98.47% to 99.32%. On the earlier Philippine descriptions, correct predictions rose from 10 to 28 out of 30 after localization. [Model metrics](backend/artifacts/metrics.json) · [Per-class confusion matrix](backend/artifacts/charts/06_ph_localization_confusion_matrix.png)

### Suggestion policy

| Philippine split | Correct / suggested | Accepted accuracy | Coverage |
| :--- | ---: | ---: | ---: |
| Validation (120 inputs) | 94 / 94 | 100% | 78.33% |
| **Holdout (100 inputs)** | **70 / 74** | **94.59%** | **74%** |

Accepted accuracy measures correctness among suggestions. Coverage measures how often the model suggests. The team selected the policy on validation. On the holdout, Smart Tag withheld suggestions for all 20 authored ambiguous inputs. The holdout fell below the 95% accepted-accuracy target and had a 95% Wilson lower endpoint of 86.91%.

The configured release averaged **3.17 ms** with a **4.26 ms p95** across 50 sequential warm requests over loopback. Accuracy on independent real-user expenses, time saved in the form, and hosted cold-start performance remain unmeasured here. The experimental release enables editable suggestions with mandatory confirmation while the saved evaluation policy records `deployment_enabled: false`. [API benchmark](backend/artifacts/api_benchmark.json) · [Release configuration](backend/smart_tag_release.json)

## 4. Reusable AI REST API & App Integration

| Method | Route | Purpose |
| :---: | :--- | :--- |
| `GET` | `/health` | Model readiness, release stage, runtime versions, and classifier hash |
| `POST` | `/api/ai/predict` | Suggest a category, ask the user to choose, or check spending |

The prediction route returns `suggest` when the description passes the policy and `choose_category` when the model abstains. With `selected_category`, it returns `manual` and can check spending against `history_amounts` or an allowance.

The FastAPI backend also serves the benchmarking endpoints used by Insights. [API implementation](backend/main.py) · [Smart Tag contract](backend/SMART_TAG.md)

### Smart Tag flow

```mermaid
flowchart LR
    A["Tap Smart Tag"] --> B{"Exact match on device?"}
    B -->|Yes| D["Show editable suggestion"]
    B -->|No| C["FastAPI scores the description"]
    C -->|Policy passes| D
    C -->|Abstains or unavailable| E["Choose a category or keep the entry uncategorized"]
    D --> F["Confirm or correct the category"]
    E --> G["Save to SQLite"]
    F --> G
    G --> H["Use saved categories in Insights"]
```

1. **Look up known descriptions.** Flutter checks the user's most recent saved manual choice, then exact meal names, then exact common Philippine expense names. For example, `Meralco bill` maps to Utilities & Housing on-device. A local match shows its source and skips model inference.
2. **Request a model suggestion.** For other descriptions, Flutter calls `POST /api/ai/predict` with the name, amount in pesos and wallet type. The client converts stored integer centavos at the API boundary, validates the response and enforces a three-second total deadline. A failed request leaves manual entry available.
3. **Review and save.** A student can confirm the suggested category, choose another, or use **Apply & Save** to confirm and save together. A categorized entry is stored with a single prefix such as `[Food] Jollibee chickenjoy`, using the existing SQLite schema. Only successful saves with an explicit manual category update device-local preferences, which hold up to 500 descriptions.

Hosted prediction and spending checks process the request fields sent by Flutter. Transactions and category preferences are persisted on the device.

### Personal spending check

Once an expense has a confirmed or provisional category and valid amount, a separate request checks whether the amount is unusually high for that wallet and category. Flutter selects up to 1,000 positive, strictly earlier expenses and excludes the entry being edited. With at least five eligible values, the API computes `IQR = Q3 − Q1` and warns above `Q3 + 1.5 × IQR`. When IQR is zero, Keepr uses `1.5 × Q3`. Five earlier Food expenses of ₱150 produce a ₱225 fence, so a ₱900 expense triggers a warning.

Quartiles give a spending reference that is less sensitive to extremes than the mean, can be explained in pesos, and requires no labeled examples. The warning is advisory and its usefulness with real users remains unmeasured. The form waits 500 ms before requesting a check, ignores stale results and keeps Save available. An immediate save can finish before a warning arrives. The API also supports an explicit allowance. The current form supplies none. [Spending rule](backend/ai_runtime.py) · [NIST box plot fences](https://www.itl.nist.gov/div898/handbook/eda/section3/boxplot.htm)

### From categories to Insights

**Insights** on Home reads the saved category tags and aggregates the selected wallet or all wallets for **This month** or **All time**. It shows category shares beside **PSA Family Income and Expenditure Survey 2023** household shares across 138 locations and 11 income-group options. **World Bank Philippine CPI** appears with its reference year as an annual purchasing-power illustration. These figures supply household and economic context. The personal warning derives from the student's own wallet history. [Insights sheet](lib/widgets/insights_sheet.dart) · [Benchmark pipeline](backend/ds_pipeline.py) · [PSA OpenSTAT](https://openstat.psa.gov.ph/) · [World Bank CPI series](https://data.worldbank.org/indicator/FP.CPI.TOTL.ZG?locations=PH)

## 5. Project Structure

| Area | Key files |
| :--- | :--- |
| **Smart Tag form and warnings** | [Transaction form](lib/widgets/transaction_form.dart) |
| **Requests and local preferences** | [Flutter API client](lib/services/keepr_intelligence_service.dart) · [Category memory](lib/services/category_memory.dart) |
| **Inference and IQR rule** | [FastAPI service](backend/main.py) · [AI runtime](backend/ai_runtime.py) |
| **Training and evaluation** | [Training pipeline](backend/train_models.py) · [Evaluation](backend/model_evaluation.py) |
| **Model, policy, and results** | [Saved artifacts](backend/artifacts/) |

## 6. Quick Start

Use Python 3.12 and Flutter with a Dart SDK compatible with [pubspec.yaml](pubspec.yaml). Run the commands from the repository root in PowerShell.

### Run the Python backend

```powershell
py -3.12 -m venv backend/.venv
backend/.venv/Scripts/python.exe -m pip install -r backend/requirements-dev.txt
backend/.venv/Scripts/python.exe -m backend.verify_deployment
backend/.venv/Scripts/python.exe -m uvicorn backend.main:app --host 127.0.0.1 --port 8000
```

Open `http://127.0.0.1:8000/docs` for the interactive API reference.

### Run the Flutter app

Start Flutter against the local backend from an Android emulator in a second terminal.

```powershell
flutter pub get
flutter run --dart-define=KEEPR_API_URL=http://10.0.2.2:8000
```

Flutter defaults to `https://keepr-intelligence-api.onrender.com`. One `KEEPR_API_URL` serves both prediction and Insights, so use this project's unified backend for the app. The companion DS service serves the benchmarking routes. To try a local backend from a physical Android device, bind Uvicorn to a reachable LAN interface and set the same URL override to that address.

### Verify and reproduce

With the local API running, send a sample expense directly to the classifier.

```powershell
$expense = @{ name = 'Jollibee chickenjoy'; amount = 150; wallet_type = 'solo' } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri 'http://127.0.0.1:8000/api/ai/predict' -ContentType 'application/json' -Body $expense
```

The response carries an action, a category when one is available, and confirmation metadata. Try `GCash payment` to see `choose_category` instead of a suggestion.

```powershell
flutter test --concurrency=1
backend/.venv/Scripts/python.exe -m unittest backend.test_api backend.test_training backend.test_localization backend.test_evaluation backend.test_independent backend.test_ds_pipeline backend.test_ds_validation -v
```

To reproduce training and evaluation with isolated artifacts, use the following command. The standalone evaluator accepts a separate labeled input file using the [independent evaluation protocol](backend/evaluate_independent.py).

```powershell
backend/.venv/Scripts/python.exe -m backend.train_models --localize --classifier-only --output-dir backend/candidate_artifacts
```

## 7. Credits & Baseline Attribution

| Contribution | Team |
| :--- | :--- |
| **CS-414 AI extension** | Genesis Jim C. Cuasay, Keirk Xandrex M. Brual, Ken Patrick Joshua N. Gaa |
| **Original Keepr application** | Harry Canalita, Shanlee Yvonne Gupilan, John Laurence Mendoza |

### Project records

- [Backend setup and reproducibility](backend/README.md)
- [Smart Tag API and mobile integration contract](backend/SMART_TAG.md)
- [Verification history and open checks](backend/QA_REPORT.md)
- [Project documentation and submission checklist](docs/README.md)
- [Original project usage terms](docs/project/BASELINE_TERMS.md)
