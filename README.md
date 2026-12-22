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

- **Reads receipts and order screenshots.** Vision text recognition turns a photo into text. A rule-based parser extracts merchant, date, line items, fees, discounts, total and category. It knows common Indian brands (Swiggy, Zomato, Blinkit, Zepto, Uber and others) and bill layouts with fees, GST, coupons and no decimals.
- **Detects the category itself.** A known brand decides the category directly. Otherwise the items and phrases like "delivery partner fee" decide it. The review screen shows what was detected.
- **Checks its own work.** Every extraction gets a confidence score: items plus fees must add up to the total. When they don't, the review screen says by how much. It also copes with OCR reading the ₹ sign as a digit, by trying the alternatives and keeping the one that reconciles. You always review and can edit before saving.
- **On-device AI when it helps.** If the result is unsure or the category is unknown and Apple Intelligence is available, Tally asks Apple's on-device language model (Foundation Models) and keeps whichever result reconciles better. Without it, the rule-based path still works.
- **Answers questions.** "How much did I spend on Swiggy last month?" becomes a structured query, is shown back to you as "Understood as…", and is answered from your data. Works by typing, by voice (on-device speech recognition), or through Siri and Shortcuts.
- **Insights.** Monthly comparison, category breakdown and monthly totals with Swift Charts.
- **Home-screen widget.** This month's total, change versus last month, and your top category.

## How it's built

```
Tally/
├── Packages/TallyCore/        Domain and use cases. Pure Swift, no UI, no frameworks.
│   ├── Models, Scoring, KnownMerchants
│   ├── RuleBasedExtractor, RuleBasedQueryParser, SpendingAnalytics
│   ├── Protocols               ReceiptRepository, TextRecognizing, SnapshotPublishing
│   ├── UseCases                ScanReceipt, AskSpending, SpendingInsights
│   ├── ReceiptLibrary          Observable single source of truth
│   └── Tests/TallyCoreTests    42 tests (Swift Testing)
├── App/
│   ├── TallyApp.swift          Composition root: the one place that picks concrete types
│   ├── Features/               Receipts, Insights, Ask: a View plus a ViewModel each
│   ├── Infrastructure/         SwiftData, Vision, Foundation Models, WidgetKit adapters
│   └── Support/                Formatting, answer text, sample data, launch options
├── Widget/                     WidgetKit extension
├── Config/                     Entitlements and extension Info.plist
└── Tally.xcodeproj
```

The architecture is a small clean-architecture split with MVVM in the UI:

- **Dependencies point inward.** `TallyCore` knows nothing about SwiftUI, SwiftData, Vision or WidgetKit. It defines protocols (`ReceiptRepository`, `TextRecognizing`, `ReceiptExtracting`, `SnapshotPublishing`) and the app supplies the implementations. That is why the whole engine, including `ReceiptLibrary`, is tested with in-memory fakes in about half a second.
- **Use cases, not logic in views.** `ScanReceipt`, `AskSpending` and `SpendingInsights` hold the behaviour. View models only translate between them and the screen; views only draw.
- **One source of truth.** `ReceiptLibrary` owns the receipt list. Every change goes through it, which also refreshes the widget snapshot, so the screens, Siri and the widget cannot drift apart.
- **Composition root.** `TallyApp` is the only place that creates the SwiftData repository and the widget publisher.
- **AI sits behind a protocol.** `HybridExtractor` runs the rules first, asks the on-device model only when needed, and picks by measured reconciliation, not by trusting the model.
- **Money is `Decimal`**, never `Double`.
- **Privacy by construction.** Text recognition, the language model and speech recognition (where the language supports it) all run on the device. There is no network code.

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

Launch options used for screenshots and checks: `-seedSamples`, `-tab 0|1|2`, `-ask "question"`, `-scanFile /path/to/image.png`.

To run on a physical device with a free Apple ID, set your own Team under Signing for both the app and widget targets. Free accounts don't support App Groups, so device builds ship without the group: the app, scanning, voice and Siri all work, but the widget has no shared data and shows its empty state (the widget gallery preview still works). The widget gets live data in the Simulator, and on a device with a paid Apple Developer account once you point `CODE_SIGN_ENTITLEMENTS` at `Config/*.entitlements` for device builds.

## Status and limits

Built and tested in the iPhone Simulator.

- **Tested:** 42 engine unit tests, including one built from real Vision output for an order screenshot; the app builds with the widget embedded; Receipts, Insights, Ask and the scan review run in the Simulator.
- **Not yet tested on a real device:** voice input, Siri shortcut, widget on the home screen, camera scanning of paper receipts, and the on-device language model path. Real-world scan accuracy has been checked on one synthetic order image so far; a labelled sample set is on the roadmap.
- Extraction rules are tuned for common receipt layouts with amounts at the end of each line. Unusual layouts will score lower and need a manual fix at review.
- Questions are understood by a rule-based parser (months, "last month", categories, merchants, counts and averages). Using the on-device model for harder phrasing is planned.

## Roadmap

- On-device model for open-ended questions, with tool calling into the analytics layer
- A labelled sample-receipt set with an accuracy score checked in CI
- Export to CSV
- Multi-currency receipts

## Privacy

Tally has no network code. Receipts, photos and questions stay on your device.
