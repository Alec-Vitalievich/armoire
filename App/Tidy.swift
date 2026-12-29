import SwiftUI

/// Every place something is kept.
struct SpotsScreen: View {
    @Environment(Cupboard.self) private var cupboard
    var body: some View {
        let stock = cupboard.stock, spots = stock.used(\.place).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        let loose = stock.kept(at: "")
        ScrollView {
            LazyVStack(spacing: 10) {
                if spots.isEmpty { Empty(title: "No places yet", text: "Say where an item is kept, such as a shelf or a box, and that place appears here.", picture: "basket") }
                ForEach(spots, id: \.self) { row($0, $0, stock.kept(at: $0)) }
                if !loose.isEmpty { row("No place yet", "", loose) }
            }.contentWidth().padding(.vertical, 12)
        }.buttonStyle(.plain).background(Color.paper).navigationTitle("Where things are").toolbarTitleDisplayMode(.inline)
    }
    private func row(_ title: String, _ spot: String, _ things: [Thing]) -> some View {
        NavigationLink(value: Place.spot(spot)) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.body.weight(.semibold))
                    Text(Stock.sorted(things, .name).map(\.name).joined(separator: ", ")).font(.footnote).foregroundStyle(Color.muted).lineLimit(2)
                }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                Text("\(things.count)").font(.system(.body, design: .rounded, weight: .bold)).foregroundStyle(Color.berry)
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(Color.muted)
            }.panel(14, radius: 20)
        }.accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
            .accessibilityLabel("\(title), \(counted(things.count, "item"))").accessibilityIdentifier("spot-" + title)
    }
}

/// What’s kept in one place. An empty name is for items without one.
struct SpotScreen: View {
    @Environment(Cupboard.self) private var cupboard
    @AppStorage("order") private var order = Order.name
    @State private var name: String
    @State private var typed = ""
    @State private var renaming = false
    @State private var choosing = false
    init(name: String) { _name = State(initialValue: name) }
    var body: some View {
        let things = Stock.sorted(cupboard.stock.kept(at: name), order)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name.isEmpty ? "No place yet" : name).display(31).accessibilityAddTraits(.isHeader)
                    Text(counted(things.count, "item")).font(.subheadline).foregroundStyle(Color.muted)
                }.padding(.bottom, 4)
                if things.isEmpty { Empty(title: "Nothing here now", text: "Items you keep here appear on this page.", picture: "basket") }
                if name.isEmpty && !things.isEmpty {
                    Button { choosing = true } label: { Label("Choose where they go", systemImage: "checklist").capsuleButton() }.frame(maxWidth: .infinity).padding(.bottom, 4)
                }
                ForEach(things) { ThingRow(thing: $0, showsPlace: true) }
            }.contentWidth().padding(.bottom, 24)
        }
        .buttonStyle(.plain).background(Color.paper).toolbarTitleDisplayMode(.inline)
        .toolbar {
            if !things.isEmpty {
                Menu("More", systemImage: "ellipsis.circle") {
                    if !name.isEmpty {
                        Button("Rename place", systemImage: "pencil") {
                            typed = name
                            renaming = true
                        }
                    }
                    Button("Choose items", systemImage: "checklist") { choosing = true }
                }
            }
        }
        .sheet(isPresented: $choosing) { ChooseScreen(things.map(\.id)) }
        .alert("Rename place", isPresented: $renaming) {
            TextField("Name", text: $typed)
            Button("Rename") {
                let new = typed.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !new.isEmpty else { return }
                cupboard.stock.renamePlace(name, new)
                name = new
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text("This changes it on everything kept here. Use the name of another place to join the two.") }
    }
}

