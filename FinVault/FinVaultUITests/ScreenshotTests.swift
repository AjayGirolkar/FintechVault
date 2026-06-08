import XCTest

/// Automated screenshot capture for the README / case study (S-UI-4).
/// `-uiTest` bypasses Supabase auth; `-uiTestSkipUnlock` routes splash → tab bar directly.
final class ScreenshotTests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = true
    }

    func testCaptureLight() { runCapture(appearance: "-uiTestLight", prefix: "light") }
    func testCaptureDark() { runCapture(appearance: "-uiTestDark", prefix: "dark") }

    private func runCapture(appearance: String, prefix: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTest", "-fakeBiometricSuccess", "-uiTestSkipUnlock", appearance]
        app.launch()
        sleep(5)
        capture(prefix, "01-Home")
        switchTab(app, "Wealth"); capture(prefix, "02-Wealth")
        switchTab(app, "Transactions"); capture(prefix, "03-Transactions")
        switchTab(app, "Accounts"); capture(prefix, "04-Accounts")
        switchTab(app, "Profile"); capture(prefix, "05-Profile")
    }

    private func switchTab(_ app: XCUIApplication, _ label: String) {
        let inTabBar = app.tabBars.buttons[label]
        let anyButton = app.buttons[label].firstMatch
        if inTabBar.waitForExistence(timeout: 5) {
            inTabBar.tap()
        } else if anyButton.waitForExistence(timeout: 2) {
            anyButton.tap()
        }
        sleep(2)
    }

    private func capture(_ prefix: String, _ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "\(prefix)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
