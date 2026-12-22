# Tally

A private spending assistant for iPhone. Photograph a receipt, and Tally reads it **on the device**, files it, and lets you ask questions about your spending in plain English, by typing or by voice.

No account, no server, no API key. Your receipts never leave the phone.

<p>
  <img src="Docs/screenshots/receipts.png" width="240" alt="Receipts list">
  <img src="Docs/screenshots/insights.png" width="240" alt="Spending insights with charts">
  <img src="Docs/screenshots/ask-answer.png" width="240" alt="Asking how much was spent on coffee last month">
</p>

*Screenshots use made-up sample data.*

## What it does

- **Reads receipts.** Vision text recognition turns a photo into text. A rule-based parser extracts merchant, date, line items, tax, total and category.
- **Checks its own work.** Every extraction gets a confidence score: items plus tax must add up to the total. You always review and can edit before saving.
- **On-device AI when it helps.** If the totals don't reconcile and Apple Intelligence is available, Tally asks Apple's on-device language model (Foundation Models) for a second opinion and keeps whichever result reconciles better. If AI isn't available, the rule-based path still works.
- **Answers questions.** "How much did I spend on coffee last month?" becomes a structured query and is answered from your data. Works by typing, by voice (on-device speech recognition), or through Siri and Shortcuts.
- **Insights.** Monthly comparison, category breakdown and monthly totals with Swift Charts.
- **Home-screen widget.** This month's total, change versus last month, and your top category.

## How it's built

```
Tally/
├── Packages/TallyCore/   Pure Swift: models, extraction, query parsing, analytics. No UI.
│   ├── Sources/TallyCore
│   └── Tests/TallyCoreTests   13 tests (Swift Testing)
├── App/                  SwiftUI app: screens, SwiftData, Vision, Speech, App Intents
├── Widget/               WidgetKit extension
├── Config/               Entitlements and extension Info.plist
└── Tally.xcodeproj
```

Decisions worth knowing about:

- **Domain logic is a separate package.** `TallyCore` has no UI or persistence dependencies, so it builds and tests in a fraction of a second and could be reused in another target.
- **AI sits behind a protocol.** `ReceiptExtracting` has a rule-based implementation and an on-device-model implementation. The app picks between them by measuring which result reconciles, not by trusting the model.
- **The widget reads a small snapshot, not the database.** The app writes a `SpendingSnapshot` to a shared App Group and asks WidgetKit to reload.
- **Money is `Decimal`**, never `Double`.
- **Privacy by construction.** Text recognition, language model and speech recognition (where the language supports it) all run on the device.

## Requirements

- Xcode 26 or later, iOS 17 or later.
- On-device AI needs a device with Apple Intelligence (iOS 26+). Without it, Tally uses the rule-based parser.

## Run it

```
open Tally.xcodeproj
```

Choose an iPhone simulator and press Run. In the app, open the **⋯** menu and choose **Load sample data**, or **Paste receipt text** to try the extractor.

Run the engine tests:

```
cd Packages/TallyCore
swift test
```

Screenshot launch options (used for the images above): `-seedSamples`, `-tab 0|1|2`, `-ask "question"`.

To run on a physical device with a free Apple ID, set your own Team under Signing for both the app and widget targets. Free accounts don't support App Groups, so device builds ship without the group: the app, scanning, voice and Siri all work, but the widget has no shared data and shows its empty state (the widget gallery preview still works). The widget gets live data in the Simulator, and on a device with a paid Apple Developer account once you point `CODE_SIGN_ENTITLEMENTS` at `Config/*.entitlements` for device builds.

## Status and limits

Built and tested in the iPhone Simulator.

- **Tested:** engine unit tests; the app builds with the widget embedded; Receipts, Insights and Ask screens run with sample data.
- **Not yet tested on a real device:** voice input, Siri shortcut, widget on the home screen, camera and photo scanning with real receipts, and the on-device language model path.
- Extraction rules are tuned for common receipt layouts with amounts at the end of each line. Unusual layouts will score lower and need a manual fix at review.
- Questions are understood by a rule-based parser (months, "last month", categories, merchants, counts and averages). Using the on-device model for harder phrasing is planned.

## Roadmap

- On-device model for open-ended questions, with tool calling into the analytics layer
- A labelled sample-receipt set with an accuracy score checked in CI
- Export to CSV
- Multi-currency receipts

## Privacy

Tally has no network code. Receipts, photos and questions stay on your device.