/// Tick several items, then move, list or delete them together.
struct ChooseScreen: View {
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var type
    /// The items on the page this came from. Moving one doesn’t take it off this list.
    @State private var ids: [UUID]
    @State private var chosen = Set<UUID>()
    @State private var done: String?
    @State private var moving = false
    @State private var placing = false
    @State private var deleting = false
    init(_ ids: [UUID]) { _ids = State(initialValue: ids) }
    var body: some View {
        let stock = cupboard.stock, things = ids.compactMap(stock.thing), all = chosen.count == things.count
        NavigationStack {
            List(things) { thing in
                let on = chosen.contains(thing.id)
                Button {
                    if on { chosen.remove(thing.id) } else { chosen.insert(thing.id) }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(on ? Color.berry : Color.muted)
                        if !type.isAccessibilitySize { ThingPicture(photo: thing.photo, drawer: thing.drawer, size: 40) }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(thing.name).fontWeight(.semibold)
                            Text([stock.pathName(thing.drawer), thing.place].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption).foregroundStyle(Color.muted)
                        }
                        Spacer(minLength: 0)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).warmRows(scheme).accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("choose-" + thing.name)
            }
            .scrollContentBackground(.hidden).background(Color.paper)
            .navigationTitle(chosen.isEmpty ? "Choose items" : "\(chosen.count) chosen").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button(all ? "Choose none" : "Choose all") { chosen = all ? [] : Set(things.map(\.id)) }.disabled(things.isEmpty)
                }
            }
            .safeAreaInset(edge: .bottom) { bar }
            .navigationDestination(isPresented: $moving) {
                DrawerPicker(title: "Move to", choice: Binding(get: { nil }, set: { id in
                    guard let id else { return }
                    act("moved to " + stock.pathName(id)) { $0.drawer = id }
                }))
            }
            .navigationDestination(isPresented: $placing) {
                SpotPicker { place in act(place.isEmpty ? "now without a place" : "kept in " + place) { $0.place = place } }
            }
            .alert("Delete \(counted(chosen.count, "item"))?", isPresented: $deleting) {
                Button("Delete", role: .destructive) {
                    done = counted(chosen.count, "item") + " deleted"
                    cupboard.stock.delete(chosen)
                    chosen = []
                }
                Button("Cancel", role: .cancel) {}
            } message: { Text("You can bring them back from Settings for \(Deleted.days) days.") }
        }.sheetTheme()
    }
    private var bar: some View {
        VStack(spacing: 10) {
            if let done, chosen.isEmpty { Text(done).font(.footnote.weight(.semibold)).foregroundStyle(Color.berry).multilineTextAlignment(.center).accessibilityIdentifier("chosenDone") }
            HStack(alignment: .top, spacing: 6) {
                button("Category", "folder") { moving = true }
                button("Place", "mappin.and.ellipse") { placing = true }
                button("To buy", "basket") { act("on your shopping list") { $0.list(true) } }
                button("Delete", "trash") { deleting = true }
            }.disabled(chosen.isEmpty).opacity(chosen.isEmpty ? 0.45 : 1)
        }.buttonStyle(.plain).padding(.horizontal, 14).padding(.vertical, 10).frame(maxWidth: .infinity).background(Color.petal)
    }
    private func button(_ title: String, _ symbol: String, _ work: @escaping () -> Void) -> some View {
        Button(action: work) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 19, weight: .semibold)).frame(height: 24)
                // Four across leaves no room for the largest letters. VoiceOver and the symbol still say what it is.
                Text(title).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }.foregroundStyle(Color.berry).frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
        }.accessibilityLabel(title).accessibilityIdentifier("act-" + title)
    }
    private func act(_ what: String, _ work: (inout Thing) -> Void) {
        var stock = cupboard.stock
        for id in chosen { stock.change(id, work) }
        cupboard.stock = stock
        done = counted(chosen.count, "item") + " " + what
        chosen = []
    }
}

/// Type a place, or tap one used before.
struct SpotPicker: View {
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    let choose: (String) -> Void
    @State private var typed = ""
    private var name: String { typed.trimmingCharacters(in: .whitespacesAndNewlines) }
    var body: some View {
        Form {
            Section("A new place") {
                TextField("Such as bathroom shelf", text: $typed).accessibilityIdentifier("newPlace").onSubmit { if !name.isEmpty { use(name) } }
                Button("Use this place") { use(name) }.disabled(name.isEmpty)
            }.warmRows(scheme)
            let spots = cupboard.stock.used(\.place)
            if !spots.isEmpty {
                Section("Places you use") {
                    ForEach(spots, id: \.self) { spot in Button(spot) { use(spot) }.foregroundStyle(Color.ink) }
                }.warmRows(scheme)
            }
            Section { Button("No place") { use("") } }.warmRows(scheme)
        }.scrollContentBackground(.hidden).background(Color.paper).navigationTitle("Kept in").navigationBarTitleDisplayMode(.inline)
    }
    private func use(_ place: String) {
        choose(place)
        dismiss()
    }
}

