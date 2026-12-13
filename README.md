# Keepr

## Current AI Final Project scope

This repository, `Xandrex17/Keepr`, contains the AI Final Project extension:
Smart Tag classification, personal spending warnings, model evaluation and the
Python API (issues #6-#10). The Flutter base originally came from CS-312.
The Data Science submission is maintained separately in
[jimcsy/Keepr-Data-Science-CS-412](https://github.com/jimcsy/Keepr-Data-Science-CS-412).
Shared DS modules remain here as runtime integration dependencies; their presence
does not merge the two course submissions or transfer authorship.

The API is hosted at https://keepr-intelligence-api.onrender.com.
The deployed API names its mode `smart_tag` and uses no Beta or Assisted
badge. It still requires confirmation and keeps confidence secondary. See
[the mobile contract](backend/SMART_TAG.md) and [current QA](backend/QA_REPORT.md).
Flutter networking, Smart Tag UI, personal spending warnings and the Insights
sheet are implemented (#11-#15). #14's Apply & Save fix and #15 pass automated
tests and an Android build; their physical-device checks are still pending.

### Flutter networking setup (#11)

`http` is installed, with the Render HTTPS URL in `lib/config/api_config.dart`.
`checkApiHealth` is a three-second readiness probe that returns false on network,
timeout or malformed-response failure. It is not called during normal startup
and does not block local expense entry. The typed client and Smart Tag button are integrated in #12/#13.

```sh
flutter pub get
flutter test
dart run tool/check_api_health.dart
flutter build apk --debug
```

The diagnostic tool allows 90 seconds for Render to wake; interactive calls keep
their three-second timeout. To use an Android emulator's local backend:

```sh
flutter run --dart-define=KEEPR_API_URL=http://10.0.2.2:8000
```

Android INTERNET permission applies to release too, while cleartext is allowed
only by debug/profile overlays. macOS has outgoing-network entitlements in both
build configurations. iOS uses its existing HTTPS defaults; Apple local HTTP is
not enabled here. Infinix X6873 runtime checks pass; Apple device execution remains unverified on this Windows workspace.

Verified: seven Flutter tests, real Dart HTTPS health request, Android debug APK,
and debug/release manifest checks. The existing HomeCard header overflow is fixed
and tested at narrow/wide widths with long wallet names and larger text.
Focused networking analysis is clean. Whole-project analysis reports Material
import deprecation infos; `flutter analyze --no-fatal-infos` passes. AGP was patched
to 9.1.1 for the current Flutter SDK; broader Gradle/Material migration is deferred.

### Typed intelligence client (#12)

`lib/services/keepr_intelligence_service.dart` exports the typed models in
`lib/models/intelligence.dart`. It reuses #11's API URL configuration.

```dart
final service = KeeprIntelligenceService();
final prediction = await service.analyzeTransaction(
  name: 'Jollibee chickenjoy',
  amountCents: 15000,
  walletType: 'solo',
);
```

All monetary inputs are centavos: optional `historyAmountCents` and
`allowanceCents` are converted to PHP alongside `amountCents`. For an existing
manual choice, supply `selectedCategory`; a contradictory response fails safely.
`PredictionAction` distinguishes suggest, chooseCategory and manual. Model scores
remain informational; suggestions must carry confirmation metadata.

`fetchLiveInsights(transactions: ..., wallets: ...)` resolves each transaction's
wallet by ID, sends its actual income/expense type and UTC timestamp, and returns
typed totals, category comparisons and CPI metadata. Empty lists use the same
POST route's dataset fallback rather than a sample-budget GET response. Missing
wallets are errors, not assumed solo wallets. No local transaction is mutated.

Requests return null on status/network/deadline/invalid-response failures. A single
three-second deadline covers headers and body, with per-request abort signals.
Clients created by the service close after the request; injected clients remain
owned by the caller. There are no automatic retries or startup requests.

All 20 Flutter tests pass (13 new client tests), focused client/model analysis is
clean, and real Render checks passed using the actual Flutter client. That live
diagnostic warms Render separately; normal prediction/insight deadlines remain
three seconds. Smart Tag and spending-warning UI are integrated and tested on Infinix. Apple device checks remain pending.

### Smart Tag and personal spending warnings (#13-#14)

Enter **Amount**, **Name**, and **Date**, then tap **Smart Tag** and confirm its category.
Alternatively use **Choose manually**. The selected category can be changed or
cleared. Saving stores one `[Category]` prefix internally; Home shows the clean
description with the category beneath Expenses. Income has no Smart Tag.

Amount entry uses literal pesos: `100` means PHP 100, `120.10` means PHP 120.10,
and `100.00` also means PHP 100. Fractional digits are optional (at most two),
editing preserves centavos, and storage/API conversion still uses integer centavos.

Once a category is confirmed, or Smart Tag shows a suggestion, and the amount is
valid, a spending check runs after 500ms without further typing. It uses at least
five strictly earlier expenses in the same wallet and category (the latest 1,000
at most), excluding the entry being edited. No allowance is assumed. A visible
suggestion is checked provisionally: the warning says it is based on the suggested
category, and the suggestion is not confirmed or remembered until you tap it or
use **Apply & Save**. Confirming the same suggestion reuses the finished check.

A one-line status shows when a check is pending, when the amount is within your
usual spending, when there is not enough history yet, and when a check did not
run. Unusual expenses show a warning in the pinned area just above Discard/Save.
Unavailable checks and pending requests never block saving, and changing inputs
clears stale results. **Known limit:** Save never waits for the network, so an
Apply & Save tapped within the 500ms pause saves before any check is sent.

The UI retains Keepr's Quicksand font, indigo/lavender palette and rounded forms.
The warning uses theme-aware colors and a text/icon cue. Earlier Infinix testing
confirmed a PHP 900 warning against five PHP 150 entries, saving with the warning,
and clearing it by editing to PHP 150; the Apply & Save shortcut fix has automated
regression tests but has not yet been rechecked on a device. Apple execution and
Render memory verification remain pending.

### Insights (#15)

On Home, the **Insights** icon in the top bar opens a sheet for the wallet selected
on Home (or All Wallets). **This month** covers the current device-local calendar
month to date; **All time** covers every entry. Future-dated entries are left out
of both. The sheet reloads when wallets, transactions or the Home selection change.

It shows money spent, income and your top category, then your share of spending
in each category beside PSA FIES 2023 household budget shares (difference in
percentage points). These are comparisons, not budget limits or warnings. Only
categories you spent on are listed, as the API returns them. With no expenses in
the period, the sheet says so and shows PSA shares only; the PSA's largest share
is never presented as your top category. Group wallets use their recorded totals.

World Bank PH CPI inflation is shown with its year and marked when it is a saved
figure. The inflation effect and real value apply that annual rate to the amount
spent as an illustration, not money lost in the period. **Compare with** offers
every location and income group from `GET /api/ds/locations`; if that list cannot
load, the national average is used and the list can be retried. If Insights cannot
load, the sheet shows **Retry**; saved transactions are unaffected.

Verification: 92 Flutter tests pass (including period/wallet scope, month and
year rollover, stale replies, fallback identity, Retry, catalog validation and
size limits, and 320px light/dark layouts at 2x text). `flutter analyze
--no-fatal-infos` reports only Material import deprecation infos, and the Android
debug APK builds. Device checks are pending.

### Personalized Smart Tag and faster entry

Smart Tag first checks your saved manual choices for the same description, then
clear meal names (Breakfast, Lunch, Dinner, Brunch, Snacks, Almusal, Tanghalian,
Hapunan and Merienda), then common Philippine expense names (for example
Meralco bill, Globe load, Beep load, Jeepney, Netflix, Biogesic, Tuition fee,
Gupit; see `CategoryMemory.commonNames`), then calls the hosted classifier for
other descriptions. Matching ignores case, extra spaces and trailing sentence
punctuation; it does not use substring rules such as treating Dinner table as
Food. Names whose category the team has not settled (water refill, pet food,
laundry, PhilHealth, SSS, Pag-IBIG, maintenance, a bare "load" or "gas") are
left to the classifier. Your latest saved manual correction overrides any
built-in suggestion. Every suggestion still
needs confirmation: tap its chip or use **Apply & Save** to confirm and save in one tap. Local matches show their source rather than model confidence.

Preferences stay on this device in SharedPreferences (up to 500 descriptions).
They are recorded only after an expense is successfully saved with an explicit
manual choice, including corrections while editing. Discarded entries, income,
failed saves and accepted automatic suggestions do not teach the memory. This
personalizes Smart Tag without retraining or changing the hosted classifier.
Built-in meal and expense names do not create fake expenses or affect spending
history.

New entries use the selected Home wallet, or the last wallet used for a successful
save when viewing All Wallets; stale preferences fall back to an available wallet.
Save and Discard stay below the scrolling fields, including with the keyboard
open. Tapping Smart Tag dismisses the keyboard. Existing wallets/transactions are
preserved when installing an update.

Keepr is a Flutter personal and group expense-tracking app. Organize your
money into wallets, record income and expenses, and keep an at-a-glance view
of each wallet's balance.

> **Course-project build:** This repository contains the course version of
> Keepr, developed for the Mobile Computing (CS-312) final project. It is a
> root/beta version for the app's core functionality, not necessarily the
> future release. A future version may be developed separately in another
> repository, by a different contributor group or an individual team member.
> Its code layout may change while retaining Keepr's core functionality.

## AI algorithms

Keepr uses two algorithms. Both run in the Python API (`backend/`); the
Flutter app calls them over HTTP and never blocks saving when the API is
unavailable.

### 1. Smart Tag: TF-IDF features + Logistic Regression

**Problem.** Keepr entries are free-text names such as `Jollibee lunch` or
`Meralco bill`, with no category. Benchmarks and spending checks need one of
ten categories (Food, Utilities & Housing, Transport, Communication, Health,
Education, Shopping & Clothing, Entertainment, Personal Care, Others).

**Algorithm.** Supervised multi-class text classification
([`backend/train_models.py`](backend/train_models.py)):

1. `normalize_description` lowercases and cleans the name
   ([`backend/ai_runtime.py`](backend/ai_runtime.py)).
2. Two TF-IDF vectorizers are combined with `FeatureUnion`: word unigrams and
   bigrams (`analyzer="word", ngram_range=(1, 2)`) and character 2-4 grams
   inside word boundaries (`analyzer="char_wb", ngram_range=(2, 4)`). Character
   n-grams help with typos, Taglish and merchant spellings.
3. `LogisticRegression(class_weight="balanced", max_iter=1000)` predicts the
   category and a probability-like score.
4. A confidence policy decides what the app shows: suggest only when the score
   is at least **0.5263** and the name carries category evidence; otherwise the
   app asks the user to choose. The threshold was chosen on the PH validation
   set as the maximum coverage whose 95% Wilson lower bound on accepted
   accuracy stays at or above 95% ([`backend/artifacts/classification_policy.json`](backend/artifacts/classification_policy.json)).

**Why this algorithm.** It trains in seconds, runs in about 3 ms per request,
is small enough for a free hosted API, and its word and character features are
easy to explain. A suggestion always needs the user's confirmation.

**Data.** A public synthetic bank-transaction dataset from Hugging Face
(`DoDataThings/us-bank-transaction-categories-v2`), split 80/20 into a pool
and a test set, with the pool split 80/20 into fit and validation (22,106 /
5,527 / 6,909 rows). Its labels are mapped to Keepr's ten categories. 480
hand-written Philippine English/Taglish examples (weight 30) are added to the
fitting data only; separate PH validation (120) and holdout (100) sets are
never used for fitting.

**Results** ([`backend/artifacts/metrics.json`](backend/artifacts/metrics.json)):

| Evaluation | Result |
|---|---|
| Bank-data test set (6,909 rows) | accuracy 99.2%, macro F1 0.993 |
| Word-only features vs word + character | macro F1 0.985 vs 0.993 |
| 30 PH merchant names, before vs after PH examples | accuracy 33.3% vs 93.3% (+60 points) |
| PH validation (120), at the threshold | 78% suggested, 100% of those correct; 20/20 ambiguous names left to the user |
| PH fresh holdout (100), at the threshold | 74% suggested, 94.6% of those correct; 20/20 ambiguous names left to the user |
| API latency (50 warm requests) | mean 2.8 ms, p95 3.9 ms |

**Limits.** The PH examples were written by the team, not collected from real
users, so real-world accuracy is not yet established. The score is not a
calibrated probability. Before calling the model, the app also checks the
user's saved choices and exact meal and common PH expense names on the device;
those lookups are rules, not part of the model.

### 2. Spending check: IQR outlier rule (Tukey's fence)

**Problem.** Flag an expense that is unusually high for this user, before
saving, without a population model.

**Algorithm** (`check_personal_anomaly` in
[`backend/ai_runtime.py`](backend/ai_runtime.py)):

1. Take the user's earlier expenses in the same wallet and category (the app
   sends up to the latest 1,000).
2. Run only with at least 5 of them.
3. Compute Q1 and Q3 (25th and 75th percentiles) and IQR = Q3 - Q1.
4. Flag the expense if it is above the upper fence **Q3 + 1.5 x IQR** (when
   IQR is 0, the fence is 1.5 x Q3).
5. If the request includes an allowance and the amount exceeds it, flag it too.

Example: earlier Food expenses of PHP 120-180 give Q1 = 132.50 and
Q3 = 157.50, so the fence is PHP 195.00 and a PHP 900 dinner is flagged. The
app shows the warning with a chart of recent amounts, the typical range and
the multiple of the median, and the user can still save.

**Why this algorithm.** It is robust to a few past outliers, needs no training
data, works per user from a handful of entries, and its reason can be shown in
pesos.

**Limits.** It is a rule, not a trained model, and its usefulness has not been
measured with real users (`anomaly_evaluation.status` in `metrics.json`). With
fewer than 5 earlier expenses it does not run.

### Integration with the app

- `POST /api/ai/predict` (FastAPI, [`backend/main.py`](backend/main.py))
  receives the name, amount in pesos, wallet type, and optionally a selected
  category and history amounts, and returns the action, category, score and
  any anomaly alert.
- The Flutter client ([`lib/services/keepr_intelligence_service.dart`](lib/services/keepr_intelligence_service.dart))
  converts centavos to pesos, validates every response and returns nothing on
  timeouts or errors, so local saving always works.
- The entry form ([`lib/widgets/transaction_form.dart`](lib/widgets/transaction_form.dart))
  calls Smart Tag only on an explicit tap and runs the spending check when a
  category is chosen or suggested.
- Hosted at https://keepr-intelligence-api.onrender.com. Retrain with
  `python -m backend.train_models --localize --classifier-only` and run the
  backend tests with the `python -m unittest ...` command in
  [`backend/README.md`](backend/README.md).

## Features

- Create and manage multiple wallets, each with a customizable name, icon,
  and color.
- Choose between solo wallets and group wallets. Group wallets show the
  balance per member.
- Record income and expenses in Philippine pesos (₱), with a name and
  optional date and time.
- Review transactions newest first, filter the home view by wallet, and see
  income, expenses, and balance totals.
- Edit or delete transactions. A deleted transaction can be restored using
  the Undo action immediately after deletion.
- Reset a wallet's transactions while keeping the wallet, or delete the
  wallet and its transactions.
- Hide or show the balance on the home card.
- Use light or dark appearance based on the device's system theme.
- Keep wallets and transactions in a local SQLite database. The selected
  wallet and balance-visibility preference are also saved on the device.

## Getting started

### Requirements

- Flutter SDK and Dart SDK versions compatible with the constraints in
  [`pubspec.yaml`](./pubspec.yaml).
- A configured Flutter target device or emulator. For Android, install and
  configure the Android SDK; for iOS, use macOS with Xcode.

### Run the app

From the repository root, install dependencies and launch Keepr on a connected
device or emulator:

```shell
flutter pub get
flutter run
```

To run the automated tests:

```shell
flutter test
```

## How to use Keepr

1. Open **Wallets** in the bottom navigation and tap **+** to create a wallet.
   Give it a name, choose an icon and color, and select **Solo** or **Group**.
   Group wallets require at least two members.
2. Go to **Home** and tap **+** to add a transaction. Choose a wallet, select
   **Expenses** or **Income**, enter a name and an amount above zero, and
   optionally set the date and time. Tap **Save**.
3. Use the wallet selector on the home balance card to show totals and history
   for one wallet, or choose **All Wallets** to see everything.
4. Tap a transaction in **Expense History** to edit or delete it. Use the
   **Undo** action in the confirmation message to restore a deleted
   transaction.
5. In **Wallets**, tap a wallet to edit its details. From its edit form, you
   can reset its transactions or delete the wallet. These actions require
   confirmation; deleting a wallet also deletes all of its transactions and
   cannot be undone.
6. Tap the eye icon on the home balance card to hide or show the balance.

## Built with

- [Flutter](https://flutter.dev/) and Dart
- [Provider](https://pub.dev/packages/provider) for app state
- [sqflite](https://pub.dev/packages/sqflite) for local wallet and transaction
  storage
- [shared_preferences](https://pub.dev/packages/shared_preferences) for
  lightweight saved preferences

## Project structure

```text
lib/
  data/       Local database access
  models/     Wallet and transaction models
  screens/    Home and wallets screens
  state/      App state and business operations
  theme/      Light and dark themes
  utils/      Formatting, totals, and wallet helpers
  widgets/    Reusable cards, forms, history and Insights components
  services/   Keepr API client and on-device category memory
```

## References

- Cox, D. R. (1958). The regression analysis of binary sequences. *Journal of
  the Royal Statistical Society: Series B, 20*(2), 215-242.
- DoDataThings. (n.d.). *us-bank-transaction-categories-v2* [Data set].
  Hugging Face. https://huggingface.co/datasets/DoDataThings/us-bank-transaction-categories-v2
- Engel, E. (1857). Die Productions- und Consumtionsverhältnisse des
  Königreichs Sachsen. *Zeitschrift des Statistischen Bureaus des Königlich
  Sächsischen Ministeriums des Innern, 8-9*, 1-54.
- Manning, C. D., Raghavan, P., & Schütze, H. (2008). *Introduction to
  information retrieval*. Cambridge University Press.
- Pedregosa, F., Varoquaux, G., Gramfort, A., Michel, V., Thirion, B., Grisel,
  O., Blondel, M., Prettenhofer, P., Weiss, R., Dubourg, V., Vanderplas, J.,
  Passos, A., Cournapeau, D., Brucher, M., Perrot, M., & Duchesnay, É. (2011).
  Scikit-learn: Machine learning in Python. *Journal of Machine Learning
  Research, 12*, 2825-2830.
- Philippine Statistics Authority. (2024). *2023 Family Income and Expenditure
  Survey* [Data set, Table 7]. PSA OpenSTAT. https://openstat.psa.gov.ph/
- Salton, G., & Buckley, C. (1988). Term-weighting approaches in automatic
  text retrieval. *Information Processing & Management, 24*(5), 513-523.
- Tukey, J. W. (1977). *Exploratory data analysis*. Addison-Wesley.
- Wilson, E. B. (1927). Probable inference, the law of succession, and
  statistical inference. *Journal of the American Statistical Association,
  22*(158), 209-212.
- World Bank. (n.d.). *Inflation, consumer prices (annual %) - Philippines*
  (FP.CPI.TOTL.ZG) [Data set]. World Development Indicators.
  https://data.worldbank.org/indicator/FP.CPI.TOTL.ZG?locations=PH
- Tools: Flutter (https://flutter.dev), FastAPI
  (https://fastapi.tiangolo.com), pandas (https://pandas.pydata.org).

## Contributors
[](https://github.com/ry6969/SwiftConnect#contributors)

Contributor Name | Role / GitHub
--- | ---
**[Canalita, Harry D.]** | *[Lead Developer / ry6969]*
**[Gupilan, Shanlee Yvonne T.]** | *[UI Design, Documentation, Experience Testing / Shanleegupilan8]*
**[Mendoza, Laurence ]** | *[UI Asset Design, Documentation, Presentation / laur0819codes]*

---

## License
[](https://github.com/ry6969/SwiftConnect#license)

This application is created solely for the purpose of the **Final Project in
Mobile Computing (CS-312)**.

- **Project Scope**: The contributions of all project members and contributors
  conclude with the submission and evaluation of this course project.
- **Independent Continuation**: If any team member or contributor chooses to
  continue developing this project beyond CS-312, they must do so in a separate
  repository. They reserve the right to own and maintain their separate
  repository independently, which shall operate as a distinct project separate
  from this original base project repository.

Additionally, this version of Keepr exists only to fulfill the course
requirement. This repository is a root/beta version of Keepr; a future release
will be developed separately and may have a different contributor group or be
continued by one developer from this team. The code layout may also change in
that future repository while retaining Keepr's core functionality.
