import XCTest

/// The parts that need the rest of the phone: its photo library, its files and its text size.
extension FlowTests {
    /// The colours of a square on the screen, as 8 by 8 blocks. The pictures are hidden from VoiceOver, so tests can only look at them.
    func colours(around middle: CGPoint, side: CGFloat) -> [Int] {
        let screen = XCUIScreen.main.screenshot().image, scale = screen.size.width / app.frame.width
        var bytes = [UInt8](repeating: 0, count: 8 * 8 * 4)
        let context = CGContext(data: &bytes, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 32, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.interpolationQuality = .high
        let pixels = scale * screen.scale
        let area = CGRect(x: (middle.x - side / 2) * pixels, y: (middle.y - side / 2) * pixels, width: side * pixels, height: side * pixels)
        context.draw(screen.cgImage!.cropping(to: area)!, in: CGRect(x: 0, y: 0, width: 8, height: 8))
        return bytes.map(Int.init)
    }
    func difference(_ one: [Int], _ other: [Int]) -> Int { zip(one, other).map { abs($0 - $1) }.reduce(0, +) / one.count }
    func rowPicture(_ name: String) -> [Int] {
        let row = app.buttons["thing-" + name]
        see(row)
        Thread.sleep(forTimeInterval: 1)
        return colours(around: CGPoint(x: row.frame.minX + 27, y: row.frame.midY), side: 36)
    }
    /// The large picture sits above the category’s name on the item page.
    func pagePicture(_ category: String) -> [Int] {
        let path = app.staticTexts[category]
        see(path)
        Thread.sleep(forTimeInterval: 1)
        return colours(around: CGPoint(x: path.frame.midX, y: path.frame.minY - 18 - 105), side: 140)
    }
    func choosePhoto() {
        tap(app.buttons["Choose a photo"])
        let photo = app.images.matching(identifier: "PXGGridLayout-Info").firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 20), "No photos to choose from")
        photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["Change photo"].waitForExistence(timeout: 20), "The photo wasn’t used")
    }

    func testPhotoAndBackup() {
        let name = "Milky cleanser", path = "Skin care › Cleansers"
        launch("-Fresh", "-Sample")
        tap(app.buttons["drawer-Skin care"])
        let drawnRow = rowPicture(name)
        tap(app.buttons["thing-" + name])
        let drawnPage = pagePicture(path)
        tap(app.buttons["Edit"])
        choosePhoto()
        shot("EditPhoto")
        tap(app.buttons["Save"])
        let page = pagePicture(path)
        XCTAssertGreaterThan(difference(page, drawnPage), 12, "The item page still shows the drawing")

        // The photo is still there after closing the app.
        app.terminate()
        launch()
        tap(app.buttons["drawer-Skin care"])
        let row = rowPicture(name)
        XCTAssertGreaterThan(difference(row, drawnRow), 12, "The row still shows the drawing")
        shot("PhotoRow")
        tap(app.buttons["thing-" + name])
        XCTAssertLessThan(difference(pagePicture(path), page), 4, "The item page shows another picture after reopening")
        shot("PhotoItem")

        // Export through the phone’s own save panel.
        tap(app.navigationBars.buttons.firstMatch)
        tap(app.navigationBars.buttons.firstMatch)
        tap(app.buttons["Settings"])
        tap(app.buttons["Export backup"])
        savePanel()

        // Delete the item for good. Reopening the app also deletes its photo, so only the backup has it.
        tap(app.buttons["Done"])
        tap(app.buttons["drawer-Skin care"])
        tap(app.buttons["thing-" + name])
        tap(app.buttons["More"])
        tap(app.buttons["Delete item"])
        tap(app.alerts.buttons["Delete"])
        XCTAssertTrue(app.buttons["thing-" + name].waitForNonExistence(timeout: 6))
        tap(app.navigationBars.buttons.firstMatch)
        tap(app.buttons["Settings"])
        tap(app.buttons["deleted"])
        tap(app.buttons["Clear this list"])
        tap(app.alerts.buttons["Clear"])
        see(app.staticTexts["Nothing has been deleted lately."])
        app.terminate()
        launch()
        XCTAssertEqual(app.buttons["drawer-Skin care"].label, "Skin care, 4 items, 1 running low")

        tap(app.buttons["Settings"])
        tap(app.buttons["Import backup"])
        openPanel()
        see(app.alerts["Replace what’s here?"])
        shot("Replace")
        tap(app.alerts.buttons["Replace"])
        tap(app.buttons["Done"])
        tap(app.buttons["drawer-Skin care"])
        XCTAssertLessThan(difference(rowPicture(name), row), 4, "The row doesn’t show the photo from the backup")
        XCTAssertEqual(count(name).label, "2 bottles")
        tap(app.buttons["thing-" + name])
        XCTAssertLessThan(difference(pagePicture(path), page), 4, "The item page doesn’t show the photo from the backup")
        shot("Restored")
    }
    func savePanel() {
        var save = app.buttons["DOCPicker.actionButton"]
        if save.waitForExistence(timeout: 20) {
            XCTAssertEqual(app.textFields["DOCPicker.filenameTextField"].value as? String, "Armoire backup")
        } else {
            // iOS 26 has another panel.
            save = app.buttons.matching(NSPredicate(format: "label IN {'Save', 'Move'}")).firstMatch
        }
        shot("SavePanel")
        XCTAssertTrue(save.exists, "The save panel didn’t open. Buttons: \(app.buttons.allElementsBoundByIndex.map { $0.identifier + "|" + $0.label })")
        tap(save)
        // A backup from an earlier run may be there already.
        let replace = app.buttons["Replace"].firstMatch
        if replace.waitForExistence(timeout: 3) { replace.tap() }
        XCTAssertTrue(save.waitForNonExistence(timeout: 10), "The save panel didn’t close")
        XCTAssertFalse(app.alerts["Backup"].exists, "The export reported a problem")
    }
    func openPanel() {
        let file = app.cells.matching(NSPredicate(format: "label BEGINSWITH 'Armoire backup'")).firstMatch
        let found = file.waitForExistence(timeout: 20)
        shot("OpenPanel")
        XCTAssertTrue(found, "The backup isn’t in the panel. Cells: \(app.cells.allElementsBoundByIndex.map { $0.identifier + "|" + $0.label }), buttons: \(app.buttons.allElementsBoundByIndex.map { $0.identifier + "|" + $0.label })")
        tap(file)
        let open = app.buttons["DOCPicker.actionButton"]
        if open.waitForExistence(timeout: 2) && open.isEnabled { open.tap() }
    }

    /// The first item is kept, and the next one starts empty in the same category.
    func testSaveAndAddAnother() {
        launch("-Fresh")
        tap(app.buttons["drawer-Knitting"])
        tap(app.buttons["drawer-Yarn"])
        tap(app.buttons["Add item"])
        let name = app.textFields["thingName"]
        see(name)
        name.typeText("Mohair lace")
        let another = app.buttons["Save and add another"]
        for _ in 0..<6 where !(another.exists && another.isHittable) { app.swipeUp() }
        tap(another)
        see(name)
        XCTAssertTrue(["", "Name"].contains(name.value as? String), "The name wasn’t emptied: \(String(describing: name.value))")
        XCTAssertTrue(name.isHittable, "The new item starts out of sight")
        XCTAssertTrue(app.staticTexts["Knitting › Yarn"].exists || app.buttons["thingDrawer"].label.contains("Knitting › Yarn"), "The category changed")
        XCTAssertFalse(app.buttons["Save"].isEnabled)
        shot("AddAnother")
        // The keyboard is up already, for the next name.
        name.typeText("Sock yarn")
        tap(app.buttons["Save"])
        see(count("Mohair lace"))
        see(count("Sock yarn"))
        XCTAssertEqual(count("Mohair lace").label, "1")
        XCTAssertEqual(count("Sock yarn").label, "1")
    }

    /// Everything can be reached and fits across the screen at the biggest text size.
    func testBiggestText() {
        launch("-Fresh", "-Sample", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL")
        shot("BigHome")
        fits("Running", .footnote, .regular, in: app.staticTexts["Running low"].firstMatch)
        reach(app.buttons["Running low, 2"])
        reach(app.buttons["Use soon, 1"])
        reach(app.buttons["spots"])
        app.buttons["spots"].tap()
        reach(app.buttons["spot-Bathroom shelf"])
        shot("BigPlaces")
        app.buttons["spot-Bathroom shelf"].tap()
        tap(app.buttons["More"])
        tap(app.buttons["Choose items"])
        tap(app.buttons["choose-Cleansing balm"])
        for title in ["Category", "Place", "To buy", "Delete"] { XCTAssertTrue(app.buttons["act-" + title].isHittable, "Can’t reach \(title)") }
        shot("BigChoose")
        tap(app.buttons["Done"])
        tap(app.navigationBars.buttons.firstMatch)
        tap(app.navigationBars.buttons.firstMatch)
        reach(app.buttons["drawer-Knitting"])
        fits("Where things", .subheadline, .semibold, in: app.buttons["spots"], margin: 28)
        fits("Knitting", .headline, .semibold, in: app.buttons["drawer-Knitting"], margin: 26)
        shot("BigHome2")
        reach(app.buttons["New category"])
        shot("BigHome3")
        reach(app.buttons["drawer-Skin care"], down: false)
        app.buttons["drawer-Skin care"].tap()
        see(app.buttons["drawer-Cleansers"])
        shot("BigCategory")
        fits("Moisturisers", .footnote, .semibold, in: app.buttons["drawer-Moisturisers"], margin: 20)
        reach(app.buttons["New subcategory"])
        shot("BigCategory2")
        reach(app.buttons["thing-Milky cleanser"])
        fits("cleanser", .body, .semibold, in: app.buttons["thing-Milky cleanser"])
        reach(app.buttons["One more Milky cleanser"])
        shot("BigCategory3")
        reach(app.buttons["thing-Vitamin C drops"])
        shot("BigCategory4")
        reach(app.buttons["Add item"])
        shot("BigCategory5")
        reach(app.buttons["thing-Milky cleanser"], down: false)
        app.buttons["thing-Milky cleanser"].tap()
        see(app.buttons["wanted"])
        shot("BigItem")
        reach(app.buttons["One more Milky cleanser"])
        shot("BigItem2")
        reach(app.buttons["wanted"])
        shot("BigItem3")
        reach(app.staticTexts["Running low at, 1 bottle"].firstMatch)
        shot("BigItem4")
        tap(app.tabBars.buttons["To buy"])
        let bought = app.buttons["Bought Cleansing balm"]
        see(bought)
        shot("BigToBuy")
        reach(bought)
        fits("Cleansing", .body, .semibold, in: app.buttons["buy-Cleansing balm"])
        bought.tap()
        reach(app.buttons["Bought more Cleansing balm"])
        shot("BigBought")
        reach(app.buttons["Put Cleansing balm back on the list"])
        tap(app.tabBars.buttons["Home"])
        for _ in 0..<3 where !app.buttons["Scan a barcode"].exists { tap(app.navigationBars.buttons.firstMatch) }
        tap(app.buttons["Scan a barcode"])
        reach(app.buttons["Use this number"])
        shot("BigScan")
        type("4006381333931")
        reach(app.buttons["Add a new item"])
        reach(app.buttons["It’s something I have"])
        reach(app.buttons["Scan another"])
        shot("BigScan2")
    }
    /// The longest word has to fit on one line, or it’s broken in the middle or cut short.
    func fits(_ word: String, _ style: UIFont.TextStyle, _ weight: UIFont.Weight, in element: XCUIElement, margin: CGFloat = 0, file: StaticString = #filePath, line: UInt = #line) {
        see(element, file: file, line: line)
        let size = UIFont.preferredFont(forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)).pointSize
        let needed = (word as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: size, weight: weight)]).width
        XCTAssertGreaterThanOrEqual(element.frame.width - margin + 1, needed, "“\(word)” doesn’t fit", file: file, line: line)
    }
    /// Scrolls until something can be tapped, and checks that it isn’t wider than the screen.
    func reach(_ element: XCUIElement, down: Bool = true, file: StaticString = #filePath, line: UInt = #line) {
        let bar = app.tabBars.firstMatch.frame.minY
        for _ in 0..<25 where !(element.exists && element.isHittable && element.frame.midY < bar) {
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: down ? 0.7 : 0.35))
            from.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: down ? 0.35 : 0.7)))
        }
        XCTAssertTrue(element.exists && element.isHittable, "Can’t reach \(element)", file: file, line: line)
        XCTAssertGreaterThanOrEqual(element.frame.minX, 0, "Cut off on the left: \(element)", file: file, line: line)
        XCTAssertLessThanOrEqual(element.frame.maxX, app.frame.width, "Cut off on the right: \(element)", file: file, line: line)
    }
}
