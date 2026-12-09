import XCTest

final class RotationChecks: XCTestCase {
    @MainActor
    func testSettingsRemainsTappableAfterRotation() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-lucid.nativehome.onboarded.v1", "YES"]
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        XCTAssertTrue(app.buttons["外观设置"].waitForExistence(timeout: 15))
        XCUIDevice.shared.orientation = .landscapeRight
        waitForOrientation(app, portrait: false)
        XCUIDevice.shared.orientation = .portrait
        waitForOrientation(app, portrait: true)
        let settings = app.buttons["外观设置"]
        waitUntilHittable(settings)
        settings.tap()
        XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 10))
        app.buttons["完成"].tap()
    }

    @MainActor
    func testRecordMenuAndReclarificationAfterRotation() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-lucid.nativehome.onboarded.v1", "YES"]
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        let write = app.buttons["写下来"].firstMatch
        XCTAssertTrue(write.waitForExistence(timeout: 15))
        capture("home-portrait", app)
        write.tap()
        let input = app.textViews["此刻的思绪"]
        XCTAssertTrue(input.waitForExistence(timeout: 10))
        input.tap()
        input.typeText("Rotation check")
        app.buttons["理一理"].tap()
        let clarity = app.buttons["need-clarity"]
        XCTAssertTrue(clarity.waitForExistence(timeout: 10))
        clarity.tap()
        app.buttons["暂不确定"].tap()
        let finish = app.scrollViews["resolution-content"]
        XCTAssertTrue(finish.waitForExistence(timeout: 10))
        finish.swipeUp()
        let putDown = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "先放下")).firstMatch
        XCTAssertTrue(putDown.waitForExistence(timeout: 10))
        waitUntilHittable(putDown)
        putDown.tap()
        let save = app.buttons["保存这次整理"]
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: save)
        XCTAssertEqual(XCTWaiter.wait(for: [enabled], timeout: 10), .completed, app.debugDescription)
        capture("resolution-before-save", app)
        waitUntilHittable(save)
        save.tap()
        let review = app.buttons["回看"].firstMatch
        waitUntilHittable(review)
        review.tap()
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "record-row-")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), app.debugDescription)
        row.tap()
        let menu = app.buttons["record-options"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        XCUIDevice.shared.orientation = .landscapeLeft
        let landscape = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            app.windows.firstMatch.frame.width > app.windows.firstMatch.frame.height
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [landscape], timeout: 10), .completed)
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        let portrait = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            app.windows.firstMatch.frame.width < app.windows.firstMatch.frame.height
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [portrait], timeout: 10), .completed)
        waitUntilHittable(menu)
        capture("record-after-rotation", app)
        menu.tap()
        let followUp = app.buttons["补记后来发生的"]
        XCTAssertTrue(followUp.waitForExistence(timeout: 10))
        followUp.tap()
        XCTAssertTrue(app.buttons["取消"].waitForExistence(timeout: 10))
        app.buttons["取消"].tap()
        let clarify = app.buttons["reclarify-button"]
        XCTAssertTrue(clarify.waitForExistence(timeout: 10))
        waitUntilHittable(clarify)
        clarify.tap()
        XCTAssertTrue(app.staticTexts["现在，你更需要什么？"].waitForExistence(timeout: 10))
    }

    @MainActor
    private func waitForOrientation(_ app: XCUIApplication, portrait: Bool) {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            let frame = app.windows.firstMatch.frame
            return portrait ? frame.width < frame.height : frame.width > frame.height
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 15), .completed)
    }

    @MainActor
    private func waitUntilHittable(_ element: XCUIElement) {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 10), .completed, XCUIApplication().debugDescription)
    }

    @MainActor
    private func capture(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
