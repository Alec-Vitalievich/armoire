import SwiftUI

/// Inside a category: its subcategories, then everything in them.
struct DrawerScreen: View {
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    let id: UUID
    @AppStorage("order") private var order = Order.name
    @State private var adding: Thing?
    @State private var editing: Drawer?
    @State private var arranging = false
    @State private var deleting = false
    @State private var several = false
    @State private var choosing = false
    var body: some View {
        // Empty for the moment it takes to leave after deleting it.
        if let drawer = cupboard.stock.drawer(id) { page(drawer) } else { Color.paper.ignoresSafeArea() }
    }
    private func page(_ drawer: Drawer) -> some View {
        let stock = cupboard.stock, children = stock.children(id), family = stock.family(id)
        let filled = family.filter { !stock.things(in: $0.id).isEmpty }
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    let above = stock.pathName(drawer.parent)
                    if !above.isEmpty { Text(above).font(.footnote.weight(.semibold)).foregroundStyle(Color.berry) }
                    Text(drawer.name).display(31).accessibilityAddTraits(.isHeader)
                }.padding(.bottom, 4)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: type.isAccessibilitySize ? 280 : 96), spacing: 10)], spacing: 10) {
                    ForEach(children) { DrawerCard(drawer: $0, editing: $editing, small: true) }
                    Button { editing = Drawer("", drawer.picture, in: id) } label: {
                        VStack(spacing: 6) {
                            Image(systemName: "plus").font(.title3.weight(.medium))
                            Text("Subcategory").font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                        }.foregroundStyle(Color.berry).frame(maxWidth: .infinity, minHeight: children.isEmpty ? 64 : 122)
                            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color.berry.opacity(0.45), style: .init(lineWidth: 1.3, dash: [5, 5])))
                            .contentShape(Rectangle())
                    }.accessibilityLabel("New subcategory")
                }
                if filled.isEmpty {
                    Empty(title: "Nothing here yet", text: "Add what you keep in \(drawer.name).", picture: Picture.all.contains(drawer.picture) ? drawer.picture : "box")
                }
                ForEach(filled) { group in
                    if group.id != id || filled.count > 1 {
                        // Leaves out the part of the path that every heading here shares.
                        let names = stock.path(group.id).drop { $0.id != id }.dropFirst().map(\.name)
                        Text(names.isEmpty ? drawer.name : names.joined(separator: " › ")).font(.headline).padding(.top, 12).accessibilityAddTraits(.isHeader)
                    } else {
                        Color.clear.frame(height: 4)
                    }
                    ForEach(Stock.sorted(stock.things(in: group.id), order)) { ThingRow(thing: $0) }
                }
                Button { adding = Thing(in: id) } label: {
                    Label("Add item", systemImage: "plus").capsuleButton()
                }.frame(maxWidth: .infinity).padding(.top, 14)
                Button { several = true } label: {
                    Label("Add several", systemImage: "list.bullet").capsuleButton(solid: false)
                }.frame(maxWidth: .infinity)
            }.contentWidth().padding(.bottom, 24)
        }
        .buttonStyle(.plain).background(Color.paper).toolbarTitleDisplayMode(.inline)
        .toolbar {
            Menu("More", systemImage: "ellipsis.circle") {
                Button("Edit category", systemImage: "pencil") { editing = drawer }
                if !filled.isEmpty { Button("Choose items", systemImage: "checklist") { choosing = true } }
                if children.count > 1 { Button("Arrange subcategories", systemImage: "arrow.up.arrow.down") { arranging = true } }
                Picker("Sort items", systemImage: "line.3.horizontal.decrease", selection: $order) {
                    ForEach(Order.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.menu)
                Button("Delete category", systemImage: "trash", role: .destructive) { deleting = true }
            }
        }
        .sheet(item: $adding) { ThingEditor(thing: $0, isNew: true) }
        .sheet(item: $editing) { DrawerEditor(drawer: $0) }
        .sheet(isPresented: $arranging) { ArrangeScreen(parent: id) }
        .sheet(isPresented: $several) { SeveralScreen(drawer: id) }
        .sheet(isPresented: $choosing) { ChooseScreen(filled.flatMap { Stock.sorted(stock.things(in: $0.id), order) }.map(\.id)) }
        .alert("Delete “\(drawer.name)”?", isPresented: $deleting) {
            let own = stock.things(in: id).count, all = stock.inside(id).count
            if let parent = stock.drawer(drawer.parent), all + children.count > 0 {
                Button("Move contents to \(parent.name)") { leave { $0.remove(id, movingTo: parent.id) } }
            } else if own == 0 && !children.isEmpty {
                Button("Keep the subcategories") { leave { $0.remove(id, movingTo: nil) } }
            }
            Button(all == 0 ? "Delete" : "Delete with " + counted(all, "item"), role: .destructive) { leave { $0.removeAll(id) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(stock.inside(id).isEmpty && children.isEmpty ? "It’s empty." : "It holds \(counted(stock.inside(id).count, "item")) and \(counted(family.count - 1, "subcategory", "subcategories")). You can bring deleted items back from Settings for \(Deleted.days) days.")
        }
    }
    private func leave(_ work: (inout Stock) -> Void) {
        work(&cupboard.stock)
        dismiss()
    }
}

struct DrawerEditor: View {
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State var drawer: Drawer
    @FocusState private var typing: Bool
    private var name: String { drawer.name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var body: some View {
        let isNew = cupboard.stock.drawer(drawer.id) == nil
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $drawer.name).focused($typing).accessibilityIdentifier("drawerName")
                    NavigationLink {
                        DrawerPicker(title: "Inside", choice: $drawer.parent, moving: drawer.id)
                    } label: { LabeledContent("Inside", value: drawer.parent == nil ? "Nothing" : cupboard.stock.pathName(drawer.parent)) }
                } footer: { Text("Put it inside another category to make it a subcategory.") }.warmRows(scheme)
                Section("Picture") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 10)], spacing: 10) {
                        ForEach(Picture.all, id: \.self) { picture in
                            let chosen = drawer.picture == picture
                            Button { drawer.picture = picture } label: {
                                Picture(name: picture, size: 64)
                                    .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(Color.berry, lineWidth: chosen ? 3 : 0))
                            }.accessibilityLabel(picture).accessibilityAddTraits(chosen ? .isSelected : [])
                        }
                    }.buttonStyle(.plain).padding(.vertical, 6)
                }.warmRows(scheme)
            }.scrollContentBackground(.hidden).background(Color.paper).scrollDismissesKeyboard(.immediately)
            .navigationTitle(isNew ? drawer.parent == nil ? "New category" : "New subcategory" : "Edit category").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        drawer.name = name
                        cupboard.stock.put(drawer)
                        dismiss()
                    }.disabled(name.isEmpty)
                }
            }
            .onAppear { if isNew && drawer.name.isEmpty { typing = true } }
        }.sheetTheme()
    }
}

