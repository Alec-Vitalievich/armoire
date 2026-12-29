import SwiftUI

enum Place: Hashable {
    case drawer(UUID), thing(UUID), low, useSoon, spots, spot(String)
}
enum Page: Hashable { case home, all, shopping }

@MainActor @Observable final class Cupboard {
    var stock = Stock() { didSet { if stock != oldValue { persist() } } }
    var today = Date.now
    var page = Page.home
    var errorText: String?
    /// A page that Home should open, such as after tapping a reminder.
    var opening: Place?
    /// Ticked off the shopping list lately. The amounts are in the stock already.
    private(set) var purchases: [Purchase] = []
    /// Still to buy, without what has just been ticked.
    var toBuy: [Thing] {
        let ticked = Set(purchases.map(\.id))
        return stock.toBuy.filter { !ticked.contains($0.id) }
    }
    let file: URL
    let photos: PhotoBox
    private var writable = true

    /// There is something to lose, and it could be read.
    var worthBackingUp: Bool { writable && !stock.things.isEmpty }

    init() {
        var name = "Armoire"
        #if DEBUG
        let testing = CommandLine.arguments.contains("-UITest")
        if testing { name = "UITest" }
        #endif
        let folder = URL.applicationSupportDirectory
        file = folder.appending(path: name + ".json")
        photos = PhotoBox(folder: folder.appending(path: name + " photos", directoryHint: .isDirectory))
        Reminders.shared.listen { [weak self] in
            self?.page = .home
            self?.opening = .useSoon
        }
        AutoBackup.shared.use(.init(title: "Armoire backup") { [weak self] in
            guard let self, self.writable else { throw CocoaError(.fileReadCorruptFile) }
            return self.backup()
        })
        do {
            try FileManager.default.createDirectory(at: photos.folder, withIntermediateDirectories: true)
            #if DEBUG
            if testing && CommandLine.arguments.contains("-Fresh") {
                UserDefaults.standard.removeObject(forKey: Appearance.setting)
                UserDefaults.standard.removeObject(forKey: "order")
                for key in [Reminders.on, Reminders.days, Reminders.minutes] { UserDefaults.standard.removeObject(forKey: key) }
                LookStore.shared.look = AppLook()
                stock = .starter
                persist()
                if CommandLine.arguments.contains("-Sample") {
                    stock = Self.sample
                    persist()
                }
                return
            }
            #endif
            if FileManager.default.fileExists(atPath: file.path) {
                var saved = try JSONDecoder().decode(Stock.self, from: Data(contentsOf: file))
                saved.repair()
                let before = saved
                saved.forget()
                stock = saved
                if saved != before { persist() }
                photos.tidy(keeping: stock.photos)
            } else {
                stock = .starter
            }
        } catch {
            writable = false
            errorText = "Couldn’t read your saved items. Saving is turned off to protect the file. If you have a backup, import it in Settings. \(error.localizedDescription)"
        }
    }

    func tick(_ thing: Thing) {
        let number = thing.suggested
        purchases.append(Purchase(before: thing, number: number))
        stock.change(thing.id) { $0.bought(number) }
    }
    func untick(_ purchase: Purchase) {
        purchases.removeAll { $0.id == purchase.id }
        stock.change(purchase.id) { $0.unbought(purchase.number, purchase.before) }
    }
    /// Bought more or fewer than suggested.
    func change(_ purchase: Purchase, by change: Double) {
        guard let i = purchases.firstIndex(where: { $0.id == purchase.id }), purchases[i].number + change >= 1 else { return }
        purchases[i].number += change
        stock.change(purchase.id) { $0.add(change) }
    }
    func clearPurchases() { purchases = [] }

    private func persist() {
        guard writable else { return }
        do {
            try JSONEncoder().encode(stock).write(to: file, options: [.atomic, .completeFileProtectionUnlessOpen])
        } catch {
            errorText = "Couldn’t save to this device. \(error.localizedDescription)"
        }
    }
    /// Takes a snapshot now. The work it returns reads the photos and can run in the background.
    func backup() -> @Sendable () throws -> Data {
        let stock = stock, folder = photos.folder
        return {
            var backup = ArmoireBackup(stock: stock)
            for name in stock.photos {
                backup.photos[name] = try? Data(contentsOf: folder.appending(path: name))
            }
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            return try encoder.encode(backup)
        }
    }
    func restore(_ backup: ArmoireBackup) throws {
        for (name, data) in backup.photos { try photos.write(data, name) }
        if !writable {
            // Keep the file that couldn’t be read, and start a new one from the backup.
            if FileManager.default.fileExists(atPath: file.path) {
                let kept = "Armoire unreadable \(Int(Date.now.timeIntervalSince1970)).json"
                try FileManager.default.moveItem(at: file, to: URL.applicationSupportDirectory.appending(path: kept))
            }
            writable = true
        }
        stock = backup.stock
        purchases = []
        persist()
    }

