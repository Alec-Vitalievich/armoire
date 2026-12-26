import SwiftUI

extension Color {
    // Berry for text and icons. Use berryFill behind white text.
    static var berry: Color { Color(light: 0xA94058, dark: 0xFF9DAE) }
    static var berryFill: Color { Color(light: 0xA94058, dark: 0xA94058) }
    static var ink: Color { Color(light: 0x4A2C22, dark: 0xFBEFE8) }
    static var muted: Color { Color(light: 0x7D6257, dark: 0xCDB3A6) }
    static var paper: Color { Color(light: 0xFFFAF3, dark: 0x1E1512) }
    static var surface: Color { Color(light: 0xFFFFFF, dark: 0x2C201C) }
    static var petal: Color { Color(light: 0xFBE6E4, dark: 0x46302D) }
    static var edge: Color { Color(light: 0xF0E0D4, dark: 0x553F37) }
    static var shade: Color { Color(light: 0x4A2C22, dark: 0x000000) }
    /// The pictures have dark pencil lines, so they stay on a light tile.
    static var tile: Color { Color(light: 0xFDF0E8, dark: 0xF3DDD3) }
}

enum Appearance: String, CaseIterable {
    case automatic = "Automatic", light = "Light", dark = "Dark"
    static let setting = "appearance"
    var style: UIUserInterfaceStyle {
        switch self {
        case .automatic: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Applies light or dark and the text size to the whole window, so sheets, full-screen covers, alerts
/// and the keyboard follow them too. A sheet that is already open can miss a change back to
/// Automatic with preferredColorScheme.
struct WindowAppearance: UIViewRepresentable {
    let appearance: Appearance
    let size: AppLook.Size
    final class Probe: UIView {
        var style = UIUserInterfaceStyle.unspecified
        var steps = 0
        override init(frame: CGRect) {
            super.init(frame: frame)
            NotificationCenter.default.addObserver(self, selector: #selector(sizeChanged), name: UIContentSizeCategory.didChangeNotification, object: nil)
        }
        required init?(coder: NSCoder) { fatalError("Not used in a storyboard") }
        @objc private func sizeChanged() { apply() }
        func apply() {
            guard let window else { return }
            if window.overrideUserInterfaceStyle != style { window.overrideUserInterfaceStyle = style }
            guard steps != 0 else {
                if window.traitOverrides.contains(UITraitPreferredContentSizeCategory.self) {
                    window.traitOverrides.remove(UITraitPreferredContentSizeCategory.self)
                }
                return
            }
            // The app’s own value is the phone’s setting, without this change.
            let phone = UIApplication.shared.preferredContentSizeCategory
            let sizes: [UIContentSizeCategory] = [.extraSmall, .small, .medium, .large, .extraLarge, .extraExtraLarge, .extraExtraExtraLarge,
                .accessibilityMedium, .accessibilityLarge, .accessibilityExtraLarge, .accessibilityExtraExtraLarge, .accessibilityExtraExtraExtraLarge]
            let index = (sizes.firstIndex(of: phone) ?? 3) + steps
            window.traitOverrides.preferredContentSizeCategory = sizes[min(sizes.count - 1, max(0, index))]
        }
        override func didMoveToWindow() {
            super.didMoveToWindow()
            apply()
        }
    }
    func makeUIView(context: Context) -> Probe {
        let view = Probe()
        view.isUserInteractionEnabled = false
        view.style = appearance.style
        view.steps = size.steps
        return view
    }
    func updateUIView(_ view: Probe, context: Context) {
        view.style = appearance.style
        view.steps = size.steps
        // Wait until SwiftUI has finished this update before changing the window.
        DispatchQueue.main.async { view.apply() }
    }
}

/// Gives the whole app the chosen lettering, text size, accent colour and light or dark.
struct Dressed<Content: View>: View {
    let appearance: Appearance
    @ViewBuilder var content: () -> Content
    var body: some View {
        content()
            .fontDesign(LookStore.shared.look.text.design)
            .tint(Color.berry)
            .background(WindowAppearance(appearance: appearance, size: LookStore.shared.look.size))
    }
}

extension Font {
    /// Text with a fixed size. It follows the text size in Settings.
    static func fixed(_ size: CGFloat, _ weight: Weight, _ design: Design? = nil) -> Font {
        .system(size: size * LookStore.shared.look.size.factor, weight: weight, design: design)
    }
}

extension View {
    /// Makes a menu again when the colour changes. An open page would keep its value in the old colour.
    func recoloured() -> some View {
        let look = LookStore.shared.look
        return self.id("\(look.theme.rawValue) \(look.custom ?? 0)")
    }
    /// A heading, in its own lettering or the same as the text.
    func display(_ size: CGFloat) -> some View {
        let look = LookStore.shared.look
        let design = look.headings == .original ? Font.Design.serif : .chosen(or: .default)
        return self.font(.fixed(size, .semibold, design)).fontDesign(design)
    }
    func panel(_ padding: CGFloat = 16, radius: CGFloat = 21, fill: Color = .surface) -> some View {
        self.padding(padding)
            .background(fill, in: RoundedRectangle(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Color.edge.opacity(0.85), lineWidth: 0.8))
            .shadow(color: .shade.opacity(0.028), radius: 6, y: 3)
    }
    func capsuleButton(solid: Bool = true) -> some View {
        self.font(.fixed(15, .bold, .chosen(or: .rounded)))
            .foregroundStyle(solid ? .white : Color.berry)
            .padding(.horizontal, 18).frame(minHeight: 46)
            .background(solid ? Color.berryFill : Color.petal, in: Capsule())
    }
    func contentWidth(_ max: CGFloat = 730) -> some View {
        self.frame(maxWidth: max).padding(.horizontal, 20).frame(maxWidth: .infinity)
    }
    func sheetTheme() -> some View {
        self.tint(Color.berry)
            .foregroundStyle(Color.ink)
            .presentationBackground(Color.paper)
    }
    /// Gives form and list rows the app’s dark colour. Light mode keeps the system’s white rows.
    func warmRows(_ scheme: ColorScheme) -> some View {
        self.listRowBackground(scheme == .dark ? Color.surface : nil)
    }
}

/// One of the hand-drawn pictures.
struct Picture: View {
    let name: String
    var size: CGFloat = 54
    static let all = ["skincare", "cleanser", "cream", "mask", "sun", "perfume", "bath", "makeup", "lips", "eyes", "nails", "brushes", "hair", "shampoo", "styling", "bow", "jewellery", "sewing", "fabric", "thread", "buttons", "pins", "scissors", "pattern", "knitting", "yarn", "needles", "hook", "paint", "candle", "medicine", "bag", "basket", "box", "armoire"]
    var body: some View {
        // A picture from a later version falls back to the box.
        Image(Self.all.contains(name) ? name : "box").resizable().scaledToFit()
            .padding(size * 0.1).frame(width: size, height: size)
            .background(Color.tile, in: RoundedRectangle(cornerRadius: size * 0.26))
            .accessibilityHidden(true)
    }
}

struct Chip: View {
    let text: String
    let symbol: String
    var body: some View {
        Label(text, systemImage: symbol).font(.caption.weight(.semibold)).foregroundStyle(Color.berry)
            .labelStyle(.titleAndIcon).padding(.horizontal, 8).padding(.vertical, 3).background(Color.petal, in: Capsule())
    }
}

struct Empty: View {
    let title: String
    let text: String
    var picture = "armoire"
    var body: some View {
        VStack(spacing: 10) {
            Image(picture).resizable().scaledToFit().frame(height: 130).padding(12)
                .background(Color.tile, in: RoundedRectangle(cornerRadius: 34)).accessibilityHidden(true)
            Text(title).display(22)
            Text(text).font(.subheadline).foregroundStyle(Color.muted)
        }.multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.vertical, 26)
    }
}

/// Lays short buttons out in rows.
struct Flow: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let places = place(subviews, proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? places.map(\.maxX).max() ?? 0, height: places.map(\.maxY).max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, place(subviews, bounds.width)) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }
    private func place(_ views: Subviews, _ width: CGFloat) -> [CGRect] {
        var x: CGFloat = 0, y: CGFloat = 0, tall: CGFloat = 0
        return views.map { view in
            var size = view.sizeThatFits(.unspecified)
            size.width = min(size.width, width)
            if x > 0 && x + size.width > width {
                x = 0
                y += tall + spacing
                tall = 0
            }
            defer {
                x += size.width + spacing
                tall = max(tall, size.height)
            }
            return CGRect(origin: CGPoint(x: x, y: y), size: size)
        }
    }
}
