import XCTest

final class SearchScreenTests: XCTestCase {
    @MainActor
    func testContinueStaysInPlaceWhenSheetExpands() {
        let app = XCUIApplication()
        app.launch()
        let button = app.buttons["Continue"]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        let initial = button.frame
        let title = app.staticTexts["Find flights"]
        let start = title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -320)))
        XCTAssertLessThan(title.frame.midY, app.frame.height / 3)
        XCTAssertEqual(button.frame.minY, initial.minY, accuracy: 1, "The top of Continue moved")
        XCTAssertEqual(button.frame.maxY, initial.maxY, accuracy: 1, "The bottom of Continue moved")
        XCTAssertEqual(button.frame.maxX, initial.maxX, accuracy: 1, "The right edge of Continue moved")
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: initial.midX, dy: initial.maxY - 6)).tap()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    func testMapAndFlightOptions() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["Show satellite map"].tap()
        app.buttons["Show street map"].tap()
        XCTAssertFalse(app.buttons["Expand map"].exists)
        XCTAssertTrue(app.datePickers["Departure"].waitForExistence(timeout: 5))
        let title = app.staticTexts["Find flights"]
        let header = title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        header.press(forDuration: 0.1, thenDragTo: header.withOffset(CGVector(dx: 0, dy: 200)))
        XCTAssertTrue(app.buttons["origin"].waitForNonExistence(timeout: 5))
        let collapsedHeader = title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        collapsedHeader.press(forDuration: 0.1, thenDragTo: collapsedHeader.withOffset(CGVector(dx: 0, dy: -280)))
        XCTAssertTrue(app.buttons["origin"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        let searchButton = app.buttons["Continue"]
        XCTAssertTrue(searchButton.isHittable)
        XCTAssertFalse(app.buttons["Collapse search panel"].exists)
        XCTAssertGreaterThan(searchButton.frame.midX, app.frame.midX)
        XCTAssertGreaterThan(searchButton.frame.minY, app.buttons["searchOptions"].frame.maxY)
        app.buttons["searchOptions"].tap()
        for label in ["Travelers", "Cabin", "Max. stops"] {
            XCTAssertTrue(app.staticTexts[label].exists, "Missing search option \(label)")
        }
        app.buttons["Cabin"].tap()
        app.buttons["Business"].tap()
        XCTAssertTrue(app.buttons["Cabin"].label.contains("Business") || app.staticTexts["Business"].exists
                      || (app.buttons["Cabin"].value as? String) == "Business")
        app.navigationBars["Flight options"].buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["searchOptions"].label.contains("Business"))
        searchButton.tap()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    func testAirportSelectionSwapAndValidation() {
        let app = XCUIApplication()
        app.launch()
        func choose(_ field: String, _ code: String) {
            app.buttons[field].tap()
            let input = app.searchFields.firstMatch
            XCTAssertTrue(input.waitForExistence(timeout: 5))
            input.tap()
            input.typeText(code.lowercased())
            let airport = app.buttons["airport-\(code)"]
            XCTAssertTrue(airport.waitForExistence(timeout: 8))
            airport.tap()
        }

        choose("origin", "HKG")
        let style = app.buttons["Show satellite map"]
        let fit = app.buttons["Fit route"]
        XCTAssertTrue(fit.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(style.frame.midX, app.frame.midX)
        XCTAssertEqual(fit.frame.midX, style.frame.midX, accuracy: 1)
        XCTAssertGreaterThanOrEqual(fit.frame.minY - style.frame.maxY, 11)
        fit.tap()
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Home map controls"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        choose("destination", "DUT")
        app.buttons["Swap airports"].tap()
        XCTAssertTrue(app.buttons["origin"].label.contains("DUT"))
        XCTAssertTrue(app.buttons["destination"].label.contains("HKG"))
        choose("destination", "DUT")
        XCTAssertTrue(app.staticTexts["Choose two different airports."].exists)
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.navigationBars["Flying to"].waitForExistence(timeout: 5))
    }
}
