import SwiftUI
import UIKit

// 贴图加载：bundle 根目录的 jpg 用显式路径读，避免 UIImage(named:) 只认 png 取不到图
enum Art {
    private static var cache: [String: UIImage] = [:]
    private static let lock = NSLock()

    static func ui(_ name: String) -> UIImage? {
        lock.lock(); defer { lock.unlock() }
        if let c = cache[name] { return c }
        var img: UIImage? = nil
        for ext in ["jpg", "png", "jpeg"] {
            if let url = Bundle.main.url(forResource: name, withExtension: ext),
               let d = try? Data(contentsOf: url), let i = UIImage(data: d) {
                img = i; break
            }
        }
        if img == nil { img = UIImage(named: name) }
        if let i = img { cache[name] = i }
        return img
    }

    static func image(_ name: String) -> Image? {
        guard let ui = ui(name) else { return nil }
        return Image(uiImage: ui)
    }
}
