import SwiftUI

/// Every item, with search.
struct AllScreen: View {
    @Environment(Cupboard.self) private var cupboard
    @AppStorage("order") private var order = Order.name
    @State private var text = ""
    @State private var place: String?
    @State private var choosing = false
    var body: some View {
        let stock = cupboard.stock, places = stock.used(\.place)
        // A place that no longer holds anything can’t stay chosen.
        let here = place.flatMap { places.contains($0) ? $0 : nil }
        let found = Stock.sorted(stock.search(text).filter { here == nil || $0.place == here }, order)
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 10) {
                    if !places.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                filter("Everywhere", nil, here)
                                ForEach(places, id: \.self) { filter($0, $0, here) }
                            }.padding(.horizontal, 20)
                        }.padding(.horizontal, -20)
                    }
                    if stock.things.isEmpty {
                        Empty(title: "Nothing to find yet", text: "Add your first item from Home.")
                    } else if found.isEmpty {
                        Empty(title: "No matches", text: "Try another word, or fewer words.", picture: "basket")
                    } else {
                        Text(counted(found.count, "item")).font(.footnote).foregroundStyle(Color.muted).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    ForEach(found) { ThingRow(thing: $0, showsPlace: true) }
                }.contentWidth().padding(.vertical, 8)
            }
            .buttonStyle(.plain).background(Color.paper).navigationTitle("Find").toolbarTitleDisplayMode(.inline).scrollDismissesKeyboard(.immediately)
            .searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always), prompt: "Name, brand, shade or place")
            .toolbar {
                if !found.isEmpty { Button("Choose items", systemImage: "checklist") { choosing = true } }
                Menu("Sort", systemImage: "arrow.up.arrow.down") {
                    Picker("Sort items", selection: $order) { ForEach(Order.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                }
            }
            .places()
        }.sheet(isPresented: $choosing) { ChooseScreen(found.map(\.id)) }
    }
    private func filter(_ title: String, _ value: String?, _ here: String?) -> some View {
        let chosen = here == value
        return Button { place = value } label: {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(chosen ? .white : Color.berry)
                .padding(.horizontal, 14).padding(.vertical, 8).background(chosen ? Color.berryFill : Color.petal, in: Capsule())
        }.accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

struct ShoppingScreen: View {
    @Environment(Cupboard.self) private var cupboard
    @State private var buying: Thing?
    @State private var adding: Thing?
    var body: some View {
        let stock = cupboard.stock, list = stock.toBuy
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if list.isEmpty {
                        Empty(title: "Nothing to buy", text: "Items you’re running low on appear here by themselves. You can add others too.", picture: "bag")
                    }
                    ForEach(stock.children(nil)) { top in
                        let ids = Set(stock.family(top.id).map(\.id)), things = list.filter { ids.contains($0.drawer) }
                        if !things.isEmpty {
                            Text(top.name).font(.headline).padding(.top, 8).accessibilityAddTraits(.isHeader)
                            ForEach(things) { row($0) }
                        }
                    }
                }.contentWidth().padding(.vertical, 8)
            }
            .buttonStyle(.plain).background(Color.paper).navigationTitle("To buy").toolbarTitleDisplayMode(.inline)
            .toolbar {
                if !list.isEmpty { ShareLink(item: text(list)) }
                if let likely = stock.likelyDrawer {
                    Button("Add something to buy", systemImage: "plus") {
                        var thing = Thing(in: likely)
                        thing.count = 0
                        thing.wanted = true
                        adding = thing
                    }
                }
            }
            .places()
        }
        .sheet(item: $buying) { BoughtSheet(thing: $0) }
        .sheet(item: $adding) { ThingEditor(thing: $0, isNew: true) }
    }
    private func row(_ thing: Thing) -> some View {
        Beside(spacing: 8) {
            NavigationLink(value: Place.thing(thing.id)) {
                Beside {
                    ThingPicture(photo: thing.photo, drawer: thing.drawer, size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(thing.name).font(.body.weight(.semibold))
                        Subtitle(thing: thing)
                        Text((thing.count == 0 ? "None left" : "You have " + thing.amount) + (thing.again == true ? " · You’d buy it again" : "")).font(.caption).foregroundStyle(Color.muted)
                    }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                }.contentShape(Rectangle())
            }.accessibilityElement(children: .combine)
            Button { buying = thing } label: {
                Text("Bought").font(.subheadline.bold()).foregroundStyle(Color.berry).padding(.horizontal, 14).frame(minHeight: 38).background(Color.petal, in: Capsule())
            }.accessibilityLabel("Bought \(thing.name)")
        }.panel(11, radius: 20)
            .contextMenu {
                Button("Take off the list", systemImage: "minus.circle") { cupboard.stock.change(thing.id) { $0.list(false) } }
            }
    }
    private func text(_ list: [Thing]) -> String {
        list.map { "• " + $0.name + ($0.subtitle.isEmpty ? "" : " (" + $0.subtitle + ")") }.joined(separator: "\n")
    }
}

struct BoughtSheet: View {
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    let thing: Thing
    @State private var number: Double
    init(thing: Thing) {
        self.thing = thing
        _number = State(initialValue: thing.suggested)
    }
    var body: some View {
        // The accessibility text sizes need the whole page, and may need to scroll.
        Group {
            if type.isAccessibilitySize { ScrollView { page.padding(.top, 20) } } else { page }
        }.presentationDetents(type.isAccessibilitySize ? [.large] : [.height(320), .medium]).presentationDragIndicator(.visible).sheetTheme()
    }
    private var page: some View {
        VStack(spacing: 20) {
            Text("How many did you buy?").display(22)
            Text(thing.name).foregroundStyle(Color.muted)
            HStack(spacing: 22) {
                button("minus", "Fewer") { number = max(1, number - 1) }.disabled(number <= 1).opacity(number <= 1 ? 0.35 : 1)
                VStack(spacing: 0) {
                    Text(Amount.number(number)).font(.system(.largeTitle, design: .rounded, weight: .bold))
                    if !thing.unit.isEmpty { Text(Amount.name(thing.unit, number)).font(.subheadline).foregroundStyle(Color.muted) }
                }.frame(width: type.isAccessibilitySize ? 180 : 100)
                button("plus", "More") { number += 1 }
            }
            Button {
                cupboard.stock.change(thing.id) { $0.bought(number) }
                dismiss()
            } label: { Text("Add to my stock").capsuleButton() }
        }.buttonStyle(.plain).multilineTextAlignment(.center).padding(24).frame(maxWidth: .infinity)
    }
    private func button(_ symbol: String, _ label: String, _ work: @escaping () -> Void) -> some View {
        Button(action: work) {
            Image(systemName: symbol).font(.title3.bold()).dynamicTypeSize(...DynamicTypeSize.xxxLarge).foregroundStyle(Color.berry).frame(width: 52, height: 52).background(Color.petal, in: Circle())
        }.accessibilityLabel(label)
    }
}
