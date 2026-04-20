import XCTest

final class FinVaultUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func test_flagshipFlow_unlockToTransferSuccess() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-uiTest",
            "-fakeBiometricSuccess",
            "-onboardingCompleted"
        ]
        app.launch()

        let unlockButton = app.buttons["unlock.cta"]
        XCTAssertTrue(unlockButton.waitForExistence(timeout: 10), "Unlock CTA did not appear")
        unlockButton.tap()

        let rootTabs = app.otherElements["rootTab.view"]
        XCTAssertTrue(rootTabs.waitForExistence(timeout: 10), "Tab bar did not appear after unlock")

        let netWorth = app.staticTexts["home.netWorth"]
        XCTAssertTrue(netWorth.waitForExistence(timeout: 5), "Net worth label missing")

        app.tabBars.buttons["Transactions"].tap()

        let transactions = app.otherElements["transactions.view"]
        XCTAssertTrue(transactions.waitForExistence(timeout: 5), "Transactions tab did not appear")

        let transferCTA = app.buttons["transactions.newTransfer"]
        XCTAssertTrue(transferCTA.waitForExistence(timeout: 5))
        transferCTA.tap()

        let form = app.otherElements["transfer.form.view"]
        XCTAssertTrue(form.waitForExistence(timeout: 5), "Transfer form did not appear")

        let amountField = app.textFields["transfer.form.amount"]
        XCTAssertTrue(amountField.waitForExistence(timeout: 5))
        amountField.tap()
        amountField.typeText("125.50")

        let continueButton = app.buttons["transfer.form.continue"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: 3))
        continueButton.tap()

        let otpHint = app.staticTexts["transfer.otp.hint"]
        XCTAssertTrue(otpHint.waitForExistence(timeout: 5), "OTP screen did not appear")

        let hintText = otpHint.label
        let otpCode = hintText.components(separatedBy: ": ").last ?? ""
        XCTAssertEqual(otpCode.count, 6, "OTP hint should expose a 6-digit code")

        let otpField = app.textFields["transfer.otp.field"]
        XCTAssertTrue(otpField.waitForExistence(timeout: 3))
        otpField.tap()
        otpField.typeText(otpCode)

        app.buttons["transfer.otp.verify"].tap()

        let confirm = app.otherElements["transfer.confirm.view"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Confirm step did not appear")

        app.buttons["transfer.confirm.submit"].tap()

        let successView = app.otherElements["transfer.success.view"]
        XCTAssertTrue(successView.waitForExistence(timeout: 10), "Transfer success screen did not appear")

        app.buttons["transfer.success.done"].tap()
        XCTAssertTrue(transactions.waitForExistence(timeout: 5), "Did not return to Transactions tab after transfer")
    }

    @MainActor
    func test_launchPerformance() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTest", "-fakeBiometricSuccess", "-onboardingCompleted"]
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            app.launch()
        }
    }
}