    #if DEBUG
    /// Made-up items for the interface tests.
    static var sample: Stock {
        var stock = Stock.starter
        func add(_ drawer: String, _ name: String, _ brand: String, _ detail: String, _ count: Double, _ unit: String, low: Double? = nil, place: String = "", opened: Int? = nil, lasts: Int? = nil) {
            var thing = Thing(name, in: stock.drawers.first { $0.name == drawer }!.id)
            thing.brand = brand
            thing.detail = detail
            thing.count = count
            thing.unit = unit
            thing.lowAt = low
            thing.place = place
            thing.opened = opened.map { Calendar.current.date(byAdding: .day, value: -$0, to: .now)! }
            thing.lasts = lasts
            stock.put(thing)
        }
        add("Cleansers", "Milky cleanser", "Maison Rose", "200 ml", 2, "bottle", low: 1, place: "Bathroom shelf")
        add("Cleansers", "Cleansing balm", "Petit Jardin", "90 g", 1, "jar", low: 1, place: "Bathroom shelf")
        add("Serums", "Vitamin C drops", "Petit Jardin", "30 ml", 1, "bottle", place: "Fridge door", opened: 160, lasts: 6)
        add("Moisturisers", "Night cream", "Maison Rose", "50 ml", 1, "jar", low: 0, place: "Bedside drawer")
        add("Sunscreen", "Daily sunscreen", "Soleil", "SPF 50+", 3, "tube", low: 1, place: "Bathroom shelf")
        add("Lips", "Satin lipstick", "Belle", "Rosewood", 2, "", place: "Makeup bag")
        add("Shampoo & conditioner", "Gentle shampoo", "Lin", "400 ml", 0, "bottle", low: 0, place: "Shower")
        add("Fabric", "Floral cotton lawn", "", "Pink, 140 cm wide", 2.5, "metre", place: "Sewing basket")
        add("Thread", "Cotton thread", "", "Ivory", 4, "spool", low: 2, place: "Sewing basket")
        add("Yarn", "Merino double knit", "", "Dusty pink", 6, "ball", low: 2, place: "Yarn box")
        add("Needles", "Bamboo circulars", "", "4 mm, 80 cm", 1, "pair", place: "Yarn box")
        return stock
    }
    #endif
}

@main struct ArmoireApp: App {
    @State private var cupboard = Cupboard()
    @AppStorage(Appearance.setting) private var appearance = Appearance.automatic
    var body: some Scene {
        WindowGroup {
            Dressed(appearance: appearance) { Root() }
                .modifier(KeepReminders())
                .environment(cupboard)
                .modifier(AutoBackups(worthKeeping: cupboard.worthBackingUp))
        }
    }
}

struct Root: View {
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.scenePhase) private var phase
    var body: some View {
        @Bindable var cupboard = cupboard
        TabView(selection: $cupboard.page) {
            HomeScreen().tabItem { Label("Home", systemImage: "cabinet") }.tag(Page.home)
            AllScreen().tabItem { Label("Find", systemImage: "magnifyingglass") }.tag(Page.all)
            ShoppingScreen().tabItem { Label("To buy", systemImage: "basket") }.tag(Page.shopping)
                .badge(cupboard.toBuy.count)
        }
        .foregroundStyle(Color.ink)
        .alert("Storage", isPresented: Binding(get: { cupboard.errorText != nil }, set: { if !$0 { cupboard.errorText = nil } })) {
            Button("OK") {}
        } message: { Text(cupboard.errorText ?? "") }
        .onChange(of: phase) { _, new in if new == .active { cupboard.today = .now } }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            cupboard.today = .now
            cupboard.clearPurchases()
        }
    }
}

extension View {
    /// Where each link leads. Goes on the first page of a tab.
    func places() -> some View {
        navigationDestination(for: Place.self) { place in
            switch place {
            case .drawer(let id): DrawerScreen(id: id)
            case .thing(let id): ThingScreen(id: id)
            case .low: ListScreen(title: "Running low", soon: false)
            case .useSoon: ListScreen(title: "Use soon", soon: true)
            case .spots: SpotsScreen()
            case .spot(let name): SpotScreen(name: name)
            }
        }
    }
}
