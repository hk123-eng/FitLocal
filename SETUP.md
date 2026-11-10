# FitLocal

A local-only SwiftUI fitness app for iOS 17+. It has no backend, no network calls, no accounts, no analytics and no third-party packages.

Code: https://github.com/hk123-eng/FitLocal (private)

## Build status

- **Built with real Xcode** on GitHub Actions (macOS 15). The project is generated from `project.yml` by XcodeGen, so nobody hand-edits `project.pbxproj`.
- **All 38 unit tests pass in the iOS Simulator.** The suites are CalorieTests (11), StrengthTests (16) and TimerTests (11).
- **No compiler errors or warnings** in any FitLocal source file.
- Every push builds an **unsigned `FitLocal.ipa`**, which you sign and install from Windows with Sideloadly.

## Install on your iPhone from Windows (no Mac needed)

### One-time setup

1. Install **iTunes** and **iCloud** for Windows, both downloaded from apple.com. The Microsoft Store versions don't work with Sideloadly.
2. Install **Sideloadly** from https://sideloadly.io.
3. Connect the iPhone by USB cable, unlock it and tap **Trust This Computer**.

### Install the app

1. Get `FitLocal.ipa`. Either:
   - use the copy in this folder, or
   - download a fresh one from GitHub: open the repo › **Actions** › the latest green run › **Artifacts › FitLocal-ipa**, then unzip it.
2. Open Sideloadly and drag `FitLocal.ipa` into it.
3. Check that your iPhone is selected, type your Apple ID and click **Start**. Sign in with your password and two-factor code when Sideloadly asks. You do this yourself; the password goes only to Apple.
4. On the iPhone, trust your certificate: **Settings › General › VPN & Device Management ›** your Apple ID **› Trust**.
5. Turn on Developer Mode: **Settings › Privacy & Security › Developer Mode › On**, then restart and confirm. iOS 16 and later require this for sideloaded apps; the option appears after the first install.
6. Open **FitLocal**.

### Every 7 days

A free Apple ID signs apps for 7 days only. After that the app won't open. To renew it, connect the phone and run Sideloadly again with the same `.ipa`. Your workouts and settings are kept. A free Apple ID can have at most 3 sideloaded apps installed at once.

### After code changes

Push to `main` on GitHub. About 4 minutes later a new IPA is under **Actions**. Install it with Sideloadly as above; it replaces the old app and keeps your data.

## Files

```
project.yml                XcodeGen spec (targets, iOS 17.0, Info.plist keys)
.github/workflows/ios.yml  CI: generate project → build + test in Simulator → unsigned IPA
FitLocal/
  FitLocalApp.swift        app entry, RootView, tabs
  Core/                    pure logic (Foundation only): calories, strength math, interval timer, exercise library, profile types
  Data/                    SwiftData models; settings store (UserDefaults)
  Services/                audio/haptic cues, local notifications, optional HealthKit
  Features/                SwiftUI screens (Train, Interval, Strength, Library, History, Progress, Profile)
FitLocalTests/             XCTest unit tests
```

## What is implemented

| Feature | Status |
|---|---|
| First-launch health disclaimer (HIIT cautions: uncontrolled blood pressure, pregnancy, heart conditions; consult a clinician) | Implemented |
| Profile: weight, age, sex, kg/lb units, stored in UserDefaults | Implemented |
| Home/Gym mode switch, plus a "I have dumbbells" toggle for Home | Implemented |
| Exercise library: 15 home + 15 gym exercises, each with equipment, muscle group, type, MET value and original text instructions, shown with SF Symbols | Implemented |
| Interval presets defined as data: Tabata, Norwegian 4×4 (with 90–95% max-HR target in bpm), 30/30, 40/20, Beginner (10/20), Home circuit (40/20) | Implemented |
| Warm-up and cool-down phases; pause, resume and skip | Implemented |
| Timer runs from absolute timestamps, so the phase is correct after the screen locks | Implemented, unit-tested |
| Screen kept awake during a session; local notifications at each phase boundary while locked | Implemented |
| Spoken cues (on-device AVSpeechSynthesizer), 3-2-1 countdown beeps, haptics | Implemented |
| Strength logger: sets, reps, weight, RPE; estimated 1RM (Epley with RPE-adjusted reps) | Implemented, unit-tested |
| Double-progression suggestion, deload suggestion every 4th training week (`DeloadPolicy.everyNthWeek`) | Implemented (suggestions only), unit-tested |
| Rule-based session generator: filters by mode and equipment, skips muscles trained in the last 48 h | Implemented, unit-tested |
| MET calories (separate work/rest METs for HIIT; rest MET editable) | Implemented, unit-tested |
| Keytel 2005 heart-rate calories, with fallback to MET below 57% of max HR; never used for strength | Formula implemented and unit-tested; in practice inactive in this build (see HealthKit below) |
| Every calorie number labelled "estimate" | Implemented |
| Session summary, history (swipe to delete), progress view (weekly estimated kcal chart, estimated-1RM trend) | Implemented (SwiftData + Swift Charts) |
| HealthKit: save the workout and associate an active-energy sample with it; denied permission handled | Code implemented; **not usable in the sideloaded build** (see below) |

## HealthKit in this build

The CI build has **no HealthKit entitlement**. If you turn on Apple Health in Profile, the app shows HealthKit's error message instead of crashing. Everything else works without it. As a result, the heart-rate calorie method never activates in this build, and every calorie estimate uses the MET method.

Enabling it would mean adding an entitlements file with `com.apple.developer.healthkit` and hoping Sideloadly's free-account signing carries it across. That is untested, so it is left out.

## Limitations and simplifications

- **Live heart rate is not implemented.** An iPhone alone can't measure heart rate, and the app has no Bluetooth heart-rate-strap code. With HealthKit enabled, the app reads only the *average* heart rate Apple Health already has for the session, which needs something like an Apple Watch.
- The Keytel equation is applied to the session's average heart rate, not minute by minute.
- Strength calories use one MET value (3.5) for the whole session time, rest included.
- The default HIIT rest MET (2.5) is an app choice, not a published value for "rest". You can change it in Profile.
- The deload week is counted in calendar weeks from your first logged strength session. It is a text suggestion; weights are not changed automatically.
- Interval sessions don't count toward the generator's 48-hour muscle rule. Only logged strength sets do.
- Countdown beeps use a system sound, so the ring/silent switch mutes them. Spoken cues still play with the switch on silent.
- There is no app icon yet; iOS shows a blank default icon.

## Not tested

- Anything on a real iPhone: the screens and navigation, audio, haptics, notifications while locked, keeping the screen awake, SwiftData persistence across launches, and chart rendering. These compile, but only the unit-tested logic has actually been run.
- Sideloadly signing and installing on your phone.
- HealthKit, and heart rate (which also needs an Apple Watch).
