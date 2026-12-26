import Foundation

@main enum LogicTests {
    static func check(_ ok: Bool, _ what: String) { precondition(ok, what) }
    static func main() throws {
        BackupTests.run()
        try categories()
        items()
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
