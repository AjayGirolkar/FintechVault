import XCTest

/// Automated screenshot capture for the README / case study (S-UI-4).
///
/// `-uiTest` bypasses Supabase auth and routes splash → unlock; `-fakeBiometricSuccess` makes the
/// unlock CTA succeed (and `unlock.mockLogin` is a DEBUG fallback). Appearance is forced via
/// `-uiTestLight` / `-uiTestDark`. Captures are `.keepAlways` attachments; extract with:
///   xcrun xcresulttool export attachments --path <bundle>.xcresult --output-path <dir>
final class ScreenshotTests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = true
    }

    func testCaptureLight() { runCapture(appearance: "-uiTestLight", prefix: "light") }
    func testCaptureDark() { runCapture(appearance: "-uiTestDark", prefix: "dark") }

    private func runCapture(appearance: String, prefix: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTest", "-fakeBiometricSuccess", appearance]
        app.launch()

        let lockedTitle = app.staticTexts["Unlock FinVault"]
        _ = lockedTitle.waitForExistence(timeout: 15)
        capture(prefix, "00-Unlock")
        advancePastUnlock(app, lockedTitle: lockedTitle)

        // Give the first tab's data time to load.
        sleep(3)
        capture(prefix, "01-Home")
        switchTab(app, "Wealth"); capture(prefix, "02-Wealth")
        switchTab(app, "Transactions"); capture(prefix, "03-Transactions")
        switchTab(app, "Accounts"); capture(prefix, "04-Accounts")
        switchTab(app, "Profile"); capture(prefix, "05-Profile")
    }

    private func advancePastUnlock(_ app: XCUIApplication, lockedTitle: XCUIElement) {
        for _ in 0..<6 {
            if !lockedTitle.exists { return }
            let cta = app.buttons["unlock.cta"]
            let mock = app.buttons["unlock.mockLogin"]
            if cta.exists, cta.isHittable {
                cta.tap()
            } else if mock.exists, mock.isHittable {
                mock.tap()
            } else {
                app.tap()
            }
            sleep(2)
        }
        XCTAssertFalse(lockedTitle.exists, "Still on unlock screen after retries")
    }

    private func switchTab(_ app: XCUIApplication, _ label: String) {
        let inTabBar = app.tabBars.buttons[label]
        let anyButton = app.buttons[label]
        if inTabBar.waitForExistence(timeout: 4), inTabBar.isHittable {
            inTabBar.tap()
        } else if anyButton.exists, anyButton.isHittable {
            anyButton.tap()
        }
        sleep(2)
    }

    private func capture(_ prefix: String, _ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = "\(prefix)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
