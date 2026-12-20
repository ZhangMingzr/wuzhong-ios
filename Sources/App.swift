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

struct GameMode: Identifiable {
    var id: String
    var name: String
    var note: String
    var ready: Bool
}

struct ModeListView: View {
    private let modes: [GameMode] = [
        GameMode(id: "classic", name: "经典模式", note: "1-6 人对局", ready: false),
        GameMode(id: "snow", name: "极寒模式", note: "冻结与解冻规则", ready: false),
        GameMode(id: "grass", name: "操场草坪", note: "草坪战场", ready: false),
        GameMode(id: "volley", name: "排球场", note: "排球玩法", ready: false),
        GameMode(id: "crazy", name: "狂轰乱炸", note: "三档难度", ready: false),
        GameMode(id: "qin", name: "大秦模式（停止维护）", note: "六人单机 · 匈奴循环", ready: false),
        GameMode(id: "river", name: "河流战争", note: "河流战线", ready: false),
        GameMode(id: "meeting", name: "四楼大会议室", note: "会议室战场", ready: false),
        GameMode(id: "sanguo", name: "三国模式", note: "三国专属牌", ready: false)
    ]

    var body: some View {
        List {
            Section {
                ForEach(modes) { m in
                    NavigationLink(destination: ModePlaceholderView(mode: m)) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(m.name)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(m.ready ? Ink.paper : Ink.dim)
                                Text(m.note)
                                    .font(.system(size: 11))
                                    .foregroundColor(Ink.dim)
                            }
                            Spacer()
                            Text(m.ready ? "可玩" : "开发中")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(m.ready ? Ink.green : Ink.dim)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(
                                    RoundedRectangle(cornerRadius: 5)
                                        .fill((m.ready ? Ink.green : Ink.dim).opacity(0.15))
                                )
                        }
                        .padding(.vertical, 4)
                    }
                }
                Text("对局引擎正在移植，入口都能点进去，规则没接完的模式会在里面写明原因。")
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

struct ModePlaceholderView: View {
    var mode: GameMode

    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "hammer.fill")
                .font(.system(size: 40))
                .foregroundColor(Ink.gold)
            Text(mode.name)
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(Ink.paper)
            Text(mode.note)
                .font(.system(size: 13))
                .foregroundColor(Ink.dim)
            Text("这个模式的回合与技能结算还没搬过来，先把界面和牌库做完了。")
                .font(.system(size: 13))
                .foregroundColor(Ink.paper.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle(mode.name)
        .navigationBarTitleDisplayMode(.inline)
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
