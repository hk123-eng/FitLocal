# FitLocal

A privacy-first fitness app for iOS 17+, written in SwiftUI. Everything stays on the phone: no backend, no network calls, no accounts, no analytics, no third-party packages.

## Features

- **Interval training:** presets defined as data (warm-up, work, rest, cool-down), with spoken cues and phase notifications.
- **Strength sessions:** generated workouts from a built-in exercise library, with set and rep tracking.
- **Calorie estimates:** MET-based by default, switching to the Keytel heart-rate formula when valid heart-rate data is available.
- **HealthKit:** saves workouts to Apple Health.
- **History and progress:** session summaries and progress over time.

## Engineering

- **38 unit tests:** CalorieTests (11), StrengthTests (16) and TimerTests (11), plus UI screenshot tests.
- **CI on GitHub Actions** (macOS 15): every push builds with real Xcode, runs the tests and produces an unsigned `.ipa`.
- **XcodeGen:** the Xcode project is generated from `project.yml`, so nobody hand-edits `project.pbxproj`.

## Project layout

```
FitLocal/Core       timer engine, calorie and strength logic, exercise library
FitLocal/Data       local records and settings
FitLocal/Features   SwiftUI screens: Train, Interval, Strength, Library, History, Profile
FitLocal/Services   HealthKit, spoken cues, notifications
FitLocalTests       unit tests
```

## Running it

See [SETUP.md](SETUP.md) for building and installing on an iPhone, including from Windows without a Mac.
