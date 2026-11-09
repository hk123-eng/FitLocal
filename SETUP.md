# FitLocal: setup on your Mac and iPhone

A local-only SwiftUI fitness app for iOS 17+. It has no backend, no network calls, no accounts, no analytics and no third-party packages.

> **Status: core logic verified, app screens not yet compiled.** This code was written on a Windows PC.
> - **Verified:** the Foundation-only files in `FitLocal/Core` (calories, strength math, timer, exercise library, profile types, formatting) and all 38 unit tests were compiled with Swift 6.1.2 on Linux (WSL Ubuntu 22.04). The tests pass in both Swift 5 and Swift 6 language modes.
> - **Not verified:** the SwiftUI, SwiftData, HealthKit, AVFoundation and UserNotifications code can only be compiled with Xcode on a Mac. Expect a few compile errors there on the first build. Paste them back to Claude and they can be fixed quickly.
> - On Linux the `@MainActor` line was removed from the test classes, because Linux XCTest can't run them. Apple's XCTest supports them, so the files here keep it.

## Files

```
FitLocal/                  → app target "FitLocal"
  FitLocalApp.swift        app entry, RootView, tabs
  Core/                    pure logic (Foundation only): calories, strength math, interval timer, exercise library, profile types
  Data/Records.swift       SwiftData models (WorkoutRecord, SetRecord)
  Data/SettingsStore.swift profile/preferences store (UserDefaults)
  Services/                audio/haptic cues, local notifications, optional HealthKit
  Features/                SwiftUI screens (Train, Interval, Strength, Library, History, Progress, Profile)
FitLocalTests/             → unit-test target "FitLocalTests" (XCTest)
  CalorieTests.swift  StrengthTests.swift  TimerTests.swift
```

## 1. Create the Xcode project (one time)

You need a Mac with Xcode 15 or later.

1. Copy the `FitLocal` and `FitLocalTests` folders to your Mac, for example through OneDrive, AirDrop or a zip file.
2. In Xcode choose **File › New › Project › iOS › App**, then set:
   - Product Name: **FitLocal**. Use exactly this name: the tests use `@testable import FitLocal`.
   - Team: your **Personal Team** (your free Apple ID)
   - Interface: **SwiftUI**, Language: **Swift**, Storage: **None**
   - Tick **Include Tests**. If Xcode asks for a testing system, choose **XCTest**.
3. In the Project navigator, delete the template's `FitLocalApp.swift` and `ContentView.swift` (choose Move to Trash). Keep `Assets.xcassets`.
4. Drag `FitLocalApp.swift` and the `Core`, `Data`, `Services` and `Features` folders from your copied `FitLocal` folder onto the **FitLocal** group. In the dialog:
   - tick **Copy items if needed**
   - choose **Create groups** (or "Create folders" in Xcode 16+)
   - set target membership to **FitLocal** only
5. Delete the template test file in the **FitLocalTests** group. Then drag in the three test files with target membership set to **FitLocalTests** only.
6. Select the project, then the **FitLocal** target, then **General › Minimum Deployments**, and set it to **iOS 17.0**. Do the same for the FitLocalTests target.
   - The app needs iOS 17 for SwiftData. Your iPhone must run iOS 17 or later; check under Settings › General › About.

You don't need to edit `project.pbxproj` by hand. Xcode adds the files when you drag them in.

## 2. Build and run the tests (Simulator)

In Xcode: **Product › Build** (⌘B), then **Product › Test** (⌘U) with any iPhone simulator selected.

From Terminal, in the folder that contains `FitLocal.xcodeproj` (replace the simulator name with one from `xcrun simctl list devices`):

```bash
xcodebuild test -project FitLocal.xcodeproj -scheme FitLocal -destination 'platform=iOS Simulator,name=iPhone 15'
```

## 3. Install on your iPhone (free Apple ID)

1. Connect the iPhone by cable and tap **Trust** on the phone.
2. On the iPhone, turn on **Settings › Privacy & Security › Developer Mode** and restart when asked.
3. In Xcode, choose your iPhone as the run destination and press **Run** (⌘R).
4. The first launch is blocked until you trust the certificate: **Settings › General › VPN & Device Management ›** your Apple ID **› Trust**. Then open the app.
5. Limits of a free account: the app stops opening after **7 days**. Run it from Xcode again to re-sign it; your data is kept. A free team can have at most 3 sideloaded apps installed at once.

## 4. Optional: Apple Health

The app works fully without this. To turn it on:

