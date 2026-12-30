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
    /// One that was used up.
    struct Use: Codable, Hashable {
        var opened: Date?
        var finished: Date
    }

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
    /// The ones used up so far.
    var uses: [Use] = []
    /// Whether to buy it again. Nothing means not sure.
    var again: Bool?
    /// Taken off the shopping list while there were this many. It comes back when the amount changes.
    var skippedAt: Double?
    /// The barcodes on it. A new design or size can have another one.
    var codes: [String] = []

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
        uses = try box.decodeIfPresent([Use].self, forKey: .uses) ?? []
        again = try box.decodeIfPresent(Bool.self, forKey: .again)
        skippedAt = try box.decodeIfPresent(Double.self, forKey: .skippedAt)
        codes = try box.decodeIfPresent([String].self, forKey: .codes) ?? []
    }

    var level: Level {
        if count <= 0 { return .out }
        if let lowAt, count <= lowAt { return .low }
        return .fine
    }
    /// At or under the number chosen for it. Something you won’t buy again doesn’t ask for more.
    var isLow: Bool { lowAt != nil && level != .fine && again != false }
    /// It ran low, or was put on the list by hand.
    var toBuy: Bool { wanted || (isLow && skippedAt != count) }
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

    mutating func addCode(_ code: String) {
        if !codes.contains(code) { codes.append(code) }
    }
    mutating func add(_ change: Double) {
        count = max(0, count + change)
        skippedAt = nil
    }
    /// The open one is used up. The next one isn’t open yet.
    mutating func finishOne(_ now: Date = .now) {
        uses.append(Use(opened: opened, finished: now))
        add(-1)
        opened = nil
        if count == 0 { expires = nil }
    }
    mutating func bought(_ number: Double) {
        if count == 0 {
            // The dates were for the old one.
            opened = nil
            expires = nil
        }
        add(number)
        wanted = false
    }
    /// Undoes `bought`, using what it was like before. Anything else changed since then stays.
    mutating func unbought(_ number: Double, _ before: Thing) {
        add(-number)
        wanted = before.wanted
        skippedAt = before.skippedAt
        opened = opened ?? before.opened
        expires = expires ?? before.expires
    }
    /// Puts it on the shopping list or takes it off, even if it ran low.
    mutating func list(_ on: Bool) {
        skippedAt = nil
        if !on { wanted = false }
        if on && !toBuy { wanted = true }
        if !on && toBuy { skippedAt = count }
    }
    /// The usual number of days from opening one to finishing it.
    var usualDays: Int? {
        let calendar = Calendar.current
        let days = uses.compactMap { use in
            use.opened.flatMap { calendar.dateComponents([.day], from: calendar.startOfDay(for: $0), to: calendar.startOfDay(for: use.finished)).day }
        }.filter { $0 >= 0 }
        return days.isEmpty ? nil : Int((Double(days.reduce(0, +)) / Double(days.count)).rounded())
    }
    /// How many to suggest buying: enough to stop running low.
    var suggested: Double {
        guard let lowAt else { return 1 }
        return max(1, (lowAt - count).rounded(.down) + 1)
    }
}

