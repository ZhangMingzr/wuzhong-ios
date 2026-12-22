import SwiftUI
import UIKit

// 贴图加载：bundle 根目录的 jpg 用显式路径读，避免 UIImage(named:) 只认 png 取不到图
enum Art {
    private static var cache: [String: UIImage] = [:]
    private static let lock = NSLock()

    static func ui(_ name: String) -> UIImage? {
        lock.lock(); defer { lock.unlock() }
        if let c = cache[name] { return c }
        // 与安卓 loadCard 一致的别名：牌 id 与贴图文件名不同的两张
        let alias = ["502jiaoshui": "n502jiaoshui",
                     "naichabing": "mixuebingbingnaicha"]
        let resolve = alias[name] ?? name
        var img: UIImage? = nil
        for ext in ["jpg", "png", "jpeg"] {
            if let url = Bundle.main.url(forResource: resolve, withExtension: ext),
               let d = try? Data(contentsOf: url), let i = UIImage(data: d) {
                img = i; break
            }
        }
        if img == nil { img = UIImage(named: resolve) }
        if let i = img { cache[name] = i; NSLog("[ART] \(name) -> \(resolve) \(i.size)"); return i }
        NSLog("[ART] \(name) MISS")
        return img
    }

    static func image(_ name: String) -> Image? {
        guard let ui = ui(name) else { return nil }
        return Image(uiImage: ui)
    }
}
