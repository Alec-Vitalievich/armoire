import XCTest

@MainActor final class FlowTests: XCTestCase {
    let app = XCUIApplication()

    override func setUpWithError() throws { continueAfterFailure = false }
    func launch(_ arguments: String...) {
        app.launchArguments = ["-UITest"] + arguments
        app.launch()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 15))
    }
    func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 6), "Missing \(element)", file: file, line: line)
        element.tap()
    }
    func see(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 6), "Missing \(element)", file: file, line: line)
    }
    func shot(_ title: String) {
        Thread.sleep(forTimeInterval: 0.7)
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = title
        picture.lifetime = .keepAlways
        add(picture)
    }
    func count(_ name: String) -> XCUIElement { app.descendants(matching: .any)["count-" + name].firstMatch }

    /// A category, a subcategory and an item, which are still there after closing the app.
    func testAddAndKeep() {
        launch("-Fresh")
        tap(app.buttons["Add"])
        tap(app.buttons["New category"].firstMatch)
        let name = app.textFields["drawerName"]
        see(name)
        name.typeText("Candles")
        tap(app.buttons["candle"])
        shot("NewCategory")
        tap(app.buttons["Save"])
        let card = app.buttons["drawer-Candles"]
        see(card)
        if !card.isHittable { app.swipeUp() }
        tap(card)
        tap(app.buttons["New subcategory"])
        see(name)
        name.typeText("Winter scents")
        tap(app.buttons["Save"])
        tap(app.buttons["drawer-Winter scents"])
        see(app.staticTexts["Candles"])
        tap(app.buttons["Add item"])
        see(app.textFields["thingName"])
        app.textFields["thingName"].typeText("Fig candle")
        shot("NewItem")
        tap(app.buttons["Save"])
        see(count("Fig candle"))
        tap(app.buttons["One more Fig candle"])
        XCTAssertEqual(count("Fig candle").label, "2")
        app.terminate()
        launch()
        if !card.isHittable { app.swipeUp() }
        XCTAssertEqual(card.label, "Candles, 1 item")
        tap(card)
        XCTAssertEqual(count("Fig candle").label, "2")
        // Deleting a subcategory can keep what’s in it.
        tap(app.buttons["drawer-Winter scents"])
        tap(app.buttons["More"])
        tap(app.buttons["Delete category"])
        tap(app.buttons["Move contents to Candles"])
        XCTAssertTrue(app.buttons["drawer-Winter scents"].waitForNonExistence(timeout: 6))
        see(count("Fig candle"))
    }

    func testStockAndShopping() {
        launch("-Fresh", "-Sample")
        shot("Home")
        tap(app.buttons["drawer-Skin care"])
        see(count("Milky cleanser"))
        shot("Category")
        tap(app.buttons["One fewer Milky cleanser"])
        XCTAssertEqual(count("Milky cleanser").label, "1 bottle")
        tap(app.buttons["thing-Milky cleanser"])
        see(app.descendants(matching: .any)["listed"].firstMatch)
        shot("Item")
        tap(app.buttons["Edit"])
        see(app.textFields["thingName"])
        shot("EditItem")
        tap(app.buttons["Cancel"])
        tap(app.tabBars.buttons["To buy"])
        see(app.buttons["Bought Milky cleanser"])
        shot("ToBuy")
        tap(app.buttons["Bought Milky cleanser"])
        see(app.buttons["Add to my stock"])
        shot("Bought")
        tap(app.buttons["Add to my stock"])
        XCTAssertTrue(app.buttons["Bought Milky cleanser"].waitForNonExistence(timeout: 6))
        tap(app.tabBars.buttons["Find"])
        see(count("Milky cleanser"))
        XCTAssertEqual(count("Milky cleanser").label, "2 bottles")
        shot("Find")
        let search = app.searchFields.firstMatch
        tap(search)
        search.typeText("yarn pink")
        see(count("Merino double knit"))
        XCTAssertFalse(count("Milky cleanser").exists)
    }

    func testListByHand() {
        launch("-Fresh", "-Sample")
        tap(app.buttons["drawer-Makeup"])
        tap(app.buttons["thing-Satin lipstick"])
        XCTAssertEqual(app.buttons["wanted"].label, "Add to shopping list")
        tap(app.buttons["wanted"])
        XCTAssertEqual(app.buttons["wanted"].label, "Take off shopping list")
        shot("ItemWanted")
        tap(app.tabBars.buttons["To buy"])
        see(app.buttons["Bought Satin lipstick"])
        tap(app.tabBars.buttons["Home"])
        tap(app.buttons["wanted"])
        tap(app.tabBars.buttons["To buy"])
        XCTAssertTrue(app.buttons["Bought Satin lipstick"].waitForNonExistence(timeout: 6))
    }

    func testPicturesInTheDark() {
        launch("-Fresh", "-Sample")
        tap(app.buttons["Settings"])
        tap(app.descendants(matching: .any)["appearancePicker"].firstMatch)
        tap(app.buttons["Dark"])
        shot("Settings")
        tap(app.buttons["Done"])
        shot("HomeDark")
        tap(app.buttons["Use soon, 1"])
        see(count("Vitamin C drops"))
        shot("UseSoonDark")
    }
}
