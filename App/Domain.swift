import Foundation

/// A category. One with a parent is a subcategory, to any depth.
struct Drawer: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var picture = "box"
    var parent: UUID?

    init(id: UUID = UUID(), _ name: String, _ picture: String = "box", in parent: UUID? = nil) {
        self.id = id
        self.name = name
        self.picture = picture
        self.parent = parent
    }
    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        id = try box.decode(UUID.self, forKey: .id)
        name = try box.decode(String.self, forKey: .name)
        picture = try box.decodeIfPresent(String.self, forKey: .picture) ?? "box"
        parent = try box.decodeIfPresent(UUID.self, forKey: .parent)
    }
}

/// Something kept in a category.
struct Thing: Codable, Identifiable, Hashable {
    enum Level { case fine, low, out }

    var id = UUID()
    var name = ""
    var brand = ""
    /// The size, shade or colour.
    var detail = ""
    var drawer: UUID
    var count = 1.0
    /// One of them, such as “bottle”.
    var unit = ""
    /// Running low at this many or fewer. Nothing means don’t say so.
    var lowAt: Double?
    /// On the shopping list even if there is plenty.
    var wanted = false
    var place = ""
    var notes = ""
    var photo: String?
    var opened: Date?
    /// Months it lasts after opening.
    var lasts: Int?
    var expires: Date?
    var added = Date.now

    init(_ name: String = "", in drawer: UUID) {
        self.name = name
        self.drawer = drawer
    }
    /// Anything missing gets its usual value, so a save from another version still opens.
    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        func text(_ key: CodingKeys) throws -> String { try box.decodeIfPresent(String.self, forKey: key) ?? "" }
        id = try box.decode(UUID.self, forKey: .id)
        name = try box.decode(String.self, forKey: .name)
        drawer = try box.decode(UUID.self, forKey: .drawer)
        brand = try text(.brand)
        detail = try text(.detail)
        count = max(0, try box.decodeIfPresent(Double.self, forKey: .count) ?? 1)
        unit = try text(.unit)
        lowAt = try box.decodeIfPresent(Double.self, forKey: .lowAt)
        wanted = try box.decodeIfPresent(Bool.self, forKey: .wanted) ?? false
        place = try text(.place)
        notes = try text(.notes)
        photo = try box.decodeIfPresent(String.self, forKey: .photo)
        opened = try box.decodeIfPresent(Date.self, forKey: .opened)
        lasts = try box.decodeIfPresent(Int.self, forKey: .lasts)
        expires = try box.decodeIfPresent(Date.self, forKey: .expires)
        added = try box.decodeIfPresent(Date.self, forKey: .added) ?? .distantPast
    }

    var level: Level {
        if count <= 0 { return .out }
        if let lowAt, count <= lowAt { return .low }
        return .fine
    }
    /// It ran low, or was put on the list by hand.
    var toBuy: Bool { wanted || (lowAt != nil && level != .fine) }
    /// The earlier of the printed date and the date it goes off after opening.
    var useBy: Date? {
        var dates: [Date] = []
        if let expires { dates.append(expires) }
        if let opened, let lasts, let date = Calendar.current.date(byAdding: .month, value: lasts, to: opened) { dates.append(date) }
        return dates.min()
    }
    func daysLeft(_ now: Date = .now) -> Int? {
        guard let useBy else { return nil }
        let calendar = Calendar.current
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: useBy)).day
    }
    /// Past its date, or within a month of it, with some left.
    func useSoon(_ now: Date = .now) -> Bool {
        guard count > 0, let days = daysLeft(now) else { return false }
        return days <= 30
    }
    var amount: String { Amount.label(count, unit) }
    var subtitle: String { [brand, detail].filter { !$0.isEmpty }.joined(separator: " · ") }

    mutating func add(_ change: Double) { count = max(0, count + change) }
    /// The open one is used up. The next one isn’t open yet.
    mutating func finishOne() {
        add(-1)
        opened = nil
    }
    mutating func bought(_ number: Double) {
        add(number)
        wanted = false
    }
    /// How many to suggest buying: enough to stop running low.
    var suggested: Double {
        guard let lowAt else { return 1 }
        return max(1, (lowAt - count).rounded(.down) + 1)
    }
}

enum Amount {
    static let units = ["bottle", "tube", "jar", "tin", "pack", "box", "piece", "pair", "ball", "skein", "spool", "metre", "g", "ml"]