/// Type or paste a list, and each line becomes an item.
struct SeveralScreen: View {
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State var drawer: UUID
    @State private var text = ""
    @State private var place = ""
    @State private var leaving = false
    @FocusState private var typing: Bool
    var body: some View {
        let stock = cupboard.stock, lines = Stock.lines(text)
        NavigationStack {
            Form {
                Section {
                    Lines("Milky cleanser\nCotton pads x3", text: $text, lines: 5...14).focused($typing).accessibilityIdentifier("severalText")
                } header: { Text("One on each line") } footer: { Text("Add x3 after a name if you have three. You can fill in brands, photos and dates later.") }.warmRows(scheme)
                Section {
                    NavigationLink {
                        DrawerPicker(title: "Category", choice: Binding(get: { drawer }, set: { if let id = $0 { drawer = id } }))
                    } label: { LabeledContent("Category", value: stock.pathName(drawer)) }
                    LabeledContent("Kept in") { TextField("Optional", text: $place).multilineTextAlignment(.trailing) }
                }.warmRows(scheme)
                if !lines.isEmpty {
                    Section(counted(lines.count, "item")) {
                        ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                            VStack(alignment: .leading, spacing: 2) {
                                LabeledContent(line.name, value: Amount.number(line.count))
                                if let same = stock.named(line.name).first {
                                    Text("You already have this in \(stock.pathName(same.drawer)).").font(.caption).foregroundStyle(Color.berry)
                                }
                            }
                        }
                    }.warmRows(scheme)
                }
            }.scrollContentBackground(.hidden).background(Color.paper).scrollDismissesKeyboard(.interactively)
            .navigationTitle("Add several").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { if lines.isEmpty { dismiss() } else { leaving = true } } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        var stock = stock
                        for line in lines {
                            var thing = Thing(line.name, in: drawer)
                            thing.count = line.count
                            thing.place = place.trimmingCharacters(in: .whitespacesAndNewlines)
                            stock.put(thing)
                        }
                        cupboard.stock = stock
                        dismiss()
                    }.disabled(lines.isEmpty)
                }
            }
            .interactiveDismissDisabled(!lines.isEmpty)
            .alert("Leave without adding?", isPresented: $leaving) {
                Button("Discard list", role: .destructive) { dismiss() }
                Button("Keep editing", role: .cancel) {}
            }
            .onAppear { if text.isEmpty { typing = true } }
        }.sheetTheme()
    }
}

struct DeletedScreen: View {
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.colorScheme) private var scheme
    @State private var clearing = false
    var body: some View {
        let deleted = cupboard.stock.deleted.sorted { $0.on > $1.on }
        Form {
            if deleted.isEmpty {
                Section { Text("Nothing has been deleted lately.").foregroundStyle(Color.muted) }.warmRows(scheme)
            } else {
                Section {
                    ForEach(deleted) { old in
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(old.thing.name).fontWeight(.semibold)
                                Text(old.path.map(\.name).joined(separator: " › ") + " · " + old.on.formatted(date: .abbreviated, time: .omitted)).font(.caption).foregroundStyle(Color.muted)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                            Button("Bring back") { withAnimation { cupboard.stock.bringBack(old.id) } }.buttonStyle(.borderless).font(.subheadline.weight(.semibold)).foregroundStyle(Color.berry)
                                .accessibilityLabel("Bring back \(old.thing.name)")
                        }
                    }
                } footer: { Text("Items stay here for \(Deleted.days) days. If their category has gone, it comes back too.") }.warmRows(scheme)
                Section { Button("Clear this list", role: .destructive) { clearing = true }.foregroundStyle(.red) }.warmRows(scheme)
            }
        }.scrollContentBackground(.hidden).background(Color.paper).navigationTitle("Recently deleted").navigationBarTitleDisplayMode(.inline)
        .alert("Clear this list?", isPresented: $clearing) {
            Button("Clear", role: .destructive) { cupboard.stock.deleted = [] }
            Button("Cancel", role: .cancel) {}
        } message: { Text("These items can’t be brought back after that.") }
    }
}
