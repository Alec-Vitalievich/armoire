import PhotosUI
import SwiftUI

struct CountButtons: View {
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.dynamicTypeSize) private var type
    let thing: Thing
    var large = false
    var body: some View {
        HStack(spacing: large ? 18 : 2) {
            button("minus", "One fewer \(thing.name)", -1).disabled(thing.count == 0).opacity(thing.count == 0 ? 0.35 : 1)
            VStack(spacing: 0) {
                Text(Amount.number(thing.count)).font(large ? .system(.largeTitle, design: .rounded, weight: .bold) : .system(.body, design: .rounded, weight: .bold))
                    .contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.5)
                if !thing.unit.isEmpty {
                    Text(Amount.name(thing.unit, thing.count)).font(large ? .subheadline : .caption2).foregroundStyle(Color.muted).lineLimit(1).minimumScaleFactor(0.7)
                }
            }.frame(width: type.isAccessibilitySize ? 190 : large ? 110 : 44)
                .accessibilityElement(children: .ignore).accessibilityLabel(thing.amount).accessibilityIdentifier("count-" + thing.name)
            button("plus", "One more \(thing.name)", 1)
        }
    }
    private func button(_ symbol: String, _ label: String, _ change: Double) -> some View {
        Button {
            withAnimation(.snappy) { cupboard.stock.change(thing.id) { $0.add(change) } }
        } label: {
            Image(systemName: symbol).font(.system(size: large ? 20 : 13, weight: .bold)).foregroundStyle(Color.berry)
                .frame(width: large ? 52 : 30, height: large ? 52 : 30).background(Color.petal, in: Circle())
                .padding(large ? 0 : 5).contentShape(Rectangle())
        }.accessibilityLabel(label)
    }
}

struct ThingChips: View {
    @Environment(Cupboard.self) private var cupboard
    let thing: Thing
    var body: some View {
        if thing.isLow {
            Chip(text: thing.level == .out ? "All gone" : "Running low", symbol: "arrow.down.circle.fill")
        }
        if thing.useSoon(cupboard.today), let days = thing.daysLeft(cupboard.today) {
            Chip(text: days < 0 ? "Past its date" : days == 0 ? "Use today" : "Use in " + counted(days, "day"), symbol: "hourglass")
        }
    }
}

struct ThingRow: View {
    let thing: Thing
    /// Says which category it’s in, on pages that mix them.
    var showsPlace = false
    @Environment(Cupboard.self) private var cupboard
    var body: some View {
        Beside(spacing: 6) {
            NavigationLink(value: Place.thing(thing.id)) {
                Beside {
                    ThingPicture(photo: thing.photo, drawer: thing.drawer)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(thing.name).font(.body.weight(.semibold))
                        Subtitle(thing: thing)
                        if showsPlace { Text(cupboard.stock.pathName(thing.drawer)).font(.caption).foregroundStyle(Color.muted) }
                        ThingChips(thing: thing)
                    }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                }.contentShape(Rectangle())
            }.accessibilityElement(children: .combine).accessibilityIdentifier("thing-" + thing.name)
            CountButtons(thing: thing)
        }.panel(11, radius: 20)
    }
}