1. Select the FitLocal target, open **Signing & Capabilities › + Capability › HealthKit**. If signing with your Personal Team fails after this, remove the capability.
2. In the **Info** tab, add two keys with a short description each:
   - `Privacy - Health Share Usage Description` (NSHealthShareUsageDescription), for example "Reads heart rate recorded by your watch to estimate workout calories."
   - `Privacy - Health Update Usage Description` (NSHealthUpdateUsageDescription), for example "Saves your workouts and estimated active energy to Apple Health."
3. Run the app again, then go to **Profile › Apple Health** and turn on the switch.

If the keys are missing, the app does not call HealthKit and explains what is missing, instead of crashing.

## What is implemented

| Feature | Status |
|---|---|
| First-launch health disclaimer (HIIT cautions: uncontrolled blood pressure, pregnancy, heart conditions; consult a clinician) | Implemented |
| Profile: weight, age, sex, kg/lb units, stored in UserDefaults | Implemented |
| Home/Gym mode switch, plus a "I have dumbbells" toggle for Home | Implemented |
| Exercise library: 15 home + 15 gym exercises, each with equipment, muscle group, type, MET value and original text instructions, shown with SF Symbols | Implemented |
| Interval presets defined as data: Tabata, Norwegian 4×4 (with 90–95% max-HR target in bpm), 30/30, 40/20, Beginner (10/20), Home circuit (40/20) | Implemented |
| Warm-up and cool-down phases; pause, resume and skip | Implemented |
| Timer runs from absolute timestamps, so the phase is correct after the screen locks | Implemented and unit-tested at the logic level |
| Screen kept awake during a session; local notifications at each phase boundary while locked | Implemented |
| Spoken cues (on-device AVSpeechSynthesizer), 3-2-1 countdown beeps, haptics | Implemented |
| Strength logger: sets, reps, weight, RPE; estimated 1RM (Epley with RPE-adjusted reps) | Implemented |
| Double-progression suggestion, deload suggestion every 4th training week (`DeloadPolicy.everyNthWeek`) | Implemented (suggestions only) |
| Rule-based session generator: filters by mode and equipment, skips muscles trained in the last 48 h | Implemented |
| MET calories (separate work/rest METs for HIIT; rest MET editable) | Implemented |
| Keytel 2005 heart-rate calories, with fallback to MET below 57% of max HR; never used for strength | Implemented, but only takes effect if Apple Health already holds heart-rate data for the session |
| Every calorie number labelled "estimate" | Implemented |
| Session summary, history (swipe to delete), progress view (weekly estimated kcal chart, estimated-1RM trend) | Implemented (SwiftData + Swift Charts) |
| HealthKit: save the workout and associate an active-energy sample with it (HKWorkoutBuilder); denied permission handled | Implemented, off by default |
| Unit tests: calorie formulas, Epley/RPE, double progression, deload, generator, timer phases/cues/clock | 38 tests, all passing on Linux (Swift 6.1.2); not yet run in Xcode |

## Limitations and simplifications

- **Live heart rate is not implemented.** An iPhone alone can't measure heart rate, and the app has no Bluetooth heart-rate-strap code. At the end of an interval session, the app reads the *average* heart rate that Apple Health already has for that time window. That data exists only if something like an Apple Watch recorded it. Without it, every calorie number uses the MET method.
- The Keytel equation is applied to the session's average heart rate, not minute by minute.
- Strength calories use one MET value (3.5) for the whole session time, rest included.
- The default HIIT rest MET (2.5) is an app choice, not a published value for "rest". You can change it in Profile.
- The deload week is counted in calendar weeks from your first logged strength session. It is a text suggestion; weights are not changed automatically.
- Interval sessions don't count toward the generator's 48-hour muscle rule. Only logged strength sets do.
- Countdown beeps use a system sound, so the ring/silent switch mutes them. Spoken cues still play with the switch on silent.
- Saving to Health happens when you tap "Save to Apple Health" on the summary, not automatically.

## Not tested (needs a Mac, a real iPhone or a watch)

- **The app target has not been compiled.** That covers every file outside `Core/`: the SwiftUI screens, SwiftData models, HealthKit, audio and notifications. The unit tests have not been run in Xcode or the iOS Simulator; they have only run on Linux.
- Real-device behaviour: audio, haptics, notifications while locked, keeping the screen awake, signing with a Personal Team.
- HealthKit authorization, saving workouts, and reading heart rate (needs a real device; heart rate also needs an Apple Watch or a strap app that writes to Health).
- SwiftData persistence across launches, and the Swift Charts rendering.
