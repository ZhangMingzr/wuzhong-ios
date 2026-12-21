import SwiftUI

// MARK: - 通用窗口（照安卓 UiKit.dialog：半透明遮罩 + 居中面板，不整页盖掉）

struct BattleWrap: Identifiable {
    let id = UUID()
    let engine: GameEngine
}

struct WindowPanel<Content: View>: View {
    var width: CGFloat = 560
    var height: CGFloat? = nil
    var onClose: (() -> Void)? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            Color.black.opacity(0.6).edgesIgnoringSafeArea(.all)
                .onTapGesture { onClose?() }
            VStack(spacing: 0) {
                content()
            }
            .padding(16)
            .frame(width: width)
            .frame(maxHeight: height)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(red: 0.102, green: 0.102, blue: 0.133).opacity(0.97))   // 安卓弹窗底 0xF21A1A22
            )
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.14), lineWidth: 1))
            .shadow(color: .black.opacity(0.5), radius: 20, y: 8)
        }
    }
}

// 人数 / 阵营选择窗口（照安卓 showNumPick / showSanguoTeamPick）
struct StartWindow: View {
    var mode: ModeKind
    var training: Bool
    var onCancel: () -> Void
    var onStart: (Int, String) -> Void

    @State private var count: Int = 4
    @State private var team: String = "shu"

