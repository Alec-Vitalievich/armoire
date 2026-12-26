import ImageIO
import PhotosUI
import SwiftUI

/// Keeps the photos as files next to the list of items.
@MainActor final class PhotoBox {
    let folder: URL
    private let ready = NSCache<NSString, UIImage>()
    init(folder: URL) {
        self.folder = folder
        ready.countLimit = 200
    }

    func write(_ data: Data, _ name: String) throws {
        try data.write(to: folder.appending(path: name), options: [.atomic, .completeFileProtectionUnlessOpen])
        ready.removeAllObjects()
    }
    /// Makes a photo small enough to keep, saves it and returns its name.
    func keep(_ data: Data) async throws -> String {
        let small = await Task.detached(priority: .userInitiated) {
            Self.shrink(data as CFData, 1100)?.jpegData(compressionQuality: 0.75)
        }.value
        guard let small else { throw CocoaError(.fileReadCorruptFile) }
        let name = UUID().uuidString + ".jpg"
        try write(small, name)
        return name
    }
    func picture(_ name: String, size: CGFloat) async -> UIImage? {
        let key = "\(name) \(Int(size))" as NSString
        if let made = ready.object(forKey: key) { return made }
        let url = folder.appending(path: name)
        let made = await Task.detached(priority: .userInitiated) {
            (try? Data(contentsOf: url)).flatMap { Self.shrink($0 as CFData, size * 3) }
        }.value
        if let made { ready.setObject(made, forKey: key) }
        return made
    }
    /// Deletes photos no item uses, such as those of deleted items. Runs when the app opens.
    func tidy(keeping used: Set<String>) {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for name in files where ArmoireBackup.isPhotoName(name) && !used.contains(name) {
            try? FileManager.default.removeItem(at: folder.appending(path: name))
        }
    }
    private nonisolated static func shrink(_ data: CFData, _ side: CGFloat) -> UIImage? {
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                       kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: side] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        return UIImage(cgImage: image)
    }
}

/// An item’s own photo, or its category’s picture.
struct ThingPicture: View {
    @Environment(Cupboard.self) private var cupboard
    let photo: String?
    let drawer: UUID
    var size: CGFloat = 54
    @State private var image: UIImage?
    var body: some View {
        Group {
            if let image, photo != nil {
                Image(uiImage: image).resizable().scaledToFill().frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.26)).accessibilityHidden(true)
            } else {
                Picture(name: cupboard.stock.drawer(drawer)?.picture ?? "box", size: size)
            }
        }.task(id: photo) {
            guard let photo else { return image = nil }
            image = await cupboard.photos.picture(photo, size: size)
        }
    }
}

struct Camera: UIViewControllerRepresentable {
    let taken: (Data) -> Void
    @Environment(\.dismiss) private var dismiss
    static var isThere: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    final class Helper: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let camera: Camera
        init(_ camera: Camera) { self.camera = camera }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let data = (info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.9) { camera.taken(data) }
            camera.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { camera.dismiss() }
    }
    func makeCoordinator() -> Helper { Helper(self) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}
}