/// Choose a category from the whole tree.
struct DrawerPicker: View {
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    let title: String
    @Binding var choice: UUID?
    /// The category being moved, which can’t go inside itself. Nothing when choosing for an item.
    var moving: UUID?
    var body: some View {
        List {
            if moving != nil { row("Nothing", nil, 0, nil) }
            ForEach(cupboard.stock.outline(), id: \.drawer.id) { line in
                if moving.map({ cupboard.stock.canMove($0, to: line.drawer.id) }) ?? true {
                    row(line.drawer.name, line.drawer.picture, line.depth, line.drawer.id)
                }
            }
        }.scrollContentBackground(.hidden).background(Color.paper).navigationTitle(title).navigationBarTitleDisplayMode(.inline)
    }
    private func row(_ name: String, _ picture: String?, _ depth: Int, _ id: UUID?) -> some View {
        Button {
            choice = id
            dismiss()
        } label: {
            HStack(spacing: 12) {
                if let picture { Picture(name: picture, size: depth == 0 ? 40 : 32) }
                Text(name).fontWeight(depth == 0 ? .semibold : .regular)
                Spacer()
                if choice == id { Image(systemName: "checkmark").foregroundStyle(Color.berry) }
            }.padding(.leading, CGFloat(min(depth, 5)) * 22).contentShape(Rectangle())
        }.buttonStyle(.plain).warmRows(scheme).accessibilityAddTraits(choice == id ? .isSelected : []).accessibilityIdentifier("pick-" + name)
    }
}

struct ArrangeScreen: View {
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    let parent: UUID?
    var body: some View {
        NavigationStack {
            List {
                ForEach(cupboard.stock.children(parent)) { drawer in
                    HStack(spacing: 12) {
                        Picture(name: drawer.picture, size: 40)
                        Text(drawer.name)
                    }.warmRows(scheme)
                }.onMove { from, to in
                    var order = cupboard.stock.children(parent).map(\.id)
                    order.move(fromOffsets: from, toOffset: to)
                    cupboard.stock.arrange(parent, order)
                }
            }.environment(\.editMode, .constant(.active)).scrollContentBackground(.hidden).background(Color.paper)
            .navigationTitle("Drag to arrange").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }.sheetTheme()
    }
}
