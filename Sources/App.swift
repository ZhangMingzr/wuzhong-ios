import SwiftUI
import UIKit

@main
struct WuzhongApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    var body: some View {
        NavigationView {
            MenuView()
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .accentColor(Ink.gold)
    }
}

// MARK: - 主菜单

struct MenuView: View {
    var body: some View {
        ZStack {
            menuBackground
            Ink.bg.opacity(0.55).ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 40)

                VStack(spacing: 8) {
                    Text("五中装备牌")
                        .font(.system(size: 40, weight: .heavy))
                        .foregroundColor(Ink.paper)
                        .shadow(color: .black.opacity(0.6), radius: 6, y: 3)
                    Text("iPhone 原生版")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Ink.gold)
                        .tracking(3)
                }

                Spacer(minLength: 32)

                VStack(spacing: 12) {
                    NavigationLink(destination: GalleryView()) {
                        Text("卡牌图鉴")
                    }
                    .buttonStyle(InkButtonStyle(filled: true))

                    NavigationLink(destination: ModeListView()) {
                        Text("开始对局")
                    }
                    .buttonStyle(InkButtonStyle())

                    NavigationLink(destination: SettingsView()) {
                        Text("设置")
                    }
                    .buttonStyle(InkButtonStyle())

                    NavigationLink(destination: AboutView()) {
                        Text("关于")
                    }
                    .buttonStyle(InkButtonStyle())
                }
                .padding(.horizontal, 44)

                Spacer()

                Text("v0.1.0  牌库 \(CardDB.count) 张")
                    .font(.system(size: 11))
                    .foregroundColor(Ink.paper.opacity(0.55))
                    .padding(.bottom, 20)
            }
        }
        .navigationBarHidden(true)
    }

    private var menuBackground: some View {
        Group {
            if let ui = UIImage(named: "menu_bg_classic") {
                Image(uiImage: ui).resizable().scaledToFill()
            } else {
                Ink.bg
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - 模式列表

struct ModeListView: View {
    private let modes: [ModeKind] = [.classic, .cold, .field, .volley, .chaos, .qin, .river, .sanguo, .meeting]

    var body: some View {
        List {
            Section {
                ForEach(modes, id: \.self) { m in
                    NavigationLink(destination: ModeStartView(mode: m)) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(m.title)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(Ink.paper)
                                Text(modeNote(m))
                                    .font(.system(size: 11))
                                    .foregroundColor(Ink.dim)
                            }
                            Spacer()
                            Text(m.minPlayers >= 6 ? "6 人局" : "\(m.minPlayers)-6 人")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(Ink.gold)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(
                                    RoundedRectangle(cornerRadius: 5)
                                        .fill(Ink.gold.opacity(0.15))
                                )
                        }
                        .padding(.vertical, 4)
                    }
                }
                Text("牌堆、回合、出牌、防御、控制、装备、AI 都按安卓源码搬过来了。")
                    .font(.system(size: 11))
                    .foregroundColor(Ink.dim)
            }

            Section {
                HStack {
                    Text("联机对战")
                        .font(.system(size: 16))
                        .foregroundColor(Ink.dim)
                    Spacer()
                    Text("iOS 版暂不支持")
                        .font(.system(size: 11))
                        .foregroundColor(Ink.dim)
                }
            }
        }
        .listStyle(InsetGroupedListStyle())
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle("选择模式")
        .navigationBarTitleDisplayMode(.inline)
    }
}

func modeNote(_ m: ModeKind) -> String {
    switch m {
    case .classic: return "标准牌堆，把对方全打光"
    case .cold: return "冻结、雪球、冻坏牌"
    case .field: return "操场大风与足球"
    case .volley: return "排球来回打"
    case .chaos: return "四种凳子牌的乱斗"
    case .qin: return "六人单机 · 秦军与匈奴（停止维护）"
    case .river: return "河流战线与钓竿"
    case .sanguo: return "三国专属锦囊"
    case .meeting: return "清洁用品牌库"
    }
}

// 选人数 → 开打
struct ModeStartView: View {
    var mode: ModeKind
    @State private var count: Int = 4
    @State private var go: Bool = false
    @State private var engine: GameEngine? = nil

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Text(mode.title)
                .font(.system(size: 26, weight: .heavy))
                .foregroundColor(Ink.paper)
            Text(modeNote(mode))
                .font(.system(size: 13))
                .foregroundColor(Ink.dim)

            VStack(spacing: 10) {
                Text("人数").font(.system(size: 13)).foregroundColor(Ink.dim)
                HStack(spacing: 8) {
                    ForEach(Array(mode.minPlayers...6), id: \.self) { n in
                        Button {
                            count = n
                        } label: {
                            Text("\(n)人")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(count == n ? Ink.bg : Ink.paper)
                                .frame(width: 56, height: 40)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(count == n ? Ink.gold : Color.white.opacity(0.07))
                                )
                        }
                    }
                }
            }
            .padding(.top, 6)

            Button {
                engine = GameEngine(mode: mode, playerCount: count)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { go = true }
            } label: {
                Text("开始对局")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(Ink.bg)
                    .frame(width: 220, height: 52)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Ink.gold))
            }
            .padding(.top, 10)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle(mode.title)
        .navigationBarTitleDisplayMode(.inline)
        .background(
            Group {
                if let e = engine {
                    NavigationLink(destination: BattleView(engine: e), isActive: $go) { EmptyView() }
                }
            }
        )
        .onAppear {
            count = max(mode.minPlayers, 4)
        }
    }
}

// MARK: - 关于

struct AboutView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("五中装备牌")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundColor(Ink.paper)
                Text("iPhone 原生版 · SwiftUI")
                    .font(.system(size: 13))
                    .foregroundColor(Ink.gold)

                Divider().background(Ink.gold.opacity(0.2))

                row("版本", "0.1.0 (1)")
                row("牌库", "\(CardDB.count) 张")
                row("最低系统", "iOS 15.0")
                row("包名", "com.wuzhong.zhuangbeipai")

                Divider().background(Ink.gold.opacity(0.2))

                Text("说明")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Ink.paper)
                Text("牌库数据直接从安卓版导出，贴图全部沿用原有素材，没有重新绘制。当前版本先把主菜单、牌库图鉴、设置跑通，对局引擎随后接入。")
                    .font(.system(size: 13))
                    .foregroundColor(Ink.paper.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(18)
        }
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle("关于")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k).font(.system(size: 14)).foregroundColor(Ink.dim)
            Spacer()
            Text(v).font(.system(size: 14)).foregroundColor(Ink.paper)
        }
    }
}

// MARK: - 设置

struct SettingsView: View {
    @AppStorage("sfx_on") private var sfxOn: Bool = true
    @AppStorage("bgm_on") private var bgmOn: Bool = true
    @AppStorage("vibrate_on") private var vibrateOn: Bool = true

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $sfxOn) {
                    Text("音效").foregroundColor(Ink.paper)
                }
                Toggle(isOn: $bgmOn) {
                    Text("背景音乐").foregroundColor(Ink.paper)
                }
                Toggle(isOn: $vibrateOn) {
                    Text("震动反馈").foregroundColor(Ink.paper)
                }
                Text("开关已经存下来了，音效和音乐要等对局引擎接进来才会真正生效。")
                    .font(.system(size: 11))
                    .foregroundColor(Ink.dim)
            }

            Section {
                HStack {
                    Text("牌库").foregroundColor(Ink.paper)
                    Spacer()
                    Text("\(CardDB.count) 张").foregroundColor(Ink.dim)
                }
            }
        }
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}