struct ThingScreen: View {
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    let id: UUID
    @State private var editing: Thing?
    @State private var copying: Thing?
    @State private var deleting = false
    @State private var asking = false
    var body: some View {
        if let thing = cupboard.stock.thing(id) { page(thing) } else { Color.paper.ignoresSafeArea() }
    }
    private func page(_ thing: Thing) -> some View {
        ScrollView {
            VStack(spacing: 18) {
                ThingPicture(photo: thing.photo, drawer: thing.drawer, size: 210)
                VStack(spacing: 5) {
                    Text(cupboard.stock.pathName(thing.drawer)).font(.footnote.weight(.semibold)).foregroundStyle(Color.berry)
                    Text(thing.name).display(28).accessibilityAddTraits(.isHeader)
                    Subtitle(thing: thing, font: .body, side: .center)
                    Beside(spacing: 8, below: .center) { ThingChips(thing: thing) }.padding(.top, 3)
                }.multilineTextAlignment(.center)
                CountButtons(thing: thing, large: true)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { actions(thing) }
                    VStack(spacing: 10) { actions(thing) }
                }
                let facts = facts(thing)
                if !facts.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(facts, id: \.0) { fact in
                            if fact.0 != facts[0].0 { Divider() }
                            Beside {
                                Text(fact.0).foregroundStyle(Color.muted)
                                Text(fact.1).multilineTextAlignment(type.isAccessibilitySize ? .leading : .trailing)
                                    .frame(maxWidth: .infinity, alignment: type.isAccessibilitySize ? .leading : .trailing)
                            }.font(.subheadline).padding(.vertical, 11).accessibilityElement(children: .combine)
                        }
                    }.panel(15)
                }
                if !thing.notes.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Notes").font(.subheadline.weight(.semibold))
                        Text(thing.notes).font(.subheadline).textSelection(.enabled)
                    }.frame(maxWidth: .infinity, alignment: .leading).panel()
                }
            }.contentWidth(560).padding(.vertical, 12)
        }
        .buttonStyle(.plain).background(Color.paper).toolbarTitleDisplayMode(.inline)
        .toolbar {
            Button("Edit") { editing = thing }
            Menu("More", systemImage: "ellipsis.circle") {
                Button("Make a copy", systemImage: "plus.square.on.square") {
                    var copy = thing
                    copy.id = UUID()
                    copy.added = .now
                    copy.opened = nil
                    copy.uses = []
                    copy.again = nil
                    copy.codes = []
                    copying = copy
                }
                if thing.count > 0 {
                    if thing.opened == nil { Button("Opened one today", systemImage: "seal") { open() } }
                    if thing.opened == nil { Button("Used one up", systemImage: "checkmark.seal") { finish(thing) } }
                }
                Button("Delete item", systemImage: "trash", role: .destructive) { deleting = true }
            }
        }
        .sheet(item: $editing) { ThingEditor(thing: $0, isNew: false) }
        .sheet(item: $copying) { ThingEditor(thing: $0, isNew: true) }
        .alert("Delete “\(thing.name)”?", isPresented: $deleting) {
            Button("Delete", role: .destructive) {
                cupboard.stock.delete([id])
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text("You can bring it back from Settings for \(Deleted.days) days. If you’ve only run out, you can leave it here at 0.") }
        .alert("Would you buy it again?", isPresented: $asking) {
            Button("Yes") { cupboard.stock.change(id) { $0.again = true } }
            Button("No") { cupboard.stock.change(id) { $0.again = false } }
            Button("Not sure", role: .cancel) {}
        } message: { Text("If you say no, it won’t go on your shopping list by itself.") }
    }
    @ViewBuilder private func actions(_ thing: Thing) -> some View {
        let listed = thing.toBuy
        Button { cupboard.stock.change(id) { $0.list(!listed) } } label: {
            Label(listed ? "Take off shopping list" : "Add to shopping list", systemImage: listed ? "minus" : "basket").capsuleButton(solid: !listed)
        }.accessibilityIdentifier("wanted")
        if thing.count > 0 {
            if thing.opened != nil {
                Button { finish(thing) } label: { Label("Finished this one", systemImage: "checkmark.seal").capsuleButton(solid: false) }.accessibilityIdentifier("finish")
            } else if thing.lasts != nil || !thing.uses.isEmpty {
                // Only for things that are opened and used up. Yarn and needles have it in the menu.
                Button { open() } label: { Label("Opened one today", systemImage: "seal").capsuleButton(solid: false) }.accessibilityIdentifier("open")
            }
        }
    }
    private func open() { cupboard.stock.change(id) { $0.opened = .now } }
    private func finish(_ thing: Thing) {
        cupboard.stock.change(id) { $0.finishOne() }
        asking = thing.again == nil
    }
    private func facts(_ thing: Thing) -> [(String, String)] {
        var facts: [(String, String)] = []
        func day(_ date: Date) -> String { date.formatted(date: .abbreviated, time: .omitted) }
        if !thing.place.isEmpty { facts.append(("Kept in", thing.place)) }
        if let low = thing.lowAt { facts.append(("Running low at", low == 0 ? "None left" : Amount.label(low, thing.unit))) }
        if let opened = thing.opened { facts.append(("Opened", day(opened))) }
        if let useBy = thing.useBy { facts.append(("Use by", day(useBy))) }
        if let last = thing.uses.map(\.finished).max() { facts.append(("Used up", "\(thing.uses.count), last on " + day(last))) }
        if let days = thing.usualDays { facts.append(("Usually lasts", about(days: days))) }
        if !thing.codes.isEmpty { facts.append((thing.codes.count == 1 ? "Barcode" : "Barcodes", thing.codes.joined(separator: "\n"))) }
        if let again = thing.again { facts.append(("Buy again", again ? "Yes" : "No")) }
        return facts
    }
}

