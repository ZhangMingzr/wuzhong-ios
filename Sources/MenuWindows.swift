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

// 人数 / AI 难度 / 阵营选择窗口（照安卓 MainActivity.showNumPick / showSanguoTeamPick 逐像素搬）
struct StartWindow: View {
    var mode: ModeKind
    var training: Bool
    var onCancel: () -> Void
    var onStart: (Int, String) -> Void

    @State private var aiLevel: Int = 1
    @State private var team: String = "shu"

    private let aiNames = ["简单", "普通", "困难"]
    private let nums = [2, 3, 4, 5, 6]

    private var inkPaper: Color { Color(red: 0.949, green: 0.961, blue: 0.980) }   // F2F5FA
    private var inkDim: Color { Color(red: 0.498, green: 0.545, blue: 0.620) }     // 7F8B9E
    private var cellBg: Color { Color(red: 0.118, green: 0.137, blue: 0.169) }     // 1E232B
    private var pillOff: Color { Color(red: 0.545, green: 0.584, blue: 0.659) }    // 8B95A8
    private var pillOn: Color { Color(red: 0.180, green: 0.482, blue: 0.769) }     // 2E7BC4

    var body: some View {
        ZStack {
            Color.black.opacity(0.70).edgesIgnoringSafeArea(.all)
                .onTapGesture { onCancel() }
            if mode == .sanguo { sanguoPick } else { numPick }
        }
        .onAppear {
            let raw = (UserDefaults.standard.object(forKey: "wz_ai_level") as? Int) ?? 1
            aiLevel = raw <= 0 ? 0 : (raw >= 2 ? 2 : 1)     // 照安卓 curLv 归一
        }
    }

    // MARK: 单机：AI 难度 + 对战人数（点人数即开局，无「开始对局」按钮）
    private var numPick: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("单机对战 · " + mode.title)
                .font(.system(size: 11)).foregroundColor(inkDim)
            Text("选择对战人数")
                .font(.system(size: 19, weight: .bold)).foregroundColor(inkPaper)
                .padding(.top, 3)

            Text("AI 难度")
                .font(.system(size: 11)).foregroundColor(inkDim)
                .padding(.top, 14)
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { i in
                    Button { pickAI(i) } label: {
                        Text(aiNames[i])
                            .font(.system(size: 13))
                            .foregroundColor(aiLevel == i ? Color.white : pillOff)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(aiLevel == i ? pillOn : cellBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(Color.white.opacity(aiLevel == i ? 0 : 0.10), lineWidth: 1)
                            )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.top, 6)

            Text("对战人数")
                .font(.system(size: 11)).foregroundColor(inkDim)
                .padding(.top, 14)

            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 6) {
                    numRow(0); numRow(1); numRow(2)
                }
            }
            .frame(maxHeight: min(160, UIScreen.main.bounds.height * 0.34))
            .padding(.top, 6)

            Button { onCancel() } label: {
                Text("取消")
                    .font(.system(size: 13)).foregroundColor(inkDim)
                    .frame(maxWidth: .infinity).frame(height: 40)
            }
            .buttonStyle(PlainButtonStyle())
            .padding(.top, 6)
        }
        .padding(EdgeInsets(top: 16, leading: 18, bottom: 10, trailing: 18))
        .frame(width: 460)
        .background(RoundedRectangle(cornerRadius: 18)
            .fill(Color(red: 0.078, green: 0.090, blue: 0.114)))          // 14171D
        .overlay(RoundedRectangle(cornerRadius: 18)
            .stroke(Color.white.opacity(0.20), lineWidth: 1))
    }

    private func numRow(_ r: Int) -> some View {
        HStack(spacing: 6) {
            numCell(r * 2)
            numCell(r * 2 + 1)
        }
    }

    @ViewBuilder
    private func numCell(_ idx: Int) -> some View {
        if idx < nums.count {
            Button { pickNum(nums[idx]) } label: {
                Text("\(nums[idx]) 人")
                    .font(.system(size: 15)).foregroundColor(inkPaper)
                    .frame(maxWidth: .infinity).frame(height: 42)
                    .background(RoundedRectangle(cornerRadius: 12).fill(cellBg))
                    .overlay(RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.white.opacity(0.10), lineWidth: 1))
            }
            .buttonStyle(PlainButtonStyle())
        } else {
            Color.clear.frame(maxWidth: .infinity).frame(height: 42)
        }
    }

    // MARK: 三国：三个阵营色块，点了直接开
    private var sanguoPick: some View {
        let teams: [(String, String, String, Color)] = [
            ("shu", "蜀军", "你 + 关兴 · 前 5 回合与吴军同盟", Color(red: 0.153, green: 0.682, blue: 0.376)),  // 27AE60
            ("wei", "魏军", "你 + 曹操 · 15 血满血，每回合回 1 血", Color(red: 0.176, green: 0.482, blue: 0.714)),  // 2D7BB6
            ("wu", "吴军", "你 + 孙权 · 前 5 回合与蜀军同盟", Color(red: 0.753, green: 0.224, blue: 0.169))   // C0392B
        ]
        return VStack(spacing: 0) {
            Text("三国 · 选择你的阵营")
                .font(.system(size: 17)).foregroundColor(Color(red: 0.961, green: 0.902, blue: 0.784))
            Text("六人三方，每方两人；魏 15 血满血，蜀/吴 10 血（上限 15）")
                .font(.system(size: 11)).foregroundColor(Color(red: 0.667, green: 0.667, blue: 0.706))
                .multilineTextAlignment(.center)
                .padding(.top, 6).padding(.bottom, 10)
            ForEach(0..<3, id: \.self) { i in
                Button { onStart(6, teams[i].0) } label: {
                    Text(teams[i].1 + "　" + teams[i].2)
                        .font(.system(size: 13)).foregroundColor(.white)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .padding(.horizontal, 12).padding(.vertical, 11)
                        .frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: 12).fill(teams[i].3))
                }
                .buttonStyle(PlainButtonStyle())
                .padding(.top, i == 0 ? 0 : 8)
            }
        }
        .padding(EdgeInsets(top: 16, leading: 20, bottom: 16, trailing: 20))
        .frame(width: 460)
        .background(RoundedRectangle(cornerRadius: 18)
            .fill(Color(red: 0.102, green: 0.102, blue: 0.133)))          // 1A1A22
        .overlay(RoundedRectangle(cornerRadius: 18)
            .stroke(Color.white.opacity(0.40), lineWidth: 1))
    }

    private func pickAI(_ i: Int) {
        aiLevel = i
        UserDefaults.standard.set(i, forKey: "wz_ai_level")     // 照安卓 sp.edit().putInt("wz_ai_level", lv)
    }

    private func pickNum(_ n: Int) {
        UserDefaults.standard.set(n, forKey: "wz_num")          // 照安卓 KEY_NUM
        onStart(n, team)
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
