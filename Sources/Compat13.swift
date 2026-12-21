import SwiftUI
import UIKit
import Combine

// =====================================================================
// iOS 13 兼容层
// 目标：把部署版本压到 iOS 13（SwiftUI 能跑的最低版本），
// 这里把 iOS 14 / 15 才有的 API 换成 13 能编译、能跑的等价实现。
// =====================================================================

// MARK: - @AppStorage 的 iOS 13 版

protocol UDStorable13 {
    static func read13(_ d: UserDefaults, _ k: String) -> Self?
    func write13(_ d: UserDefaults, _ k: String)
}

extension Bool: UDStorable13 {
    static func read13(_ d: UserDefaults, _ k: String) -> Bool? {
        d.object(forKey: k) == nil ? nil : d.bool(forKey: k)
    }
    func write13(_ d: UserDefaults, _ k: String) { d.set(self, forKey: k) }
}

extension Int: UDStorable13 {
    static func read13(_ d: UserDefaults, _ k: String) -> Int? {
        d.object(forKey: k) == nil ? nil : d.integer(forKey: k)
    }
    func write13(_ d: UserDefaults, _ k: String) { d.set(self, forKey: k) }
}

extension Double: UDStorable13 {
    static func read13(_ d: UserDefaults, _ k: String) -> Double? {
        d.object(forKey: k) == nil ? nil : d.double(forKey: k)
    }
    func write13(_ d: UserDefaults, _ k: String) { d.set(self, forKey: k) }
}

extension String: UDStorable13 {
    static func read13(_ d: UserDefaults, _ k: String) -> String? { d.string(forKey: k) }
    func write13(_ d: UserDefaults, _ k: String) { d.set(self, forKey: k) }
}

/// 设置改动后用来触发界面重画的全局对象
final class Settings13Rev: ObservableObject {
    static let shared = Settings13Rev()
    @Published var rev: Int = 0
    private init() {}
}

@propertyWrapper
struct AppStorage<Value: UDStorable13>: DynamicProperty {
    @ObservedObject private var rev = Settings13Rev.shared
    private let key: String
    private let def: Value

    init(wrappedValue: Value, _ key: String) {
        self.key = key
        self.def = wrappedValue
    }

    var wrappedValue: Value {
        get {
            _ = rev.rev // 订阅：任何设置变动都让用到它的界面重算
            return Value.read13(UserDefaults.standard, key) ?? def
        }
        nonmutating set {
            newValue.write13(UserDefaults.standard, key)
            Settings13Rev.shared.rev &+= 1
        }
    }

    var projectedValue: Binding<Value> {
        Binding(get: { self.wrappedValue }, set: { self.wrappedValue = $0 })
    }
}

// MARK: - .overlay { } / .overlay(alignment:) { }（iOS 15）

extension View {
    func overlay13<V: View>(@ViewBuilder _ content: () -> V) -> some View {
        overlay(content())
    }

    func overlay13<V: View>(alignment: Alignment, @ViewBuilder _ content: () -> V) -> some View {
        overlay(content(), alignment: alignment)
    }
}

// MARK: - .onChange(of:)

private struct OnChange13Mod<V: Equatable>: ViewModifier {
    let value: V
    let action: (V) -> Void
    @State private var last: V? = nil
    @State private var ready = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                if !ready { last = value; ready = true }
            }
            .onReceive(Just(value)) { v in
                if !ready { last = v; ready = true; return }
                if let l = last, l == v { return }
                last = v
                action(v)
            }
    }
}

extension View {
    func onChange13<V: Equatable>(of value: V, perform action: @escaping (V) -> Void) -> some View {
        modifier(OnChange13Mod(value: value, action: action))
    }
}

// MARK: - 网格（iOS 13 没有 LazyVGrid）

/// 定列数的网格：列数由调用方按面板宽度给，格子宽度均分。
struct FlowGrid13: View {
    let cells: [AnyView]
    let cols: Int
    let spacing: CGFloat
    var vSpacing: CGFloat? = nil
    var alignTop: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: vSpacing ?? spacing) {
            ForEach(0..<rowCount, id: \.self) { r in
                HStack(alignment: alignTop ? .top : .center, spacing: spacing) {
                    ForEach(0..<cols, id: \.self) { c in
                        let i = r * cols + c
                        if i < cells.count {
                            cells[i].frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            Color.clear.frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        }
    }

    private var rowCount: Int { max(1, (cells.count + cols - 1) / max(1, cols)) }
}

// MARK: - 进度条（iOS 13 没有 ProgressView）

struct ProgressBar13: View {
    var value: Double
    var total: Double
    var tint: Color
    var height: CGFloat = 6
    var track: Color = Color.white.opacity(0.12)

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(tint)
                    .frame(width: max(0, min(1, value / max(1, total))) * g.size.width)
            }
        }
        .frame(height: height)
    }
}

// MARK: - 用 CoreGraphics 画的一层（替掉 iOS 15 的 Canvas）

final class CGCanvasUIView: UIView {
    var drawBlock: ((CGContext, CGSize) -> Void)?
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isUserInteractionEnabled = false
        contentMode = .redraw
    }
    required init?(coder: NSCoder) { fatalError("no nib") }
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        drawBlock?(c, bounds.size)
    }
    func refresh() { setNeedsDisplay() }
}

struct CGCanvas: UIViewRepresentable {
    var tick: Int = 0
    let draw: (CGContext, CGSize) -> Void

    func makeUIView(context: Context) -> CGCanvasUIView {
        let v = CGCanvasUIView()
        v.drawBlock = draw
        return v
    }

    func updateUIView(_ v: CGCanvasUIView, context: Context) {
        v.drawBlock = draw
        v.setNeedsDisplay()
    }
}

// MARK: - 三角形（升段光柱用）

struct Triangle13: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

// MARK: - 动画刷新（iOS 13 没有 TimelineView）

extension View {
    func tickEvery(_ fps: Double, _ action: @escaping () -> Void) -> some View {
        onReceive(Timer.publish(every: 1.0 / fps, on: .main, in: .common).autoconnect()) { _ in
            action()
        }
    }
}

// MARK: - 多行文本输入（iOS 13 没有 TextEditor）

struct TextArea13: UIViewRepresentable {
    @Binding var text: String
    var fontSize: CGFloat = 10

    func makeUIView(context: Context) -> UITextView {
        let tv = UITextView()
        tv.backgroundColor = .clear
        tv.textColor = .white
        tv.font = UIFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        tv.autocapitalizationType = .none
        tv.autocorrectionType = .no
        tv.delegate = context.coordinator
        tv.text = text
        return tv
    }

    func updateUIView(_ tv: UITextView, context: Context) {
        if tv.text != text { tv.text = text }
    }

    func makeCoordinator() -> Coord { Coord(self) }

    final class Coord: NSObject, UITextViewDelegate {
        var parent: TextArea13
        init(_ p: TextArea13) { parent = p }
        func textViewDidChange(_ tv: UITextView) { parent.text = tv.text }
    }
}