    static func number(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never)) }
    static func label(_ value: Double, _ unit: String) -> String {
        unit.isEmpty ? number(value) : number(value) + " " + name(unit, value)
    }
    static func name(_ unit: String, _ value: Double) -> String {
        // Short ones such as ml and cm stay as they are.
        guard value != 1, unit.count > 2, let last = unit.last, last.isLetter, last != "s" else { return unit }
        if ["x", "ch", "sh"].contains(where: unit.hasSuffix) { return unit + "es" }
        return unit + "s"
    }
    /// Reads what was typed, with a point or a comma. Nothing if it isn’t an amount.
    static func read(_ text: String) -> Double? {
        let plain = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        if plain.isEmpty { return 0 }
        guard plain.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }), let value = Double(plain), value <= 1_000_000 else { return nil }
        return value
    }
}

func counted(_ number: Int, _ word: String, _ words: String? = nil) -> String {
    "\(number) " + (number == 1 ? word : words ?? word + "s")
}

enum Order: String, CaseIterable { case name = "Name", newest = "Newest first", fewest = "Fewest left" }

struct Stock: Codable, Equatable {
    var drawers: [Drawer] = []
    var things: [Thing] = []

    // MARK: Looking

    func drawer(_ id: UUID?) -> Drawer? { drawers.first { $0.id == id } }
    func thing(_ id: UUID) -> Thing? { things.first { $0.id == id } }
    func children(_ parent: UUID?) -> [Drawer] { drawers.filter { $0.parent == parent } }
    /// This category and everything under it, in the order shown.
    func family(_ id: UUID) -> [Drawer] {
        guard let top = drawer(id) else { return [] }
        return [top] + children(id).flatMap { family($0.id) }
    }
    /// The categories from the outermost to this one.
    func path(_ id: UUID?) -> [Drawer] {
        var path: [Drawer] = [], next = drawer(id)
        while let here = next, !path.contains(here) {
            path.insert(here, at: 0)
            next = drawer(here.parent)
        }
        return path
    }
    func pathName(_ id: UUID?) -> String { path(id).map(\.name).joined(separator: " › ") }
    /// Every category with how deep it is, for choosing from a list.
    func outline(_ parent: UUID? = nil, depth: Int = 0) -> [(drawer: Drawer, depth: Int)] {
        children(parent).flatMap { [($0, depth)] + outline($0.id, depth: depth + 1) }
    }
    func things(in id: UUID) -> [Thing] { things.filter { $0.drawer == id } }
    func inside(_ id: UUID) -> [Thing] {
        let ids = Set(family(id).map(\.id))
        return things.filter { ids.contains($0.drawer) }
    }
    var toBuy: [Thing] { Stock.sorted(things.filter(\.toBuy), .name) }
    var low: [Thing] { Stock.sorted(things.filter { $0.lowAt != nil && $0.level != .fine }, .fewest) }
    func useSoon(_ now: Date = .now) -> [Thing] {
        things.filter { $0.useSoon(now) }.sorted { ($0.useBy ?? now, $0.name) < ($1.useBy ?? now, $1.name) }
    }
    /// Every word has to be somewhere in the item, its category or where it’s kept.
    func search(_ text: String) -> [Thing] {
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return things }
        return things.filter { thing in
            let all = [thing.name, thing.brand, thing.detail, thing.place, thing.notes, pathName(thing.drawer)].joined(separator: " ")
            return words.allSatisfy { all.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        }
    }
    /// What has been typed before, most used first.
    func used(_ field: KeyPath<Thing, String>) -> [String] {
        let all = Dictionary(grouping: things.map { $0[keyPath: field] }.filter { !$0.isEmpty }) { $0 }
        return all.sorted { ($1.value.count, $0.key) < ($0.value.count, $1.key) }.map(\.key)
    }
    static func sorted(_ things: [Thing], _ order: Order) -> [Thing] {
        func byName(_ a: Thing, _ b: Thing) -> Bool {
            let result = a.name.localizedStandardCompare(b.name)
            return result == .orderedSame ? a.id.uuidString < b.id.uuidString : result == .orderedAscending
        }
        return things.sorted { a, b in
            switch order {
            case .newest where a.added != b.added: return a.added > b.added
            case .fewest where a.count != b.count: return a.count < b.count
            default: return byName(a, b)
            }
        }
    }

    // MARK: Changing

