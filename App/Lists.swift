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
    @Environment(\.dynamicTypeSize) private var type
    @State private var adding: Thing?
    @State private var ticks = 0
    var body: some View {
        let stock = cupboard.stock, list = cupboard.toBuy
        let bought = cupboard.purchases.filter { stock.thing($0.id) != nil }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if list.isEmpty {
                        if bought.isEmpty {
                            Empty(title: "Nothing to buy", text: "Items you’re running low on appear here by themselves. You can add others too.", picture: "bag")
                        } else {
                            Empty(title: "That’s everything", text: "What you bought is in your stock.", picture: "bag")
                        }
                    }
                    ForEach(stock.children(nil)) { top in
                        let ids = Set(stock.family(top.id).map(\.id)), things = list.filter { ids.contains($0.drawer) }
                        if !things.isEmpty {
                            Text(top.name).font(.headline).padding(.top, 8).accessibilityAddTraits(.isHeader)
                            ForEach(things) { row($0) }
                        }
                    }
                    if !bought.isEmpty {
                        HStack {
                            Text("Bought").font(.headline).accessibilityAddTraits(.isHeader)
                            Spacer()
                            Button("Clear") { withAnimation(.snappy) { cupboard.clearPurchases() } }.font(.subheadline.weight(.semibold)).foregroundStyle(Color.berry)
                                .padding(.vertical, 6).contentShape(Rectangle()).accessibilityLabel("Clear what I bought")
                        }.padding(.top, 14)
                        Text("Added to your stock. Untick one to put it back.").font(.footnote).foregroundStyle(Color.muted)
                        ForEach(bought) { ticked($0) }
                    }
                }.contentWidth().padding(.vertical, 8)
            }
            .buttonStyle(.plain).background(Color.paper).navigationTitle("To buy").toolbarTitleDisplayMode(.inline)
            .sensoryFeedback(.success, trigger: ticks)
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
        .sheet(item: $adding) { ThingEditor(thing: $0, isNew: true) }
    }
    private func row(_ thing: Thing) -> some View {
        HStack(spacing: 4) {
            Button {
                ticks += 1
                withAnimation(.snappy) { cupboard.tick(thing) }
            } label: { circle(false) }.accessibilityLabel("Bought \(thing.name)")
            NavigationLink(value: Place.thing(thing.id)) {
                HStack(spacing: 12) {
                    if !type.isAccessibilitySize { ThingPicture(photo: thing.photo, drawer: thing.drawer, size: 48) }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(thing.name).font(.body.weight(.semibold))
                        Subtitle(thing: thing)
                        Text((thing.count == 0 ? "None left" : "You have " + thing.amount) + (thing.again == true ? " · You’d buy it again" : "")).font(.caption).foregroundStyle(Color.muted)
                    }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                }.contentShape(Rectangle())
            }.accessibilityElement(children: .combine).accessibilityIdentifier("buy-" + thing.name)
        }.panel(11, radius: 20)
            .contextMenu {
                Button("Take off the list", systemImage: "minus.circle") { cupboard.stock.change(thing.id) { $0.list(false) } }
            }
    }
    /// Ticked. The number is how many were bought, which is a guess until it’s changed.
    private func ticked(_ purchase: Purchase) -> some View {
        let name = purchase.before.name, unit = purchase.before.unit
        return Beside(spacing: 4) {
            HStack(spacing: 4) {
                Button { withAnimation(.snappy) { cupboard.untick(purchase) } } label: { circle(true) }.accessibilityLabel("Put \(name) back on the list")
                Text(name).strikethrough(color: Color.muted).foregroundStyle(Color.muted).frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 2) {
                step("minus", "Bought fewer \(name)") { cupboard.change(purchase, by: -1) }.disabled(purchase.number < 2).opacity(purchase.number < 2 ? 0.35 : 1)
                VStack(spacing: 0) {
                    Text(Amount.number(purchase.number)).font(.system(.body, design: .rounded, weight: .bold)).contentTransition(.numericText())
                    if !unit.isEmpty { Text(Amount.name(unit, purchase.number)).font(.caption2).foregroundStyle(Color.muted).lineLimit(1).minimumScaleFactor(0.7) }
                }.frame(width: type.isAccessibilitySize ? 190 : 44)
                    .accessibilityElement(children: .ignore).accessibilityLabel(Amount.label(purchase.number, unit)).accessibilityIdentifier("bought-" + name)
                step("plus", "Bought more \(name)") { cupboard.change(purchase, by: 1) }
            }
        }.panel(11, radius: 20)
    }
    private func circle(_ on: Bool) -> some View {
        Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 27)).foregroundStyle(Color.berry)
            .frame(width: 44, height: 48).contentShape(Rectangle())
    }
    private func step(_ symbol: String, _ label: String, _ work: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy) { work() } } label: {
            Image(systemName: symbol).font(.system(size: 13, weight: .bold)).foregroundStyle(Color.berry)
                .frame(width: 30, height: 30).background(Color.petal, in: Circle()).padding(5).contentShape(Rectangle())
        }.accessibilityLabel(label)
    }
    private func text(_ list: [Thing]) -> String {
        list.map { "• " + $0.name + ($0.subtitle.isEmpty ? "" : " (" + $0.subtitle + ")") }.joined(separator: "\n")
    }
}
