import Foundation

@main enum LogicTests {
    static func check(_ ok: Bool, _ what: String) { precondition(ok, what) }
    static func main() throws {
        BackupTests.run()
        try categories()
        items()
        try tidying()
        useAndFinish()
        remindersAndTicks()
        try barcodes()
        amounts()
        try saves()
        colours()
        print("Passed category, item, amount, search, save, backup and colour checks.")
    }

    static func categories() throws {
        var stock = Stock.starter
        check(stock.children(nil).map(\.name) == ["Skin care", "Makeup", "Hair", "Sewing", "Knitting"], "Starter")
        let skin = stock.children(nil)[0], serums = stock.children(skin.id)[1]
        let vitamin = Drawer("Vitamin C", in: serums.id)
        stock.put(vitamin)
        check(stock.pathName(vitamin.id) == "Skin care › Serums › Vitamin C", "Subcategories of subcategories")
        check(stock.outline().first { $0.drawer.id == vitamin.id }?.depth == 2, "Depth")
        check(!stock.canMove(skin.id, to: vitamin.id) && !stock.canMove(skin.id, to: skin.id) && stock.canMove(serums.id, to: nil), "No loops")
        var bad = skin
        bad.parent = vitamin.id
        stock.put(bad)
        check(stock.drawer(skin.id)?.parent == nil, "A loop isn’t saved")

        stock.put(Thing("Drops", in: vitamin.id))
        stock.put(Thing("Oil", in: serums.id))
        check(stock.inside(skin.id).count == 2 && stock.things(in: skin.id).isEmpty, "Counts what’s in subcategories")
        stock.remove(serums.id, movingTo: skin.id)
        check(stock.things(in: skin.id).map(\.name) == ["Oil"] && stock.drawer(vitamin.id)?.parent == skin.id, "Contents move up")
        stock.remove(skin.id, movingTo: nil)
        check(stock.drawer(skin.id) != nil, "Items are never left without a category")
        stock.removeAll(skin.id)
        check(stock.things.isEmpty && stock.children(nil).count == 4, "Everything inside goes")

        let order = Array(stock.children(nil).map(\.id).reversed()), makeup = order.last!
        let faces = stock.children(makeup)
        stock.arrange(nil, order)
        check(stock.children(nil).map(\.id) == order && stock.children(makeup) == faces, "New order")
        stock.arrange(nil, [makeup])
        check(stock.children(nil).map(\.id) == order, "Half an order changes nothing")

        // A damaged file still shows everything.
        var a = Drawer("A"), b = Drawer("B"), c = Drawer("C")
        a.parent = b.id
        b.parent = a.id
        c.parent = UUID()
        var damaged = Stock(drawers: [a, b, c, c], things: [Thing("Lost", in: UUID()), Thing("Kept", in: a.id)])
        damaged.repair()
        check(damaged.drawers.count == 4 && Set(damaged.outline().map(\.drawer.id)).count == 4, "Every category can be reached")
        check(damaged.pathName(damaged.things[0].drawer) == "Unsorted" && damaged.things[1].drawer == a.id, "Every item can be reached")
        var sound = Stock.starter
        let before = sound
        sound.repair()
        check(sound == before, "Nothing changes when all is well")
    }