    mutating func put(_ thing: Thing) {
        if let i = things.firstIndex(where: { $0.id == thing.id }) { things[i] = thing } else { things.append(thing) }
    }
    mutating func change(_ id: UUID, _ work: (inout Thing) -> Void) {
        if let i = things.firstIndex(where: { $0.id == id }) { work(&things[i]) }
    }
    mutating func put(_ drawer: Drawer) {
        guard canMove(drawer.id, to: drawer.parent) else { return }
        if let i = drawers.firstIndex(where: { $0.id == drawer.id }) { drawers[i] = drawer } else { drawers.append(drawer) }
    }
    /// A category can’t go inside itself or something it holds.
    func canMove(_ id: UUID, to parent: UUID?) -> Bool {
        guard let parent else { return true }
        return parent != id && !path(parent).contains { $0.id == id }
    }
    /// Puts the categories that share a parent in a new order.
    mutating func arrange(_ parent: UUID?, _ order: [UUID]) {
        let places = drawers.indices.filter { drawers[$0].parent == parent }
        let sorted = order.compactMap { id in drawers.first { $0.id == id && $0.parent == parent } }
        guard sorted.count == places.count, Set(order).count == order.count else { return }
        for (place, drawer) in zip(places, sorted) { drawers[place] = drawer }
    }
    /// Removes a category. What it holds moves up one level.
    /// Items in an outermost category have nowhere to go, so those need another category or `removeAll`.
    mutating func remove(_ id: UUID, movingTo target: UUID?) {
        guard let old = drawer(id), target != id else { return }
        let held = things(in: id)
        guard held.isEmpty || drawer(target) != nil else { return }
        for i in things.indices where things[i].drawer == id { things[i].drawer = target! }
        for i in drawers.indices where drawers[i].parent == id { drawers[i].parent = old.parent }
        drawers.removeAll { $0.id == id }
    }
    mutating func removeAll(_ id: UUID) {
        let ids = Set(family(id).map(\.id))
        things.removeAll { ids.contains($0.drawer) }
        drawers.removeAll { ids.contains($0.id) }
    }
    /// Puts right anything that points nowhere, so that no item can be hidden.
    mutating func repair() {
        var seen = Set<UUID>()
        drawers = drawers.filter { seen.insert($0.id).inserted }
        let known = seen
        seen = []
        things = things.filter { seen.insert($0.id).inserted }
        for i in drawers.indices {
            if let parent = drawers[i].parent, !known.contains(parent) { drawers[i].parent = nil }
        }
        for i in drawers.indices {
            // Follow the parents up. Coming back here means a loop.
            var next = drawers[i].parent, steps = 0
            while let id = next, steps <= drawers.count {
                if id == drawers[i].id {
                    drawers[i].parent = nil
                    break
                }
                next = drawer(id)?.parent
                steps += 1
            }
        }
        let lost = things.indices.filter { !known.contains(things[$0].drawer) }
        guard !lost.isEmpty else { return }
        let found = Drawer("Unsorted", "basket")
        drawers.append(found)
        for i in lost { things[i].drawer = found.id }
    }

    // MARK: Starting

    static var starter: Stock {
        var stock = Stock()
        func add(_ name: String, _ picture: String, _ inside: [(String, String)]) {
            let top = Drawer(name, picture)
            stock.drawers.append(top)
            stock.drawers += inside.map { Drawer($0.0, $0.1, in: top.id) }
        }
        add("Skin care", "skincare", [("Cleansers", "cleanser"), ("Serums", "skincare"), ("Moisturisers", "cream"), ("Masks", "mask"), ("Sunscreen", "sun")])
        add("Makeup", "makeup", [("Face", "makeup"), ("Eyes", "eyes"), ("Lips", "lips"), ("Nails", "nails"), ("Brushes", "brushes")])
        add("Hair", "hair", [("Shampoo & conditioner", "shampoo"), ("Styling", "styling"), ("Accessories", "bow")])
        add("Sewing", "sewing", [("Fabric", "fabric"), ("Thread", "thread"), ("Buttons & zips", "buttons"), ("Pins & tools", "pins"), ("Patterns", "pattern")])
        add("Knitting", "knitting", [("Yarn", "yarn"), ("Needles", "needles"), ("Crochet hooks", "hook")])
        return stock
    }
}

/// One file with everything, pictures included.
struct ArmoireBackup: Codable {
    var stock: Stock
    var photos: [String: Data] = [:]

    /// Photo names come from a file that could be from anywhere, so only the app’s own kind is used.
    static func isPhotoName(_ name: String) -> Bool {
        name.hasSuffix(".jpg") && UUID(uuidString: String(name.dropLast(4))) != nil
    }
    static func read(_ data: Data) throws -> ArmoireBackup {
        var backup = try JSONDecoder().decode(ArmoireBackup.self, from: data)
        backup.stock.repair()
        backup.photos = backup.photos.filter { isPhotoName($0.key) }
        for i in backup.stock.things.indices {
            if let photo = backup.stock.things[i].photo, backup.photos[photo] == nil { backup.stock.things[i].photo = nil }
        }
        return backup
    }
}
