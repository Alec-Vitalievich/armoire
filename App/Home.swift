import SwiftUI

struct HomeScreen: View {
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.dynamicTypeSize) private var type
    @State private var path: [Place] = []
    @State private var settings = false
    @State private var adding: Thing?
    @State private var editing: Drawer?
    @State private var arranging = false
    @State private var several = false
    @State private var scanning = false
    var body: some View {
        let stock = cupboard.stock, tops = stock.children(nil)
        let spots = stock.used(\.place).count, low = stock.low.count, soon = stock.useSoon(cupboard.today).count
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Armoire").display(36).accessibilityAddTraits(.isHeader)
                        Text(counted(stock.things.count, "item") + " in " + counted(tops.count, "category", "categories"))
                            .font(.subheadline).foregroundStyle(Color.muted)
                    }
                    if low + soon > 0 {
                        Beside {
                            if low > 0 { notice(low, "Running low", "arrow.down.circle.fill", .low) }
                            if soon > 0 { notice(soon, "Use soon", "hourglass", .useSoon) }
                        }
                    }
                    if !stock.things.isEmpty {
                        NavigationLink(value: Place.spots) {
                            HStack(spacing: 10) {
                                if !type.isAccessibilitySize { Image(systemName: "mappin.and.ellipse").foregroundStyle(Color.berry) }
                                Text("Where things are").font(.subheadline.weight(.semibold))
                                Spacer(minLength: 0)
                                // The largest letters need the whole width for the title.
                                if spots > 0 && !type.isAccessibilitySize { Text(counted(spots, "place")).font(.footnote).foregroundStyle(Color.muted) }
                                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(Color.muted)
                            }.panel(14, radius: 20)
                        }.accessibilityElement(children: .combine).accessibilityIdentifier("spots")
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: type.isAccessibilitySize ? 280 : 150), spacing: 14)], spacing: 14) {
                        ForEach(tops) { DrawerCard(drawer: $0, editing: $editing) }
                        Button { editing = Drawer("") } label: {
                            VStack(spacing: 8) {
                                Image(systemName: "plus").font(.title2.weight(.medium))
                                Text("New category").font(.subheadline.weight(.semibold))
                            }.foregroundStyle(Color.berry).frame(maxWidth: .infinity, minHeight: 172)
                                .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Color.berry.opacity(0.45), style: .init(lineWidth: 1.5, dash: [6, 6])))
                                .contentShape(Rectangle())
                        }
                    }
                }.contentWidth().padding(.bottom, 24)
            }
            .buttonStyle(.plain).background(Color.paper).toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Settings", systemImage: "gearshape") { settings = true }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Scan a barcode", systemImage: "barcode.viewfinder") { scanning = true }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Add", systemImage: "plus") {
                        if let likely = stock.likelyDrawer {
                            Button("New item", systemImage: "tag") { adding = Thing(in: likely) }
                            Button("Several items", systemImage: "list.bullet") { several = true }
                        }
                        Button("New category", systemImage: "folder.badge.plus") { editing = Drawer("") }
                        if tops.count > 1 { Button("Arrange categories", systemImage: "arrow.up.arrow.down") { arranging = true } }
                    }
                }
            }
            .places()
        }
        .onChange(of: cupboard.opening, initial: true) { _, place in
            guard let place else { return }
            path = [place]
            cupboard.opening = nil
        }
        .sheet(isPresented: $settings) { SettingsScreen() }
        .sheet(isPresented: $scanning) { ScanScreen() }
        .sheet(item: $adding) { ThingEditor(thing: $0, isNew: true) }
        .sheet(isPresented: $several) { if let likely = stock.likelyDrawer { SeveralScreen(drawer: likely) } }
        .sheet(item: $editing) { DrawerEditor(drawer: $0) }
        .sheet(isPresented: $arranging) { ArrangeScreen(parent: nil) }
    }
    private func notice(_ number: Int, _ title: String, _ symbol: String, _ place: Place) -> some View {
        NavigationLink(value: place) {
            HStack(spacing: 10) {
                Image(systemName: symbol).font(.title3).foregroundStyle(Color.berry)
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(number)").font(.title3.bold())
                    Text(title).font(.footnote).foregroundStyle(Color.muted).lineLimit(type.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }.panel(13, radius: 20, fill: .petal)
        }.accessibilityElement(children: .combine).accessibilityLabel("\(title), \(number)")
    }
}

/// A category on the home page.
struct DrawerCard: View {
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.dynamicTypeSize) private var type
    let drawer: Drawer
    @Binding var editing: Drawer?
    var small = false
    var body: some View {
        let inside = cupboard.stock.inside(drawer.id), low = inside.filter(\.isLow).count
        NavigationLink(value: Place.drawer(drawer.id)) {
            VStack(spacing: small ? 6 : 10) {
                Picture(name: drawer.picture, size: small ? 66 : 104)
                VStack(spacing: 1) {
                    Text(drawer.name).font(small ? .footnote.weight(.semibold) : .headline).lineLimit(type.isAccessibilitySize ? nil : 2).minimumScaleFactor(0.8)
                    Text(counted(inside.count, "item")).font(small ? .caption2 : .footnote).foregroundStyle(Color.muted)
                }.multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: small ? 102 : 146, alignment: .top)
            .panel(small ? 10 : 13, radius: small ? 20 : 24)
            .overlay(alignment: .topTrailing) {
                if low > 0 {
                    Text("\(low)").font(.caption2.bold()).foregroundStyle(.white).padding(.horizontal, type.isAccessibilitySize ? 10 : 0).frame(minWidth: 20, minHeight: 20)
                        .background(Color.berryFill, in: Capsule()).padding(small ? 7 : 11)
                }
            }
        }
        .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(drawer.name), \(counted(inside.count, "item"))" + (low > 0 ? ", \(low) running low" : ""))
        .accessibilityIdentifier("drawer-" + drawer.name)
        .contextMenu { Button("Edit category", systemImage: "pencil") { editing = drawer } }
    }
}

/// Running low, or use soon.
struct ListScreen: View {
    @Environment(Cupboard.self) private var cupboard
    let title: String
    let soon: Bool
    var body: some View {
        let things = soon ? cupboard.stock.useSoon(cupboard.today) : cupboard.stock.low
        ScrollView {
            LazyVStack(spacing: 10) {
                if things.isEmpty { Empty(title: "All good", text: soon ? "Nothing needs using up." : "Nothing is running low.") }
                ForEach(things) { ThingRow(thing: $0, showsPlace: true) }
            }.contentWidth().padding(.vertical, 12)
        }.buttonStyle(.plain).background(Color.paper).navigationTitle(title).toolbarTitleDisplayMode(.inline)
    }
}
