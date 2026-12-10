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
The current local update names its mode `smart_tag` and uses no Beta or Assisted
badge. It still requires confirmation and keeps confidence secondary. See
[the mobile contract](backend/SMART_TAG.md) and [current QA](backend/QA_REPORT.md).
Mobile HTTP integration and its UI checks remain separate follow-up work.

### Flutter networking setup (#11)

`http` is installed, with the Render HTTPS URL in `lib/config/api_config.dart`.
`checkApiHealth` is a three-second readiness probe that returns false on network,
timeout or malformed-response failure. It is not called during normal startup
and does not block local expense entry. The full intelligence client/button remain
issues #12/#13.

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
not enabled here. Neither Apple target nor a physical phone was available for
runtime verification on this Windows workspace.

Verified: seven Flutter tests, real Dart HTTPS health request, Android debug APK,
and debug/release manifest checks. The existing HomeCard header overflow is fixed
and tested at narrow/wide widths with long wallet names and larger text.
Focused networking analysis is clean. Whole-project analysis reports 20 Material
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
three seconds. Physical-device/Apple checks and UI wiring remain pending. Next
is #13: tap-only Smart Tag, manual confirmation, prefix handling and offline UI.

Keepr is a Flutter personal and group expense-tracking app. Organize your
money into wallets, record income and expenses, and keep an at-a-glance view
of each wallet's balance.

> **Course-project build:** This repository contains the course version of
> Keepr, developed for the Mobile Computing (CS-312) final project. It is a
> root/beta version for the app's core functionality, not necessarily the
> future release. A future version may be developed separately in another
> repository, by a different contributor group or an individual team member.
> Its code layout may change while retaining Keepr's core functionality.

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
  widgets/    Reusable cards, forms, and history components
```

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


Issue #13 local verification
- Expense form now provides the shared ten category buttons and explicit-tap Smart Tag. Suggestions require confirmation; confidence is secondary information. Manual choices win, stale responses are discarded, and unavailable API does not block saving.
- Category helpers keep one prefix when saving/editing; names allow 60 characters; long expense rows use ellipsis. SQLite schema unchanged.
- All 28 Flutter tests pass. Android debug APK builds; focused analysis has only material import deprecation infos.
- Physical Infinix X6873 (Android 16): installed without clearing data; created isolated QA_SmartTagi wallet; live Render suggestion for Jollibee lunch / PHP 150 returned Food, confidence 97%; confirmed and saved as [Food] Jollibee lunch. Screenshot inspected with no category layout overflow. QA wallet and one test expense remain on the device.
- Offline/stale-response/manual/edit cases were automated widget tests, not physical offline tests. Apple device and Render memory dashboard checks remain pending. Issue #14 warning UI has not been implemented. Issues #11?#13 are included in this change.
