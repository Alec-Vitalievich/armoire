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
        // One tap moves it into the stock. It can be put back, and the number can be changed.
        let back = app.buttons["Put Milky cleanser back on the list"], number = app.descendants(matching: .any)["bought-Milky cleanser"].firstMatch
        see(back)
        XCTAssertFalse(app.buttons["Bought Milky cleanser"].exists)
        XCTAssertEqual(number.label, "1 bottle")
        shot("Ticked")
        tap(back)
        see(app.buttons["Bought Milky cleanser"])
        see(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'You have 1 bottle'")).firstMatch)
        tap(app.buttons["Bought Milky cleanser"])
        tap(app.buttons["Bought more Milky cleanser"])
        XCTAssertEqual(number.label, "2 bottles")
        tap(app.buttons["Bought fewer Milky cleanser"])
        tap(app.buttons["Bought Cleansing balm"])
        shot("TickedTwo")
        tap(app.buttons["Bought Gentle shampoo"])
        see(app.staticTexts["That’s everything"])
        shot("AllTicked")
        tap(app.buttons["Clear what I bought"])
        see(app.staticTexts["Nothing to buy"])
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
        let text = app.textViews["severalText"]
        see(text)
        text.typeText("Sock yarn x3\nStitch markers\nMilky cleanser")
        see(app.staticTexts["3 items"])
        see(app.staticTexts["You already have this in Skin care › Cleansers."])
        shot("Several")
        tap(app.navigationBars["Add several"].buttons["Add"])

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
        see(app.buttons["Put Vitamin C drops back on the list"])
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

    /// A reminder is planned from an item’s dates, arrives, and opens the right page.
    func testReminders() {
        launch("-Fresh", "-Sample")
        tap(app.buttons["Settings"])
        let toggle = app.switches["remindSwitch"].firstMatch
        see(toggle)
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        let phone = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        // It only asks the first time.
        let allow = phone.alerts.buttons["Allow"]
        if allow.waitForExistence(timeout: 10) { allow.tap() }
        let next = app.staticTexts["nextReminder"]
        XCTAssertTrue(next.waitForExistence(timeout: 15), "Nothing was planned")
        let week = next.label
        shot("Reminders")
        tap(app.descendants(matching: .any)["remindDays"].firstMatch)
        tap(app.buttons["3 days"])
        let changed = expectation(for: NSPredicate(format: "label != %@", week), evaluatedWith: next)
        wait(for: [changed], timeout: 10)
        shot("RemindersThreeDays")
        tap(app.buttons["Done"])

        // This time it comes after a few seconds.
        app.terminate()
        launch("-RemindSoon")
        Thread.sleep(forTimeInterval: 2)
        XCUIDevice.shared.press(.home)
        let banner = phone.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Vitamin C drops'")).firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout: 40), "No reminder came")
        // Straight away, because it only stays for a few seconds.
        banner.tap()
        XCTAssertTrue(app.navigationBars["Use soon"].waitForExistence(timeout: 15), "The reminder opened another page")
        see(count("Vitamin C drops"))

        // The item’s own page has the same switch.
        tap(app.buttons["thing-Vitamin C drops"])
        tap(app.buttons["Edit"])
        for _ in 0..<5 where !(toggle.exists && toggle.isHittable) { app.swipeUp() }
        XCTAssertEqual(toggle.value as? String, "1")
        shot("ReminderInItem")
    }

    func type(_ code: String) {
        let box = app.textFields["typedCode"]
        tap(box)
        box.typeText(code)
        tap(app.buttons["Use this number"])
    }
    /// A simulator has no camera, so this types the numbers. The rest is the same as after scanning.
    func testBarcodes() {
        launch("-Fresh", "-Sample")
        tap(app.buttons["Scan a barcode"])
        see(app.staticTexts["No camera here"])
        shot("Scan")
        type("4006381333932")
        see(app.staticTexts["wrongCode"])
        shot("ScanWrong")
        let box = app.textFields["typedCode"]
        tap(box)
        box.typeText(XCUIKeyboardKey.delete.rawValue + "1")
        tap(app.buttons["Use this number"])

        // It belongs to something that’s here already, which is on the shopping list.
        see(app.staticTexts["Not in Armoire yet"])
        shot("ScanUnknown")
        tap(app.buttons["It’s something I have"])
        see(app.buttons["match-Milky cleanser"])
        shot("ScanMatch")
        tap(app.buttons["match-Cleansing balm"])
        see(count("Cleansing balm"))
        XCTAssertEqual(count("Cleansing balm").label, "1 jar")
        shot("ScanFound")
        tap(app.buttons["tick-Cleansing balm"])
        XCTAssertTrue(app.buttons["tick-Cleansing balm"].waitForNonExistence(timeout: 6))
        XCTAssertEqual(count("Cleansing balm").label, "2 jars")
        tap(app.buttons["thing-Cleansing balm"])
        see(app.staticTexts["Barcode, 4006381333931"])
        shot("ScanItem")
        tap(app.navigationBars.buttons.firstMatch)

        // Something new keeps the barcode it was scanned with.
        tap(app.buttons["Scan another"])
        type("036000291452")
        tap(app.buttons["Add a new item"])
        see(app.textFields["thingName"])
        app.textFields["thingName"].typeText("Rose soap")
        tap(app.buttons["Save"])
        see(count("Rose soap"))
        tap(app.navigationBars.buttons["Done"])

        // Both are known after closing the app, and an item’s own page can take another barcode.
        app.terminate()
        launch()
        tap(app.buttons["Scan a barcode"])
        type("0036000291452")
        tap(app.buttons["thing-Rose soap"])
        tap(app.buttons["Edit"])
        let scan = app.buttons["scanHere"]
        for _ in 0..<6 where !(scan.exists && scan.isHittable) { app.swipeUp() }
        shot("EditBarcode")
        tap(scan)
        type("4006381333931")
        see(app.staticTexts["Cleansing balm has this barcode too."])
        tap(app.buttons["Remove barcode 4006381333931"])
        XCTAssertTrue(app.staticTexts["Cleansing balm has this barcode too."].waitForNonExistence(timeout: 6))
        tap(app.buttons["Save"])
        see(app.staticTexts["Barcode, 0036000291452"])
    }

    /// Runs after testFinishAndSkip of version 1.2.0, on the same phone.
    func testUpdateKeepsEverything() {
        launch()
        shot("Updated")
        tap(app.buttons["drawer-Skin care"])
        see(app.buttons["thing-Milky cleanser"])
        XCTAssertEqual(count("Milky cleanser").label, "2 bottles")
        let drops = app.buttons["thing-Vitamin C drops"]
        for _ in 0..<4 where !(drops.exists && drops.isHittable) { app.swipeUp() }
        tap(drops)
        XCTAssertEqual(count("Vitamin C drops").label, "1 bottle")
        see(app.staticTexts["Usually lasts, about 5 months"])
        see(app.staticTexts["Buy again, Yes"])
        see(app.buttons["finish"])
        tap(app.tabBars.buttons["To buy"])
        see(app.buttons["Bought Cleansing balm"])
        see(app.buttons["Bought Gentle shampoo"])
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
        tap(app.buttons["Done"])
        tap(app.tabBars.buttons["To buy"])
        tap(app.buttons["Bought Cleansing balm"])
        shot("ToBuyDark")
        tap(app.tabBars.buttons["Home"])
        for _ in 0..<3 where !app.buttons["Scan a barcode"].exists { tap(app.navigationBars.buttons.firstMatch) }
        tap(app.buttons["Scan a barcode"])
        type("4006381333931")
        see(app.staticTexts["Not in Armoire yet"])
        shot("ScanDark")
    }
}
