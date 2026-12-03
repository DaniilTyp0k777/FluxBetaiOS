import UIKit

/// Decoded-image cache so bubbles and avatars do not decode Data on every render.
final class ImageStore {
    static let shared = ImageStore()
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 300
    }

    func image(for key: String, data: Data?) -> UIImage? {
        guard let data else { return nil }
        let k = "\(key)#\(data.count)" as NSString
        if let hit = cache.object(forKey: k) { return hit }
        guard let img = UIImage(data: data)?.preparingForDisplay() ?? UIImage(data: data) else { return nil }
        cache.setObject(img, forKey: k)
        return img
    }

    func clear() { cache.removeAllObjects() }

    /// Downscale picked photos before storing them (keeps the store small and scrolling smooth).
    static func downsample(_ data: Data, maxPixel: CGFloat, quality: CGFloat = 0.85) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let longest = max(image.size.width, image.size.height)
        let scale = min(1, maxPixel / max(longest, 1))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let rendered = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return rendered.jpegData(compressionQuality: quality)
    }
}
