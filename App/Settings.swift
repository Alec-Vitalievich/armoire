import SwiftUI
import UniformTypeIdentifiers

struct BackupFile: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct SettingsScreen: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Appearance.setting) private var appearance = Appearance.automatic
    @State private var file: BackupFile?
    @State private var saving = false
    @State private var opening = false
    @State private var message: String?
    @State private var incoming: ArmoireBackup?
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(Appearance.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.accessibilityIdentifier("appearancePicker").recoloured()
                    NavigationLink("Colours and fonts") { LookScreen() }.accessibilityIdentifier("lookSettings")
                }.warmRows(scheme)
                Section("Reminders") {
                    ReminderRows()
                    Text("Armoire goes by each item’s use-by date, or how long it lasts after opening. It reminds you ahead of time and again on the day.").font(.footnote).foregroundStyle(Color.muted)
                }.warmRows(scheme)
                Section("Your data") {
                    Text("Your items and photos stay on this device. To move them to another one, export a backup and import it there.").font(.subheadline)
                    Button("Export backup", systemImage: "square.and.arrow.up") {
                        do {
                            file = BackupFile(data: try cupboard.backup()())
                            saving = true
                        } catch { message = error.localizedDescription }
                    }
                    Button("Import backup", systemImage: "square.and.arrow.down") { opening = true }
                }.warmRows(scheme)
                Section {
                    NavigationLink { DeletedScreen() } label: { LabeledContent("Recently deleted", value: "\(cupboard.stock.deleted.count)") }.accessibilityIdentifier("deleted")
                }.warmRows(scheme)
                Section("Automatic backups") {
                    AutoBackupRows()
                    Text("Pick a folder once, such as one in iCloud Drive. A copy with your photos is saved there when you leave Armoire, and the last 7 days are kept. Anyone who can open that folder can read them.").font(.footnote).foregroundStyle(Color.muted)
                }.warmRows(scheme)
            }.scrollContentBackground(.hidden).background(Color.paper)
            .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
            .fileExporter(isPresented: $saving, document: file, contentType: .json, defaultFilename: "Armoire backup") { result in
                file = nil
                if case .failure(let error) = result { message = error.localizedDescription }
            }
            .fileImporter(isPresented: $opening, allowedContentTypes: [.json]) { result in
                do {
                    let url = try result.get(), scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    incoming = try ArmoireBackup.read(Data(contentsOf: url))
                } catch { message = "Couldn’t open a valid Armoire backup. \(error.localizedDescription)" }
            }
            .alert("Replace what’s here?", isPresented: Binding(get: { incoming != nil }, set: { if !$0 { incoming = nil } }), presenting: incoming) { backup in
                Button("Replace", role: .destructive) {
                    do { try cupboard.restore(backup) } catch { message = error.localizedDescription }
                }
                Button("Cancel", role: .cancel) {}
            } message: { backup in
                Text("The backup has \(counted(backup.stock.things.count, "item")) in \(counted(backup.stock.drawers.count, "category", "categories")). It replaces all \(counted(cupboard.stock.things.count, "item")) on this device.")
            }
            .alert("Backup", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("OK") {} } message: { Text(message ?? "") }
        }.sheetTheme()
    }
}

/// Changes show straight away, here and in the rest of the app.
struct LookScreen: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        @Bindable var store = LookStore.shared
        Form {
            Section("Colour") {
                ThemeGrid(accent: 0xA94058).padding(.vertical, 6)
                ColorPicker("Choose my own colour", selection: .customLook, supportsOpacity: false)
                Text("Shades are worked out for you, so words stay easy to read. The drawings keep their own colours.").font(.footnote).foregroundStyle(Color.muted)
            }.warmRows(scheme)
            Section("Lettering") {
                Picker("Text", selection: $store.look.text) {
                    ForEach(AppLook.Lettering.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.accessibilityIdentifier("textFont").recoloured()
                Picker("Headings", selection: $store.look.headings) {
                    Text("Book").tag(AppLook.Headings.original)
                    Text("Match the text").tag(AppLook.Headings.matching)
                }.recoloured()
            }.warmRows(scheme)
            Section {
                Picker("Text size", selection: $store.look.size) {
                    ForEach(AppLook.Size.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).labelsHidden()
            } header: { Text("Text size") } footer: { Text("Standard follows the text size on your device.") }.warmRows(scheme)
            Section {
                Button("Back to the original look") { store.look = AppLook() }.disabled(store.look == AppLook())
            }.warmRows(scheme)
        }.scrollContentBackground(.hidden).background(Color.paper)
        .navigationTitle("Colours and fonts").navigationBarTitleDisplayMode(.inline)
    }
}
