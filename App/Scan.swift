import AVFoundation
import SwiftUI

/// Reads a barcode with the camera, or one typed by hand, and shows what it belongs to.
/// Everything happens on the device: no product names are looked up anywhere.
struct ScanScreen: View {
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.dismiss) private var dismiss
    /// Takes the barcode for an item that’s being edited, instead of showing what has it.
    var picked: ((String) -> Void)?
    @State private var code: String?
    @State private var access = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var light = false
    @State private var typed = ""
    @State private var wrong = false
    @State private var adding: Thing?
    @State private var matching = false
    @State private var found = 0
    private let camera = AVCaptureDevice.default(for: .video)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let code { result(code) } else { finder }
                }.contentWidth(560).padding(.vertical, 12)
            }
            .buttonStyle(.plain).background(Color.paper).scrollDismissesKeyboard(.interactively)
            .navigationTitle("Scan a barcode").toolbarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(picked == nil ? "Done" : "Cancel") { dismiss() } } }
            .places()
        }
        .sensoryFeedback(.success, trigger: found)
        .sheet(item: $adding) { ThingEditor(thing: $0, isNew: true) }
        .sheet(isPresented: $matching) { if let code { MatchScreen(code: code) } }
        .task {
            guard camera != nil, access == .notDetermined else { return }
            _ = await AVCaptureDevice.requestAccess(for: .video)
            access = AVCaptureDevice.authorizationStatus(for: .video)
        }
        .sheetTheme()
    }

    // MARK: Looking for one

    @ViewBuilder private var finder: some View {
        if camera != nil && access == .authorized {
            CodeCamera(light: light) { use($0) }
                .frame(height: 300).clipShape(RoundedRectangle(cornerRadius: 24))
                .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.85), lineWidth: 2).padding(.horizontal, 36).padding(.vertical, 84) }
                .overlay(alignment: .bottomTrailing) {
                    if camera?.hasTorch == true {
                        Button { light.toggle() } label: {
                            Image(systemName: light ? "flashlight.on.fill" : "flashlight.off.fill").foregroundStyle(.white)
                                .frame(width: 44, height: 44).background(.black.opacity(0.5), in: Circle()).padding(12)
                        }.accessibilityLabel(light ? "Turn the light off" : "Turn the light on")
                    }
                }
                .accessibilityElement(children: .contain).accessibilityLabel("Camera")
            Text("Hold the barcode inside the frame.").font(.subheadline).foregroundStyle(Color.muted)
        } else if camera != nil && access != .notDetermined {
            Empty(title: "The camera is off", text: "To scan, allow the camera for Armoire in the Settings app. You can also type the number.", picture: "basket")
            if let url = URL(string: UIApplication.openSettingsURLString) {
                Link(destination: url) { Label("Open Settings", systemImage: "gearshape").capsuleButton(solid: false) }
            }
        } else if camera == nil {
            Empty(title: "No camera here", text: "You can type the number under the barcode instead.", picture: "basket")
        }
        VStack(alignment: .leading, spacing: 10) {
            Text("Or type the number").font(.subheadline.weight(.semibold))
            Beside(spacing: 10) {
                TextField("Under the barcode", text: $typed).keyboardType(.numberPad).accessibilityIdentifier("typedCode")
                    .padding(.horizontal, 14).padding(.vertical, 11).background(Color.paper, in: RoundedRectangle(cornerRadius: 14))
                    .onChange(of: typed) { wrong = false }
                Button {
                    if let code = Barcode.typed(typed) { use(code) } else { wrong = true }
                } label: { Text("Use").capsuleButton() }.accessibilityLabel("Use this number").disabled(typed.isEmpty).opacity(typed.isEmpty ? 0.5 : 1)
            }
            if wrong { Text("That doesn’t look like a whole barcode number. Check each digit, including the small ones at the ends.").font(.footnote).foregroundStyle(Color.berry).accessibilityIdentifier("wrongCode") }
        }.frame(maxWidth: .infinity, alignment: .leading).panel()
    }
    private func use(_ new: String) {
        found += 1
        light = false
        if let picked {
            picked(new)
            dismiss()
        } else {
            typed = ""
            withAnimation(.snappy) { code = new }
        }
    }

    // MARK: What it belongs to

    @ViewBuilder private func result(_ code: String) -> some View {
        let things = cupboard.stock.with(code), wanted = Set(cupboard.toBuy.map(\.id))
        Text(code).font(.footnote.monospaced()).foregroundStyle(Color.muted).accessibilityLabel("Barcode \(code)")
        if things.isEmpty {
            Empty(title: "Not in Armoire yet", text: "Add it once, and Armoire knows it the next time you scan it.", picture: "basket")
            if let likely = cupboard.stock.likelyDrawer {
                Button {
                    var thing = Thing(in: likely)
                    thing.codes = [code]
                    adding = thing
                } label: { Label("Add a new item", systemImage: "plus").capsuleButton() }
            }
            if !cupboard.stock.things.isEmpty {
                Button { matching = true } label: { Label("It’s something I have", systemImage: "link").capsuleButton(solid: false) }
            }
        }
        ForEach(things) { thing in
            ThingRow(thing: thing, showsPlace: true)
            if wanted.contains(thing.id) {
                Button { withAnimation(.snappy) { cupboard.tick(thing) } } label: { Label("Tick off my shopping list", systemImage: "checkmark.circle").capsuleButton() }
                    .accessibilityIdentifier("tick-" + thing.name)
            }
        }
        Button { withAnimation(.snappy) { self.code = nil } } label: {
            Label("Scan another", systemImage: "barcode.viewfinder").capsuleButton(solid: false)
        }.padding(.top, 6)
    }
}

