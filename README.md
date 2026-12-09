# Pebble for iOS

A personal spending-awareness iOS app built natively with **SwiftUI** and **SwiftData**, converted from the [Pebble PWA](https://github.com/snck/pebble).

Notice where your money goes, **without the anxiety of watching a total climb**.

## Design principles

1. **No sums on the main screen.** No daily, weekly, or running totals.
2. **No grand total anywhere in the app.** Reports show category shares (percentages) only.
3. **The calendar shows habit, not money.** Day states reflect whether a day was logged, never how much was spent.
4. **No guilt mechanics.** Calm neutral palette, no streaks, no red warning markers.
5. **Logging under 5 seconds.** Instant numeric keypad on Add, one-tap category chips, single-tap Save, undo toast on delete.

## Requirements

- macOS with Xcode 16+ (iOS 17.0+ deployment target)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

## Build & test

```sh
xcodegen generate
xcodebuild test \
  -project Pebble.xcodeproj \
  -scheme Pebble \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

Open `Pebble.xcodeproj` in Xcode to run on a simulator or physical iPhone.

## Backup compatibility

Backups use Pebble's v1 JSON format (`pebble-backup-YYYY-MM-DD.json`) and are 100% interoperable with the Pebble web PWA.
