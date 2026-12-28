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
        XCTAssertEqual(app.buttons["wanted"].label, "Take off shopping list")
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

    /// Several items typed at once, moved and placed together, then one place renamed.
    func testSeveralAndPlaces() {
        launch("-Fresh", "-Sample")
        tap(app.buttons["drawer-Knitting"])
        tap(app.buttons["More"])
        tap(app.buttons["Choose items"])
        tap(app.buttons["Done"])
        tap(app.navigationBars.buttons.firstMatch)
        tap(app.buttons["Add"])
        tap(app.buttons["Several items"])
        let text = app.descendants(matching: .any)["severalText"].firstMatch
        see(text)
        text.typeText("Sock yarn x3\nStitch markers\nMilky cleanser")
        see(app.staticTexts["3 items"])
        see(app.staticTexts["You already have this in Skin care › Cleansers."])
        shot("Several")
        tap(app.navigationBars.buttons["Add"])

        // They have no place yet, so choose them from there.
        tap(app.buttons["spots"])
        see(app.buttons["spot-Bathroom shelf"])
        shot("Places")
        let loose = app.buttons["spot-No place yet"]
        XCTAssertEqual(loose.label, "No place yet, 3 items")
        tap(loose)
        shot("NoPlace")
        tap(app.buttons["Choose where they go"])
        XCTAssertFalse(app.buttons["act-Place"].isEnabled)
        tap(app.buttons["choose-Sock yarn"])
        tap(app.buttons["choose-Stitch markers"])
        shot("Choose")
        tap(app.buttons["act-Place"])
        shot("ChoosePlace")
        // Going back without choosing a place keeps what was ticked.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
        see(app.navigationBars["2 chosen"])
        tap(app.buttons["act-Place"])
        tap(app.buttons["Yarn box"])
        XCTAssertEqual(app.staticTexts["chosenDone"].firstMatch.label, "2 items kept in Yarn box")
        tap(app.buttons["choose-Sock yarn"])
        tap(app.buttons["act-Category"])
        let yarn = app.buttons["pick-Yarn"]
        see(app.buttons["pick-Skin care"])
        for _ in 0..<6 where !(yarn.exists && yarn.isHittable) { app.swipeUp() }
        tap(yarn)
        see(app.staticTexts["1 item moved to Knitting › Yarn"])
        shot("Chosen")
        tap(app.buttons["Done"])
        see(count("Milky cleanser"))
        XCTAssertFalse(count("Sock yarn").exists)
        tap(app.navigationBars.buttons.firstMatch)
        XCTAssertEqual(app.buttons["spot-Yarn box"].label, "Yarn box, 4 items")

        // Naming it after another place joins the two.
        tap(app.buttons["spot-Yarn box"])
        XCTAssertEqual(count("Sock yarn").label, "3")
        shot("Place")
        tap(app.buttons["More"])
        tap(app.buttons["Rename place"])
        let name = app.alerts.textFields.firstMatch
        see(name)
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 12) + "Sewing basket")
        tap(app.alerts.buttons["Rename"])
        see(app.staticTexts["6 items"])
        tap(app.navigationBars.buttons.firstMatch)
        XCTAssertEqual(app.buttons["spot-Sewing basket"].label, "Sewing basket, 6 items")
        XCTAssertFalse(app.buttons["spot-Yarn box"].exists)
    }

    /// Notes can have more than one line.
    func testLongNotes() {
        launch("-Fresh", "-Sample")
        tap(app.buttons["drawer-Makeup"])
        tap(app.buttons["thing-Satin lipstick"])
        tap(app.buttons["Edit"])
        let notes = app.textViews.firstMatch
        for _ in 0..<8 where !(notes.exists && notes.isHittable) { app.swipeUp() }
        tap(notes)
        notes.typeText("Lovely for winter\nToo dark for summer")
        XCTAssertEqual(notes.value as? String, "Lovely for winter\nToo dark for summer")
        shot("Notes")
        tap(app.buttons["Save"])
        app.swipeUp()
        see(app.staticTexts["Lovely for winter\nToo dark for summer"])
        shot("NotesSaved")
    }

    /// Deleted items can come back, together with their category, even after closing the app.
    func testBringBack() {
        launch("-Fresh", "-Sample")
        tap(app.buttons["drawer-Hair"])
        tap(app.buttons["More"])
        tap(app.buttons["Delete category"])
        tap(app.alerts.buttons["Delete with 1 item"])
        XCTAssertTrue(app.buttons["drawer-Hair"].waitForNonExistence(timeout: 6))
        app.terminate()
        launch()
        XCTAssertFalse(app.buttons["drawer-Hair"].exists)
        tap(app.buttons["Settings"])
        tap(app.buttons["deleted"])
        see(app.buttons["Bring back Gentle shampoo"])
        shot("Deleted")
        tap(app.buttons["Bring back Gentle shampoo"])
        see(app.staticTexts["Nothing has been deleted lately."])
        tap(app.navigationBars.buttons.firstMatch)
        tap(app.buttons["Done"])
        let hair = app.buttons["drawer-Hair"]
        for _ in 0..<4 where !(hair.exists && hair.isHittable) { app.swipeUp() }
        tap(hair)
        see(app.buttons["drawer-Shampoo & conditioner"])
        see(count("Gentle shampoo"))
    }

    /// Opening one, finishing it, and saying not to buy it again.
    func testFinishAndSkip() {
        launch("-Fresh", "-Sample")
        tap(app.buttons["drawer-Skin care"])
        let drops = app.buttons["thing-Vitamin C drops"]
        for _ in 0..<4 where !(drops.exists && drops.isHittable) { app.swipeUp() }
        tap(drops)
        shot("OpenItem")
        tap(app.buttons["finish"])
        see(app.alerts["Would you buy it again?"])
        shot("Again")
        tap(app.alerts.buttons["Yes"])
        XCTAssertEqual(count("Vitamin C drops").label, "0 bottles")
        see(app.staticTexts["Usually lasts, about 5 months"])
        see(app.staticTexts["Buy again, Yes"])
        XCTAssertFalse(app.buttons["open"].exists)
        // A new bottle doesn’t take the old one’s date.
        tap(app.buttons["wanted"])
        tap(app.tabBars.buttons["To buy"])
        tap(app.buttons["Bought Vitamin C drops"])
        tap(app.buttons["Add to my stock"])
        tap(app.tabBars.buttons["Home"])
        XCTAssertEqual(count("Vitamin C drops").label, "1 bottle")
        shot("NewBottle")
        tap(app.buttons["open"])
        see(app.buttons["finish"])

        // Something that ran low can come off the list, until its amount changes.
        tap(app.navigationBars.buttons.firstMatch)
        let balm = app.buttons["thing-Cleansing balm"]
        for _ in 0..<4 where !(balm.exists && balm.isHittable) { app.swipeDown() }
        tap(balm)
        tap(app.buttons["wanted"])
        XCTAssertEqual(app.buttons["wanted"].label, "Add to shopping list")
        tap(app.buttons["One fewer Cleansing balm"])
        XCTAssertEqual(app.buttons["wanted"].label, "Take off shopping list")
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
        tap(app.navigationBars.buttons.firstMatch)
        tap(app.buttons["spots"])
        see(app.buttons["spot-Bathroom shelf"])
        shot("PlacesDark")
        tap(app.buttons["spot-Bathroom shelf"])
        tap(app.buttons["More"])
        tap(app.buttons["Choose items"])
        tap(app.buttons["choose-Milky cleanser"])
        shot("ChooseDark")
    }
}