/// Chooses which item a new barcode belongs to.
struct MatchScreen: View {
    @Environment(Cupboard.self) private var cupboard
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var type
    let code: String
    @State private var text = ""
    var body: some View {
        let stock = cupboard.stock
        NavigationStack {
            List(Stock.sorted(stock.search(text), .name)) { thing in
                Button {
                    cupboard.stock.change(thing.id) { $0.addCode(code) }
                    dismiss()
                } label: {
                    HStack(spacing: 12) {
                        if !type.isAccessibilitySize { ThingPicture(photo: thing.photo, drawer: thing.drawer, size: 40) }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(thing.name).fontWeight(.semibold)
                            Text([thing.subtitle, stock.pathName(thing.drawer)].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption).foregroundStyle(Color.muted)
                        }
                        Spacer(minLength: 0)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).warmRows(scheme).accessibilityElement(children: .combine).accessibilityIdentifier("match-" + thing.name)
            }
            .scrollContentBackground(.hidden).background(Color.paper)
            .searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always), prompt: "Name, brand, shade or place")
            .navigationTitle("Which one is it?").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }.sheetTheme()
    }
}

/// The camera’s picture. It gives one barcode, then waits to be made again.
struct CodeCamera: UIViewRepresentable {
    var light: Bool
    let found: (String) -> Void

    func makeUIView(context: Context) -> Finder {
        let view = Finder(found: found)
        view.start()
        return view
    }
    func updateUIView(_ view: Finder, context: Context) { view.shine(light) }
    static func dismantleUIView(_ view: Finder, coordinator: ()) { view.stop() }

    final class Finder: UIView, AVCaptureMetadataOutputObjectsDelegate {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        private var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
        private let session = AVCaptureSession()
        private let queue = DispatchQueue(label: "studio.armoire.scan")
        private let device: AVCaptureDevice?
        private let found: (String) -> Void
        private var turning: AVCaptureDevice.RotationCoordinator?
        private var watching: NSKeyValueObservation?
        private var last: String?
        private var done = false

        init(found: @escaping (String) -> Void) {
            self.found = found
            // The ones with several lenses change lens by themselves for something held close.
            device = AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInTripleCamera, .builtInDualWideCamera, .builtInWideAngleCamera], mediaType: .video, position: .back).devices.first
                ?? AVCaptureDevice.default(for: .video)
            super.init(frame: .zero)
            backgroundColor = .black
            preview.videoGravity = .resizeAspectFill
            preview.session = session
        }
        required init?(coder: NSCoder) { nil }

        func start() {
            guard let device else { return }
            queue.async { [self] in
                let output = AVCaptureMetadataOutput()
                session.beginConfiguration()
                guard let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input), session.canAddOutput(output) else {
                    session.commitConfiguration()
                    return
                }
                session.addInput(input)
                session.addOutput(output)
                output.setMetadataObjectsDelegate(self, queue: .main)
                let kinds: [AVMetadataObject.ObjectType] = [.ean13, .ean8, .upce, .itf14, .code128, .code39, .gs1DataBar, .gs1DataBarExpanded]
                output.metadataObjectTypes = kinds.filter(output.availableMetadataObjectTypes.contains)
                session.commitConfiguration()
                if (try? device.lockForConfiguration()) != nil {
                    if let usual = device.virtualDeviceSwitchOverVideoZoomFactors.first { device.videoZoomFactor = min(CGFloat(usual.doubleValue), device.maxAvailableVideoZoomFactor) }
                    if device.isAutoFocusRangeRestrictionSupported { device.autoFocusRangeRestriction = .near }
                    if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
                    device.unlockForConfiguration()
                }
                session.startRunning()
                DispatchQueue.main.async { [weak self] in self?.keepUpright(device) }
            }
        }
        func stop() {
            done = true
            watching = nil
            queue.async { [session] in if session.isRunning { session.stopRunning() } }
        }
        func shine(_ on: Bool) {
            guard let device, device.hasTorch, (device.torchMode == .on) != on else { return }
            queue.async {
                guard device.isTorchAvailable, (try? device.lockForConfiguration()) != nil else { return }
                device.torchMode = on ? .on : .off
                device.unlockForConfiguration()
            }
        }
        /// An iPad can be held any way round.
        private func keepUpright(_ device: AVCaptureDevice) {
            guard !done else { return }
            let turning = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: preview)
            self.turning = turning
            watching = turning.observe(\.videoRotationAngleForHorizonLevelPreview, options: [.initial, .new]) { [weak self] turning, _ in
                let angle = turning.videoRotationAngleForHorizonLevelPreview
                DispatchQueue.main.async {
                    guard let line = self?.preview.connection, line.isVideoRotationAngleSupported(angle) else { return }
                    line.videoRotationAngle = angle
                }
            }
        }
        func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject], from connection: AVCaptureConnection) {
            func away(_ object: AVMetadataObject) -> CGFloat { hypot(object.bounds.midX - 0.5, object.bounds.midY - 0.5) }
            let codes = objects.compactMap { $0 as? AVMetadataMachineReadableCodeObject }.sorted { away($0) < away($1) }
            guard !done, let text = codes.first?.stringValue, let code = Barcode.tidy(text) else { return }
            // Seen twice in a row, so that a blurred one isn’t taken.
            guard code == last else { return last = code }
            done = true
            found(code)
        }
    }
}
