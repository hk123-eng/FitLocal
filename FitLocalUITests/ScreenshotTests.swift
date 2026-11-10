import XCTest

/// Walks through the main screens in the Simulator and saves a screenshot of each.
/// Screenshots are attached to the test result and, when running in the Simulator,
/// also written to ~/fitlocal-screens on the host Mac for CI to collect.
@MainActor
final class ScreenshotTests: XCTestCase {
    private var app: XCUIApplication!
    private var counter = 0

    func testCaptureScreens() {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launch()
        allowSystemAlerts()

        // First launch: disclaimer, then profile.
        if app.buttons["I understand"].waitForExistence(timeout: 10) {
            snap("disclaimer")
            app.buttons["I understand"].tap()
        }
        if app.buttons["Continue"].waitForExistence(timeout: 5) {
            snap("profile-setup")
            app.buttons["Continue"].tap()
        }

        // Train tab.
        XCTAssertTrue(app.staticTexts["Tabata"].waitForExistence(timeout: 5))
        snap("train")

        // Interval session.
        app.staticTexts["Tabata"].tap()
        if app.buttons["Start"].waitForExistence(timeout: 5) {
            snap("tabata-setup")
            app.buttons["Start"].tap()
            acceptNotificationPermission()
            sleep(2)
            snap("timer-warmup")
            tapIfExists(app.buttons["Skip phase"])
            sleep(2)
            snap("timer-work")
            tapIfExists(app.buttons["End"])
            tapIfExists(app.buttons["End and save"])
            if app.buttons["Done"].waitForExistence(timeout: 10) {
                snap("interval-summary")
                app.buttons["Done"].tap()
            }
        }
        goBack()

        // Strength session from the generator.
        tapIfExists(app.buttons["Generate a session"])
        if app.buttons["Start session"].waitForExistence(timeout: 5) {
            snap("generated-session")
            app.buttons["Start session"].tap()
            let addSet = app.buttons["Add set"].firstMatch
            if addSet.waitForExistence(timeout: 5) {
                addSet.tap()
                addSet.tap()
                addSet.tap()
                snap("strength-logger")
                tapIfExists(app.buttons["Finish"])
                if app.buttons["Done"].waitForExistence(timeout: 5) {
                    snap("strength-summary")
                    app.buttons["Done"].tap()
                }
            }
        }

        // Other tabs.
        openTab("Exercises")
        snap("exercise-library")
        tapIfExists(app.staticTexts["Push-up"])
        sleep(1)
        snap("exercise-detail")
        goBack()

        openTab("History")
        snap("history")
        openTab("Progress")
        snap("progress")
        openTab("Profile")
        snap("profile")
    }

    // MARK: - Helpers

    private func snap(_ name: String) {
        sleep(1)
        counter += 1
        let fileName = String(format: "%02d-%@", counter, name)
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = fileName
        attachment.lifetime = .keepAlways
        add(attachment)
        if let hostHome = ProcessInfo.processInfo.environment["SIMULATOR_HOST_HOME"] {
            let dir = URL(fileURLWithPath: hostHome).appendingPathComponent("fitlocal-screens")
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? screenshot.pngRepresentation.write(to: dir.appendingPathComponent(fileName + ".png"))
        }
    }

    private func tapIfExists(_ element: XCUIElement, timeout: TimeInterval = 5) {
        if element.waitForExistence(timeout: timeout) {
            element.tap()
        }
    }

    private func openTab(_ name: String) {
        tapIfExists(app.tabBars.buttons[name])
        sleep(1)
    }

    private func goBack() {
        let back = app.navigationBars.buttons.element(boundBy: 0)
        if back.waitForExistence(timeout: 3) { back.tap() }
        sleep(1)
    }

    private func acceptNotificationPermission() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons["Allow"]
        if allow.waitForExistence(timeout: 5) {
            allow.tap()
        }
    }

    private func allowSystemAlerts() {
        addUIInterruptionMonitor(withDescription: "System alert") { alert in
            if alert.buttons["Allow"].exists {
                alert.buttons["Allow"].tap()
                return true
            }
            return false
        }
    }
}