    static func items() {
        let drawer = Drawer("Yarn")
        var stock = Stock(drawers: [drawer])
        var wool = Thing("Merino", in: drawer.id)
        check(wool.level == .fine && !wool.toBuy, "Not low unless asked")
        wool.add(-3)
        check(wool.count == 0 && wool.level == .out && !wool.toBuy, "Never below none")
        wool.lowAt = 2
        check(wool.toBuy && wool.suggested == 3, "Low, and enough to stop being low")
        wool.bought(3)
        check(wool.count == 3 && !wool.toBuy, "Bought")
        wool.wanted = true
        check(wool.toBuy && wool.suggested == 1, "On the list by hand")
        wool.bought(1)
        check(!wool.toBuy && wool.count == 4, "Off the list")
        wool.lowAt = 2
        wool.count = 1.5
        check(wool.suggested == 1 && wool.level == .low, "Part of one")

        let calendar = Calendar.current, now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: 15))!
        func day(_ year: Int, _ month: Int, _ day: Int) -> Date { calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 9))! }
        var cream = Thing("Crème", in: drawer.id)
        cream.opened = day(2026, 7, 10)
        check(cream.useBy == nil, "Opened, but nobody knows how long it lasts")
        cream.lasts = 6
        check(cream.daysLeft(now) == 15 && cream.useSoon(now), "Six months after opening")
        cream.expires = day(2026, 12, 26)
        check(cream.daysLeft(now) == 0, "The earlier date counts")
        cream.expires = day(2028, 1, 1)
        cream.count = 2
        cream.finishOne()
        check(cream.count == 1 && cream.opened == nil && !cream.useSoon(now), "The next one is new")
        cream.expires = day(2026, 12, 1)
        check(cream.useSoon(now), "Past its date")
        cream.count = 0
        check(!cream.useSoon(now), "None left to use")

        cream.count = 1
        cream.place = "Bathroom"
        stock.put(cream)
        stock.put(wool)
        check(stock.search("creme bath").map(\.name) == ["Crème"], "Accents don’t matter")
        check(stock.search("yarn").count == 2 && stock.search(" ").count == 2 && stock.search("creme wool").isEmpty, "Search")
        check(Stock.sorted(stock.things, .fewest).first?.name == "Crème" && Stock.sorted(stock.things, .name).map(\.name) == ["Crème", "Merino"], "Order")
        stock.change(cream.id) { $0.count = 9 }
        check(stock.thing(cream.id)?.count == 9 && stock.things.count == 2, "Change one")
        for place in ["Box", "Shelf", "Shelf", ""] {
            var thing = Thing("x", in: drawer.id)
            thing.place = place
            stock.put(thing)
        }
        check(stock.used(\.place) == ["Shelf", "Bathroom", "Box"], "Most used first")
    }

    static func tidying() throws {
        let top = Drawer("Sewing"), sub = Drawer("Thread", "thread", in: top.id), other = Drawer("Hair"), now = Date(timeIntervalSinceReferenceDate: 800_000_000), day = 86400.0
        var stock = Stock(drawers: [top, sub, other])
        var thread = Thing("Cotton", in: sub.id), clip = Thing("Clip", in: other.id)
        thread.place = "Basket"
        thread.photo = UUID().uuidString + ".jpg"
        clip.place = "basket"
        thread.added = now
        clip.added = now - day
        stock.put(thread)
        stock.put(clip)
        let fresh = Stock.starter
        check(stock.likelyDrawer == sub.id && fresh.likelyDrawer == fresh.drawers[0].id, "A new item goes where the last one did")

        stock.renamePlace("basket", "  ")
        check(stock.thing(clip.id)?.place == "basket", "A place needs a name")
        stock.renamePlace("basket", "Basket ")
        check(stock.kept(at: "Basket").count == 2 && stock.used(\.place) == ["Basket"], "Two spellings join up")

        let before = stock
        stock.removeAll(top.id, now)
        check(stock.things.count == 1 && stock.drawers == [other] && stock.deleted.count == 1, "Deleted with its category")
        check(stock.photos.contains(thread.photo!), "Its photo is kept")
        let saved = try JSONDecoder().decode(Stock.self, from: JSONEncoder().encode(stock))
        check(saved == stock, "Deleted items are saved")
        let backup = try ArmoireBackup.read(JSONEncoder().encode(ArmoireBackup(stock: stock, photos: [thread.photo!: Data([1])])))
        check(backup.stock == stock && backup.photos.count == 1, "And backed up")
        check(try ArmoireBackup.read(JSONEncoder().encode(ArmoireBackup(stock: stock))).stock.deleted[0].thing.photo == nil, "A deleted item’s missing photo")
        stock.bringBack(thread.id)
        check(stock.pathName(sub.id) == "Sewing › Thread" && Set(stock.things) == Set(before.things) && stock.deleted.isEmpty, "Back with its categories")
        check(stock.drawer(sub.id)?.picture == "thread", "And their pictures")

        stock.delete([thread.id, clip.id], now)
        stock.remove(sub.id, movingTo: nil)
        stock.bringBack(clip.id)
        check(stock.things.map(\.id) == [clip.id] && stock.deleted.count == 1, "One at a time")
        stock.forget(now + 29 * day)
        check(stock.deleted.count == 1, "Kept for 30 days")
        stock.forget(now + 31 * day)
        check(stock.deleted.isEmpty, "Then cleared")

        let lines = Stock.lines("Blue thread\n\n • Buttons x12\n2x Red zip\r\n4x4 patch\nNeedles 4 ×3\n- Lace\n   ")
        check(lines.map(\.name) == ["Blue thread", "Buttons", "Red zip", "4x4 patch", "Needles 4", "Lace"], "One on each line: \(lines)")
        check(lines.map(\.count) == [1, 12, 2, 1, 3, 1], "How many of each: \(lines)")
        stock.put(Thing("Crème de rose", in: other.id))
        check(stock.named(" creme DE rose").count == 1 && stock.named("creme").isEmpty && stock.named(" ").isEmpty, "Already there")
    }

    static func useAndFinish() {
        let calendar = Calendar.current, start = calendar.date(from: DateComponents(year: 2026, month: 3, day: 1, hour: 20))!
        func later(_ days: Int) -> Date { calendar.date(byAdding: .day, value: days, to: start)! }
        var cream = Thing("Cream", in: UUID())
        cream.count = 2
        cream.lowAt = 1
        cream.expires = later(300)
        check(cream.usualDays == nil, "Nothing finished yet")
        cream.opened = start
        cream.finishOne(later(40))
        check(cream.count == 1 && cream.opened == nil && cream.expires != nil && cream.usualDays == 40, "One finished")
        cream.opened = later(40)
        cream.finishOne(later(100))
        check(cream.count == 0 && cream.expires == nil && cream.usualDays == 50 && cream.uses.count == 2, "The usual length")
        cream.finishOne(later(101))
        check(cream.usualDays == 50 && cream.uses.count == 3, "One that nobody noted opening")

        // Buying more after the last one has gone starts its dates again.
        cream.opened = start
        cream.expires = later(10)
        cream.bought(2)
        check(cream.useBy == nil && cream.count == 2, "The new ones aren’t past the old one’s date")
        cream.expires = later(10)
        cream.bought(1)
        check(cream.expires == later(10), "Dates stay while some is left")

        cream.count = 1
        check(cream.toBuy, "Low")
        cream.list(false)
        check(!cream.toBuy && cream.isLow, "Not this time")
        cream.list(true)
        check(cream.toBuy && !cream.wanted, "Back on")
        cream.list(false)
        cream.add(-1)
        check(cream.toBuy, "Asks again when the amount changes")
        cream.again = false
        check(!cream.toBuy && !cream.isLow, "Never again")
        cream.list(true)
        check(cream.toBuy && cream.wanted, "Unless it’s asked for")
        cream.list(false)
        check(!cream.toBuy && !cream.wanted, "Off again")

        check([0, 1, 13, 14, 50, 69, 70, 182].map(about) == ["less than a day", "1 day", "13 days", "about 2 weeks", "about 7 weeks", "about 10 weeks", "about 2 months", "about 6 months"], "Lengths in words")
    }

    static func barcodes() throws {
        check(Barcode.tidy("036000291452") == "0036000291452" && Barcode.tidy("0036000291452") == "0036000291452" && Barcode.tidy("00036000291452") == "0036000291452", "One product, one barcode")
        check(Barcode.tidy("01234565") == "0012345000065", "The short American kind")
        check(Barcode.tidy(" 4006381 333931\n") == "4006381333931" && Barcode.tidy("AB-12 ") == "AB-12" && Barcode.tidy("  ") == nil, "Spaces")
        check(Barcode.typed("4006381333931") == "4006381333931" && Barcode.typed("73513537") == "73513537" && Barcode.typed("036000291452") != nil, "Typed")
        check(Barcode.typed("4006381333932") == nil && Barcode.typed("400638133393") == nil && Barcode.typed("12") == nil && Barcode.typed("") == nil, "Typed wrongly")

        var stock = Stock.starter
        var thing = Thing("Cleanser", in: stock.drawers[1].id)
        thing.detail = "30 ml"
        thing.addCode("4006381333931")
        thing.addCode("4006381333931")
        check(thing.codes.count == 1, "Once each")
        stock.put(thing)
        check(stock.with("4006381333931").map(\.id) == [thing.id] && stock.with("0036000291452").isEmpty, "Finding by barcode")
        check(stock.search("4006381333931").count == 1 && stock.search("4006").isEmpty && stock.search("30").count == 1, "Search takes a whole barcode")
        let again = try JSONDecoder().decode(Stock.self, from: JSONEncoder().encode(stock))
        check(again == stock, "Barcodes are saved")
        let old = try JSONDecoder().decode(Stock.self, from: Data(contentsOf: URL(fileURLWithPath: "Tests/Saves/1.0.0.json")))
        check(old.things.allSatisfy(\.codes.isEmpty), "Older saves have none")
    }

    static func remindersAndTicks() {
        var calendar = Calendar.current
        calendar.timeZone = .current
        func day(_ month: Int, _ day: Int, _ hour: Int = 9) -> Date { calendar.date(from: DateComponents(year: 2027, month: month, day: day, hour: hour))! }
        let drawer = Drawer("Skin care")
        var stock = Stock(drawers: [drawer])
        func add(_ name: String, _ date: Date?, _ count: Double = 1) {
            var thing = Thing(name, in: drawer.id)
            thing.expires = date
            thing.count = count
            stock.put(thing)
        }
        add("Serum", day(3, 20))
        add("Balm", day(3, 20, 23))
        add("Gone", day(3, 20), 0)
        add("Pads", nil)
        var plan = stock.reminders(daysBefore: 7, minutes: 630, now: day(3, 1))
        check(plan.map(\.date) == [day(3, 13, 10) + 1800, day(3, 20, 10) + 1800] && plan.map(\.last) == [false, true], "Ahead and on the day: \(plan)")
        check(plan[0].title == "2 things to use soon" && plan[0].body == "Balm, Serum" && plan[1].title == "2 things to use today", "One for each day: \(plan)")
        plan = stock.reminders(daysBefore: 7, minutes: 630, now: day(3, 15))
        check(plan.count == 1 && plan[0].last, "Only what’s still to come")
        check(stock.reminders(daysBefore: 7, minutes: 630, now: day(3, 20, 11)).isEmpty, "Nothing after the day")
        add("Toner", day(3, 27))
        plan = stock.reminders(daysBefore: 7, minutes: 630, now: day(3, 1))
        check(plan.count == 4 && Set(plan.map(\.id)).count == 4, "Two kinds on one day stay apart")
        check(plan.contains { $0.title == "Use Toner soon" } && plan.last?.title == "Use Toner today", "One by name")
        add("Mist", day(3, 20))
        add("Oil", day(3, 20))
        add("Mask", day(3, 20))
        check(stock.reminders(daysBefore: 7, minutes: 0, now: day(3, 1))[0].body == "Balm, Mask, Mist and 2 more", "A long list is cut short")
        for n in 1...60 { add("Item \(n)", calendar.date(byAdding: .day, value: n, to: day(4, 1))) }
        plan = stock.reminders(daysBefore: 3, minutes: 600, now: day(3, 1))
        check(plan.count == 50 && plan == plan.sorted { $0.date < $1.date || ($0.date == $1.date && $0.id < $1.id) }, "The nearest ones, within the phone’s limit")

        // Ticking something off, and changing your mind.
        var cream = Thing("Cream", in: drawer.id)
        cream.count = 0
        cream.lowAt = 1
        cream.expires = day(1, 5)
        let before = cream, number = cream.suggested
        cream.bought(number)
        check(cream.count == 2 && !cream.toBuy && cream.expires == nil, "Ticked")
        cream.notes = "New label"
        cream.unbought(number, before)
        check(cream.count == 0 && cream.toBuy && cream.expires == day(1, 5) && cream.notes == "New label", "Unticked, and later notes stay")
        cream.lowAt = nil
        cream.wanted = true
        let wanted = cream
        cream.bought(1)
        cream.unbought(1, wanted)
        check(cream.wanted && cream.count == 0, "Back on the list by hand")
    }

    static func amounts() {
        check(Amount.label(1, "bottle") == "1 bottle" && Amount.label(2, "box") == "2 boxes" && Amount.label(0, "ball") == "0 balls", "Plurals")
        check(Amount.label(250, "ml") == "250 ml" && Amount.label(1.5, "") == "1.5" && Amount.label(2, "scissors") == "2 scissors", "Left alone")
        check(Amount.read("2,5") == 2.5 && Amount.read(" 3 ") == 3 && Amount.read("") == 0, "Typed amounts")
        check(Amount.read("-1") == nil && Amount.read("1e9") == nil && Amount.read("1.2.3") == nil && Amount.read("nan") == nil, "Not amounts")
    }

    static func saves() throws {
        var stock = Stock.starter
        var thing = Thing("Rose toner", in: stock.drawers[1].id)
        thing.photo = UUID().uuidString + ".jpg"
        thing.lowAt = 1
        thing.expires = .now
        stock.put(thing)
        let again = try JSONDecoder().decode(Stock.self, from: JSONEncoder().encode(stock))
        check(again == stock, "Kept between launches")

        // The first version’s save has to open in every later one.
        let old = try JSONDecoder().decode(Stock.self, from: Data(contentsOf: URL(fileURLWithPath: "Tests/Saves/1.0.0.json")))
        check(old.drawers.count == 2 && old.things.count == 2 && old.pathName(old.things[0].drawer) == "Skin care › Serums", "1.0.0 save")
        check(old.things[0].lowAt == 1 && old.things[0].count == 1.5 && old.things[1].count == 1 && old.things[1].unit == "", "1.0.0 values, and usual ones for what’s missing")
        check(old.deleted.isEmpty && old.things[0].uses.isEmpty && old.things[0].again == nil, "Newer parts start empty")

        let full = try ArmoireBackup.read(JSONEncoder().encode(ArmoireBackup(stock: stock, photos: [thing.photo!: Data([1]), "../bad.jpg": Data([2])])))
        check(full.photos.count == 1 && full.stock == stock, "Backup, without a name that leads elsewhere")
        let bare = try ArmoireBackup.read(JSONEncoder().encode(ArmoireBackup(stock: stock)))
        check(bare.stock.things[0].photo == nil, "A photo that isn’t there")
        check((try? ArmoireBackup.read(Data("{}".utf8))) == nil && (try? ArmoireBackup.read(Data(#"{"stock":{}}"#.utf8))) == nil, "Other files are refused")
    }

    static func colours() {
        var look = AppLook()
        for theme in AppLook.Theme.allCases {
            look.theme = theme
            look.custom = 0x00FF00
            for (text, back) in [(0x4A2C22, 0xFFFAF3), (0x7D6257, 0xFFFAF3), (0xA94058, 0xFFFFFF), (0xA94058, 0xFBE6E4), (0xFFFFFF, 0xA94058), (0xFBEFE8, 0x1E1512), (0xCDB3A6, 0x2C201C), (0xFF9DAE, 0x2C201C), (0xFF9DAE, 0x46302D)] {
                check(Shade(look.tint(text)).contrast(Shade(look.tint(back))) >= 4.5, "\(theme) \(String(text, radix: 16)) on \(String(back, radix: 16)): \(Shade(look.tint(text)).contrast(Shade(look.tint(back))))")
            }
        }
    }
}