struct ThingEditor: View {
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State var thing: Thing
    let isNew: Bool
    @State private var start: Thing
    @State private var count: String
    @State private var low: String
    @State private var chosen: PhotosPickerItem?
    @State private var camera = false
    @State private var scanning = false
    @State private var working = false
    @State private var trouble: String?
    @State private var leaving = false
    @State private var saved = 0
    @FocusState private var naming: Bool

    init(thing: Thing, isNew: Bool) {
        _thing = State(initialValue: thing)
        _start = State(initialValue: thing)
        _count = State(initialValue: Amount.number(thing.count))
        _low = State(initialValue: Amount.number(thing.lowAt ?? 1))
        self.isNew = isNew
    }
    private var ready: Thing? {
        var ready = thing
        ready.name = thing.name.trimmingCharacters(in: .whitespacesAndNewlines)
        for field in [\Thing.brand, \.detail, \.unit, \.place, \.notes] { ready[keyPath: field] = ready[keyPath: field].trimmingCharacters(in: .whitespacesAndNewlines) }
        guard !ready.name.isEmpty, !working, let count = Amount.read(count) else { return nil }
        ready.count = count
        if thing.lowAt != nil {
            guard let low = Amount.read(low) else { return nil }
            ready.lowAt = low
        }
        return ready
    }
    private var changed: Bool { thing != start || Amount.read(count) != start.count || (start.lowAt != nil && Amount.read(low) != start.lowAt) }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
                Form {
                    Section {
                        photoRow.id("top")
                        TextField("Name", text: $thing.name).focused($naming).accessibilityIdentifier("thingName")
                        if isNew, let same = cupboard.stock.named(thing.name).first {
                            Text("You already have this in \(cupboard.stock.pathName(same.drawer)): \(same.amount).").font(.footnote).foregroundStyle(Color.berry).accessibilityIdentifier("sameName")
                        }
                        TextField("Brand", text: $thing.brand).accessibilityIdentifier("thingBrand")
                        TextField("Size, shade or colour", text: $thing.detail)
                        NavigationLink {
                            DrawerPicker(title: "Category", choice: Binding(get: { thing.drawer }, set: { if let id = $0 { thing.drawer = id } }))
                        } label: { LabeledContent("Category", value: cupboard.stock.pathName(thing.drawer)) }.accessibilityIdentifier("thingDrawer")
                    }.warmRows(scheme)
                    Section("How many") {
                        amount("You have", $count, "thingCount")
                        LabeledContent("Counted in") { TextField("such as bottle", text: $thing.unit).multilineTextAlignment(.trailing).textInputAutocapitalization(.never) }
                        suggestions(merged(cupboard.stock.used(\.unit), Amount.units), \.unit)
                        Toggle("Tell me when it’s running low", isOn: Binding(get: { thing.lowAt != nil }, set: { thing.lowAt = $0 ? Amount.read(low) ?? 1 : nil })).accessibilityIdentifier("lowSwitch")
                        if thing.lowAt != nil {
                            amount("At this many or fewer", $low, "thingLow")
                            Text("It goes on your shopping list by itself.").font(.footnote).foregroundStyle(Color.muted)
                        }
                        Toggle("On my shopping list", isOn: $thing.wanted)
                    }.warmRows(scheme)
                    Section("Where it’s kept") {
                        TextField("Such as bathroom shelf", text: $thing.place).accessibilityIdentifier("thingPlace")
                        suggestions(cupboard.stock.used(\.place), \.place)
                    }.warmRows(scheme)
                    Section {
                        date("Opened", \.opened)
                        if thing.opened != nil {
                            Picker("Lasts after opening", selection: $thing.lasts) {
                                Text("Not sure").tag(Int?.none)
                                ForEach(months, id: \.self) { Text(counted($0, "month")).tag(Int?.some($0)) }
                            }
                        }
                        date("Use-by date", \.expires)
                        if thing.useBy != nil { ReminderSwitch(title: "Remind me before things expire") }
                    } header: { Text("Dates") } footer: {
                        Text("Skin care and makeup often show a little open jar with a number, such as 12M. That’s how many months it lasts after opening.")
                    }.warmRows(scheme)
                    Section {
                        Picker("Buy it again?", selection: $thing.again) {
                            Text("Not sure").tag(Bool?.none)
                            Text("Yes").tag(Bool?.some(true))
                            Text("No").tag(Bool?.some(false))
                        }
                    } footer: { Text("If you choose No, it won’t go on your shopping list by itself.") }.warmRows(scheme)
                    Section {
                        ForEach(thing.codes, id: \.self) { code in
                            HStack {
                                Text(code).font(.body.monospacedDigit())
                                Spacer(minLength: 0)
                                Button("Remove barcode \(code)", systemImage: "xmark") { thing.codes.removeAll { $0 == code } }.labelStyle(.iconOnly).buttonStyle(.borderless)
                            }
                        }
                        if let other = thing.codes.flatMap(cupboard.stock.with).first(where: { $0.id != thing.id }) {
                            Text("\(other.name) has this barcode too.").font(.footnote).foregroundStyle(Color.berry)
                        }
                        Button(thing.codes.isEmpty ? "Scan a barcode" : "Scan another barcode", systemImage: "barcode.viewfinder") { scanning = true }.accessibilityIdentifier("scanHere")
                    } header: { Text("Barcode") } footer: { Text("Next time, scan it from Home to find this item.") }.warmRows(scheme)
                    Section("Notes") {
                        Lines("Anything to remember", text: $thing.notes, lines: 3...8)
                    }.warmRows(scheme)
                    if isNew {
                        Section {
                            Button("Save and add another", systemImage: "plus.square.on.square") {
                                guard let ready else { return }
                                cupboard.stock.put(ready)
                                saved += 1
                                // The next one is probably kept in the same place.
                                var next = Thing(in: ready.drawer)
                                next.brand = ready.brand
                                next.unit = ready.unit
                                next.place = ready.place
                                next.lowAt = ready.lowAt
                                thing = next
                                start = next
                                count = "1"
                                scroll.scrollTo("top", anchor: .top)
                                naming = true
                            }.disabled(ready == nil)
                        } footer: { if saved > 0 { Text(counted(saved, "item") + " saved.") } }.warmRows(scheme)
                    }
                }.scrollContentBackground(.hidden).background(Color.paper).scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle(isNew ? "New item" : "Edit item").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(saved > 0 && !changed ? "Done" : "Cancel") { if changed { leaving = true } else { dismiss() } } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let ready else { return }
                        cupboard.stock.put(ready)
                        dismiss()
                    }.disabled(ready == nil)
                }
            }
            .interactiveDismissDisabled(changed)
            .alert("Leave without saving?", isPresented: $leaving) {
                Button("Discard changes", role: .destructive) { dismiss() }
                Button("Keep editing", role: .cancel) {}
            }
            .alert("Photo", isPresented: Binding(get: { trouble != nil }, set: { if !$0 { trouble = nil } })) { Button("OK") {} } message: { Text(trouble ?? "") }
            .fullScreenCover(isPresented: $camera) { Camera { data in Task { await use { data } } }.ignoresSafeArea() }
            .sheet(isPresented: $scanning) { ScanScreen { thing.addCode($0) } }
            .onChange(of: chosen) { _, item in
                guard let item else { return }
                chosen = nil
                Task { await use { try await item.loadTransferable(type: Data.self) } }
            }
            .onAppear { if isNew && thing.name.isEmpty && saved == 0 { naming = true } }
        }.sheetTheme()
    }

    private var photoRow: some View {
        HStack(spacing: 14) {
            ThingPicture(photo: thing.photo, drawer: thing.drawer, size: 76).overlay { if working { ProgressView() } }
            VStack(alignment: .leading, spacing: 10) {
                PhotosPicker(selection: $chosen, matching: .images) { Label(thing.photo == nil ? "Choose a photo" : "Change photo", systemImage: "photo") }
                if Camera.isThere { Button("Take a photo", systemImage: "camera") { camera = true } }
                if thing.photo != nil { Button("Remove photo", systemImage: "xmark") { thing.photo = nil } }
            }.font(.subheadline).buttonStyle(.borderless).disabled(working)
        }.padding(.vertical, 4).alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
    }
    private func use(_ load: () async throws -> Data?) async {
        working = true
        defer { working = false }
        do {
            guard let data = try await load() else { throw CocoaError(.fileReadCorruptFile) }
            thing.photo = try await cupboard.photos.keep(data)
        } catch { trouble = "That photo couldn’t be used. \(error.localizedDescription)" }
    }
    private func amount(_ title: String, _ text: Binding<String>, _ id: String) -> some View {
        LabeledContent(title) {
            HStack(spacing: 10) {
                step("minus", "Fewer: \(title)", text, -1)
                TextField("0", text: text).keyboardType(.decimalPad).multilineTextAlignment(.center).frame(width: 64)
                    .foregroundStyle(Amount.read(text.wrappedValue) == nil ? .red : Color.ink).accessibilityIdentifier(id)
                step("plus", "More: \(title)", text, 1)
            }
        }
    }
    private func step(_ symbol: String, _ label: String, _ text: Binding<String>, _ change: Double) -> some View {
        Button { text.wrappedValue = Amount.number(max(0, (Amount.read(text.wrappedValue) ?? 0) + change)) } label: {
            Image(systemName: symbol).font(.footnote.bold()).foregroundStyle(Color.berry).frame(width: 32, height: 32).background(Color.petal, in: Circle())
        }.buttonStyle(.borderless).accessibilityLabel(label)
    }
    /// Words used before, to tap instead of typing.
    @ViewBuilder private func suggestions(_ words: [String], _ field: WritableKeyPath<Thing, String>) -> some View {
        let typed = thing[keyPath: field]
        let left = words.filter { $0 != typed && (typed.isEmpty || $0.localizedCaseInsensitiveContains(typed) || words.contains(typed)) }.prefix(12)
        if !left.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(Array(left), id: \.self) { word in
                        Button(word) { thing[keyPath: field] = word }.font(.footnote.weight(.medium)).foregroundStyle(Color.berry)
                            .padding(.horizontal, 12).padding(.vertical, 7).background(Color.petal, in: Capsule())
                    }
                }.buttonStyle(.borderless)
            }
        }
    }
    private func merged(_ first: [String], _ rest: [String]) -> [String] { first + rest.filter { !first.contains($0) } }
    private var months: [Int] {
        let usual = [3, 6, 9, 12, 18, 24, 30, 36]
        guard let lasts = thing.lasts, !usual.contains(lasts) else { return usual }
        return (usual + [lasts]).sorted()
    }
    @ViewBuilder private func date(_ title: String, _ field: WritableKeyPath<Thing, Date?>) -> some View {
        Toggle(title, isOn: Binding(get: { thing[keyPath: field] != nil }, set: { thing[keyPath: field] = $0 ? .now : nil }))
        if let date = thing[keyPath: field] {
            DatePicker("Date", selection: Binding(get: { date }, set: { thing[keyPath: field] = $0 }), displayedComponents: .date)
        }
    }
}