/// The same product always gives the same text, whichever way its barcode was read.
enum Barcode {
    static func tidy(_ text: String) -> String? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = text.filter { $0 != " " && $0 != "-" }
        guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return text.isEmpty ? nil : text }
        // American ones have 12 digits, which is the 13-digit kind without its first 0.
        if digits.count == 12 { return "0" + digits }
        if digits.count == 14, digits.first == "0" { return String(digits.dropFirst()) }
        if let long = expanded(digits) { return "0" + long }
        return digits
    }
    /// Typed by hand, so its last digit has to agree with the others.
    static func typed(_ text: String) -> String? {
        guard let code = tidy(text), code.count >= 4 else { return nil }
        guard code.allSatisfy({ $0.isASCII && $0.isNumber }) else { return code }
        return [8, 13, 14].contains(code.count) && adds(code) ? code : nil
    }
    static func adds(_ digits: String) -> Bool {
        let sum = digits.reversed().enumerated().reduce(0) { $0 + ($1.element.wholeNumberValue ?? 0) * ($1.offset % 2 == 0 ? 1 : 3) }
        return sum % 10 == 0
    }
    /// The short American kind leaves out zeros. This puts them back.
    private static func expanded(_ short: String) -> String? {
        let d = short.map(String.init)
        guard d.count == 8, d[0] == "0" || d[0] == "1" else { return nil }
        let middle = switch d[6] {
        case "0", "1", "2": d[1] + d[2] + d[6] + "0000" + d[3] + d[4] + d[5]
        case "3": d[1] + d[2] + d[3] + "00000" + d[4] + d[5]
        case "4": d[1] + d[2] + d[3] + d[4] + "00000" + d[5]
        default: d[1] + d[2] + d[3] + d[4] + d[5] + "0000" + d[6]
        }
        let long = d[0] + middle + d[7]
        return adds(long) ? long : nil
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

/// A length of time in words, such as “about 7 weeks”.
func about(days: Int) -> String {
    if days < 1 { return "less than a day" }
    if days < 14 { return counted(days, "day") }
    if days < 70 { return "about " + counted(Int((Double(days) / 7).rounded()), "week") }
    return "about " + counted(Int((Double(days) / 30.4).rounded()), "month")
}

enum Order: String, CaseIterable { case name = "Name", newest = "Newest first", fewest = "Fewest left" }

/// Something ticked off the shopping list, kept on the page so that it can be changed or put back.
struct Purchase: Identifiable, Equatable {
    var before: Thing
    var number: Double
    var id: UUID { before.id }
}

/// One notification, for everything that shares its day.
struct Reminder: Hashable, Identifiable {
    var date: Date
    var title: String
    var body: String
    /// It’s the day itself, not some days before.
    var last: Bool
    var id: String { "\(last ? "today" : "soon") \(Int(date.timeIntervalSinceReferenceDate))" }
}

/// A deleted item, kept for a while in case it’s wanted back.
struct Deleted: Codable, Hashable, Identifiable {
    static let days = 30
    var thing: Thing
    var on: Date
    /// The categories it was in, from the outermost, so that they can come back too.
    var path: [Drawer]
    var id: UUID { thing.id }
}

struct Stock: Codable, Equatable {
    var drawers: [Drawer] = []
    var things: [Thing] = []
    var deleted: [Deleted] = []

    init(drawers: [Drawer] = [], things: [Thing] = []) {
        self.drawers = drawers
        self.things = things
    }
    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        drawers = try box.decode([Drawer].self, forKey: .drawers)
        things = try box.decode([Thing].self, forKey: .things)
        deleted = try box.decodeIfPresent([Deleted].self, forKey: .deleted) ?? []
    }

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
    var low: [Thing] { Stock.sorted(things.filter(\.isLow), .fewest) }
    func useSoon(_ now: Date = .now) -> [Thing] {
        things.filter { $0.useSoon(now) }.sorted { ($0.useBy ?? now, $0.name) < ($1.useBy ?? now, $1.name) }
    }
    /// Every word has to be somewhere in the item, its category or where it’s kept.
    func search(_ text: String) -> [Thing] {
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return things }
        return things.filter { thing in
            let all = [thing.name, thing.brand, thing.detail, thing.place, thing.notes, pathName(thing.drawer)].joined(separator: " ")
            // Only a whole barcode counts, or “30 ml” would find any that has a 30 in it.
            return words.allSatisfy { word in
                all.range(of: word, options: [.caseInsensitive, .diacriticInsensitive]) != nil || Barcode.tidy(word).map(thing.codes.contains) == true
            }
        }
    }
    /// What has been typed before, most used first.
    func used(_ field: KeyPath<Thing, String>) -> [String] {
        let all = Dictionary(grouping: things.map { $0[keyPath: field] }.filter { !$0.isEmpty }) { $0 }
        return all.sorted { ($1.value.count, $0.key) < ($0.value.count, $1.key) }.map(\.key)
    }
    /// What to be reminded of: some days before each date, and on the day. The phone keeps 64 at most.
    func reminders(daysBefore days: Int, minutes: Int, now: Date = .now, calendar: Calendar = .current) -> [Reminder] {
        var groups: [Date: [Bool: [Thing]]] = [:]
        for thing in things where thing.count > 0 {
            guard let useBy = thing.useBy else { continue }
            for last in [false, true] {
                guard let day = calendar.date(byAdding: .day, value: last ? 0 : -days, to: calendar.startOfDay(for: useBy)),
                      let date = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day), date > now else { continue }
                groups[date, default: [:]][last, default: []].append(thing)
            }
        }
        let all = groups.flatMap { date, kinds in
            kinds.map { last, things in
                let names = Stock.sorted(things, .name).map(\.name)
                guard names.count > 1 else {
                    let day = things[0].useBy!.formatted(.dateTime.day().month(.wide))
                    return Reminder(date: date, title: last ? "Use \(names[0]) today" : "Use \(names[0]) soon", body: last ? "It’s best used by today." : "It’s best used by \(day).", last: last)
                }
                let rest = names.count - 3
                return Reminder(date: date, title: last ? "\(names.count) things to use today" : "\(names.count) things to use soon",
                                body: names.prefix(3).joined(separator: ", ") + (rest > 0 ? " and \(rest) more" : ""), last: last)
            }
        }
        return Array(all.sorted { ($0.date, $0.id) < ($1.date, $1.id) }.prefix(50))
    }
    func with(_ code: String) -> [Thing] { Stock.sorted(things.filter { $0.codes.contains(code) }, .name) }
    func kept(at place: String) -> [Thing] { things.filter { $0.place == place } }
    /// Items with this name already, however it’s typed.
    func named(_ name: String) -> [Thing] {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return [] }
        return things.filter { $0.name.compare(name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }
    }
    /// Where a new item probably goes: the same category as the last one added.
    var likelyDrawer: UUID? { things.max { $0.added < $1.added }?.drawer ?? children(nil).first?.id }
    /// Every photo that may still be needed.
    var photos: Set<String> { Set((things + deleted.map(\.thing)).compactMap(\.photo)) }

    /// Reads a list with one item on each line. “x3” after a name, or “3x” before it, means three of them.
    static func lines(_ text: String) -> [(name: String, count: Double)] {
        text.split(whereSeparator: \.isNewline).compactMap { line in
            var name = line.trimmingCharacters(in: .whitespaces), count = 1.0
            for mark in ["•", "- ", "– ", "* "] where name.hasPrefix(mark) { name = String(name.dropFirst(mark.count)).trimmingCharacters(in: .whitespaces) }
            if let match = name.wholeMatch(of: #/(.+?)\s+[xX×]([0-9]{1,4})/#), let number = Double(match.2) {
                (name, count) = (String(match.1), number)
            } else if let match = name.wholeMatch(of: #/([0-9]{1,4})[xX×]\s+(.+)/#), let number = Double(match.1) {
                (name, count) = (String(match.2), number)
            }
            return name.isEmpty ? nil : (name, count)
        }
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
    mutating func removeAll(_ id: UUID, _ now: Date = .now) {
        let ids = Set(family(id).map(\.id))
        delete(Set(inside(id).map(\.id)), now)
        drawers.removeAll { ids.contains($0.id) }
    }
    /// Deleted items can be brought back until `forget` clears them.
    mutating func delete(_ ids: Set<UUID>, _ now: Date = .now) {
        deleted.removeAll { ids.contains($0.id) }
        deleted += things.filter { ids.contains($0.id) }.map { Deleted(thing: $0, on: now, path: path($0.drawer)) }
        things.removeAll { ids.contains($0.id) }
    }
    /// Brings an item back, with its category if that has gone too.
    mutating func bringBack(_ id: UUID) {
        guard let old = deleted.first(where: { $0.id == id }) else { return }
        deleted.removeAll { $0.id == id }
        guard thing(id) == nil else { return }
        for drawer in old.path where self.drawer(drawer.id) == nil { drawers.append(drawer) }
        things.append(old.thing)
        repair()
    }
    /// Clears what was deleted too long ago.
    mutating func forget(_ now: Date = .now) {
        guard let limit = Calendar.current.date(byAdding: .day, value: -Deleted.days, to: now) else { return }
        deleted.removeAll { $0.on < limit }
    }
    /// Renames a place on everything kept there. A name already in use joins the two.
    mutating func renamePlace(_ old: String, _ new: String) {
        let new = new.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !new.isEmpty else { return }
        for i in things.indices where things[i].place == old { things[i].place = new }
    }
    /// Puts right anything that points nowhere, so that no item can be hidden.
    mutating func repair() {
        var seen = Set<UUID>()
        drawers = drawers.filter { seen.insert($0.id).inserted }
        let known = seen
        seen = []
        things = things.filter { seen.insert($0.id).inserted }
        seen = []
        deleted = deleted.filter { seen.insert($0.id).inserted }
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
        for i in backup.stock.deleted.indices {
            if let photo = backup.stock.deleted[i].thing.photo, backup.photos[photo] == nil { backup.stock.deleted[i].thing.photo = nil }
        }
        return backup
    }
}