    var body: some View {
        WindowPanel(width: 420, onClose: onCancel) {
            VStack(spacing: 12) {
                HStack {
                    Text(mode.title).font(.system(size: 18, weight: .heavy)).foregroundColor(Ink.paper)
                    Spacer()
                    Button(action: onCancel) {
                        Text("✕").font(.system(size: 14, weight: .bold)).foregroundColor(Ink.dim)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                Text(modeNote(mode)).font(.system(size: 11)).foregroundColor(Ink.dim)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if mode == .sanguo {
                    HStack(spacing: 8) {
                        Text("阵营").font(.system(size: 12)).foregroundColor(Ink.dim)
                        ForEach([("shu", "蜀"), ("wei", "魏"), ("wu", "吴")], id: \.0) { t in
                            Button { team = t.0 } label: {
                                Text(t.1)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(team == t.0 ? Color(red: 0.15, green: 0.07, blue: 0.04) : Ink.paper)
                                    .frame(width: 64, height: 32)
                                    .background(RoundedRectangle(cornerRadius: 8)
                                        .fill(team == t.0 ? orangeGrad : LinearGradient(colors: [Color(red: 0.118, green: 0.137, blue: 0.18),
                                                                                                Color(red: 0.039, green: 0.047, blue: 0.071)],
                                                                                       startPoint: .top, endPoint: .bottom)))
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        Spacer()
                    }
                    Text("固定六人 · 魏 15 血，蜀/吴 10 血").font(.system(size: 10)).foregroundColor(Ink.dim)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HStack(spacing: 8) {
                        Text("人数").font(.system(size: 12)).foregroundColor(Ink.dim)
                        ForEach(Array(mode.minPlayers...6), id: \.self) { n in
                            Button { count = n } label: {
                                Text("\(n)人")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(count == n ? Color(red: 0.15, green: 0.07, blue: 0.04) : Ink.paper)
                                    .frame(width: 56, height: 32)
                                    .background(RoundedRectangle(cornerRadius: 8)
                                        .fill(count == n ? orangeGrad : LinearGradient(colors: [Color(red: 0.118, green: 0.137, blue: 0.18),
                                                                                                Color(red: 0.039, green: 0.047, blue: 0.071)],
                                                                                       startPoint: .top, endPoint: .bottom)))
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        Spacer()
                    }
                }

                HStack(spacing: 10) {
                    Button(action: onCancel) {
                        Text("取消").font(.system(size: 14, weight: .semibold)).foregroundColor(Ink.paper)
                            .frame(maxWidth: .infinity).frame(height: 40)
                            .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.08)))
                    }
                    .buttonStyle(PlainButtonStyle())
                    Button {
                        UserDefaults.standard.set(mode == .sanguo ? 6 : count, forKey: "wz_num")
                        onStart(mode == .sanguo ? 6 : count, team)
                    } label: {
                        Text("开始对局").font(.system(size: 14, weight: .bold))
                            .foregroundColor(Color(red: 0.15, green: 0.07, blue: 0.04))
                            .frame(maxWidth: .infinity).frame(height: 40)
                            .background(RoundedRectangle(cornerRadius: 9).fill(orangeGrad))
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                .padding(.top, 2)
            }
        }
        .onAppear {
            // 照安卓 KEY_NUM：记住上次选的人数，不再给训练场硬塞六人
            let last = UserDefaults.standard.integer(forKey: "wz_num")
            let base = last > 0 ? last : 4
            count = min(6, max(mode.minPlayers, base))
        }
    }
}

extension StartWindow {
    var orangeGrad: LinearGradient {
        LinearGradient(colors: [Color(red: 1, green: 0.612, blue: 0.243),
                                Color(red: 0.914, green: 0.345, blue: 0.031)],
                       startPoint: .top, endPoint: .bottom)
    }
}

// 设置窗口（照安卓 showSettings 是 Dialog，不是整页）
struct SettingsWindow: View {
    var onClose: () -> Void
    @State private var route: String? = nil
    @ObservedObject var account = AccountStore.shared
    @State private var draftName: String = ""
    @State private var loaded = false

    var body: some View {
        WindowPanel(width: 720, height: 560, onClose: onClose) {
            ZStack {
                VStack(spacing: 0) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("设置").font(.system(size: 18, weight: .heavy)).foregroundColor(Ink.paper)
                            Text("个人资料 · 画面 · 声音 · 操作").font(.system(size: 10)).foregroundColor(Ink.dim)
                        }
                        Spacer()
                        Button(action: onClose) {
                            Text("✕").font(.system(size: 14, weight: .bold)).foregroundColor(Ink.dim)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    .padding(.bottom, 8)
                    ScrollView {
                        SettingsScreenBody(route: $route, draftName: $draftName)
                    }
                    HStack(spacing: 8) {
                        Button { onClose() } label: {
                            Text("取消").font(.system(size: 14, weight: .bold)).foregroundColor(Ink.paper)
                                .frame(maxWidth: .infinity).frame(height: 46)
                                .background(RoundedRectangle(cornerRadius: 10).fill(Ink.bg2))
                        }
                        .buttonStyle(PlainButtonStyle())
                        Button {
                            let n = draftName.trimmingCharacters(in: .whitespaces)
                            if !n.isEmpty { account.rename(n) }
                            onClose()
                        } label: {
                            Text("保存").font(.system(size: 14, weight: .heavy)).foregroundColor(Color(red: 0.133, green: 0.063, blue: 0))
                                .frame(maxWidth: .infinity).frame(height: 46)
                                .background(RoundedRectangle(cornerRadius: 10).fill(Ink.gold))
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    .padding(.top, 10)
                }
                if let r = route {
                    WindowPanel(width: 600, height: 320, onClose: { route = nil }) {
                        VStack(spacing: 8) {
                            HStack {
                                Text(routeTitle(r)).font(.system(size: 16, weight: .heavy)).foregroundColor(Ink.paper)
                                Spacer()
                                Button { route = nil } label: {
                                    Text("✕").font(.system(size: 13, weight: .bold)).foregroundColor(Ink.dim)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                            ScrollView { routeBody(r) }
                        }
                    }
                }
            }
        }
        .onAppear { if !loaded { draftName = account.current.name; loaded = true } }
    }

    private func routeTitle(_ r: String) -> String {
        switch r {
        case "draw": return "抽卡"
        case "trade": return "交易行"
        case "rank": return "排位"
        case "redeem": return "兑换码"
        case "friends": return "好友"
        case "backup": return "备份 / 换机"
        case "about": return "关于"
        case "crash": return "崩溃日志"
        default: return ""
        }
    }

    @ViewBuilder
    private func routeBody(_ r: String) -> some View {
        switch r {
        case "draw": DrawView()
        case "trade": TradeView()
        case "rank": RankView()
        case "redeem": RedeemView()
        case "friends": FriendsView()
        case "backup": AccountBackupView()
        case "about": AboutView()
        case "crash": CrashLogView()
        default: EmptyView()
        }
    }
}
