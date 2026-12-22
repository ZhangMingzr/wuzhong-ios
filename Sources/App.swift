import SwiftUI
import UIKit

// iOS 13 没有 App/Scene（那是 iOS 14 的），走经典 AppDelegate + UIHostingController
final class LandscapeHostingController<Content: View>: UIHostingController<Content> {
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
    override var shouldAutorotate: Bool { true }
}

@UIApplicationMain
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        CrashLog.install()
        let w = UIWindow(frame: UIScreen.main.bounds)
        w.rootViewController = LandscapeHostingController(rootView: RootView())
        w.makeKeyAndVisible()
        window = w
        return true
    }

    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        .landscape
    }
}

struct RootView: View {
    // 照安卓 SplashActivity：每次冷启动都先走启动页，不持久化跳过标记
    @State private var bootReady: Bool = false
    @AppStorage("welcomed") private var welcomed: Bool = false
    #if targetEnvironment(simulator)
    // 仅模拟器截图流水线用：defaults 写 wz_sim_battle=1 时直进经典四人对局，不进设备包
    @State private var simEngine: GameEngine? = nil
    #endif

    var body: some View {
        ZStack {
            if !bootReady {
                SplashView { bootReady = true }
            } else if !welcomed {
                WelcomeView { welcomed = true }
            } else {
                NavigationView {
                    MenuView()
                }
                .navigationViewStyle(StackNavigationViewStyle())
                .accentColor(Ink.gold)
                .onAppear {
                    Orient.lock(portrait: false)   // 按用户要求：整包固定横屏，不跟随设备旋转
                }
            }
        }
        #if targetEnvironment(simulator)
        .overlay13 {
            if let e = simEngine {
                BattleView(engine: e).zIndex(100)
            }
        }
        .onAppear {
            if UserDefaults.standard.string(forKey: "wz_sim_battle") == "1" {
                simEngine = GameEngine(mode: .classic, playerCount: 4, training: false)
                // 调试：摊一张示例手牌，验收路灯/显卡看牌弹窗的牌面贴图
                if UserDefaults.standard.string(forKey: "wz_sim_hand") == "1" {
                    let sampleIds = ["ludeng", "xianka", "tuankan", "beiguowang", "baomi"]
                    let sample = sampleIds.compactMap { id in CardDB.pool.first(where: { $0.id == id }) }
                    simEngine?.enemyHand = EnemyHandInfo(title: "显卡 · 偷看 蓝精灵 的手牌", cards: sample)
                }
            }
        }
        #endif
    }
}

// MARK: - 主菜单（照安卓：铺满底图 + 左上标题/活动/实验室 + 右上玩家条 + 左列功能 + 底部模式条 + 右下开始对战）

struct MenuView: View {
    @ObservedObject var account = AccountStore.shared
    @ObservedObject var rank = RankStore.shared
    @AppStorage("menu_mode") private var modeRaw: Int = 0
    @State private var showActivity = false
    @State private var showModeHelp = false
    @State private var rankUpTo: Int? = nil
    @State private var rankUpFrom: Int = 0
    @State private var showSettings = false
    @State private var startMode: ModeKind? = nil
    @State private var menuToast: String = ""
    @State private var startTraining = false
    @State private var battleWrap: BattleWrap? = nil
    @State private var resumePrompt: Bool = false
    @State private var resumeSave: GameSave? = nil
    @State private var showUpdate = false
    @State private var customPack: LabPack? = nil
    @ObservedObject var lab = LabStore.shared
    @State private var fanIds: [String] = []
    @State private var fanAppeared = false

    private let modes: [ModeKind] = [.classic, .cold, .field, .volley, .chaos, .qin, .river, .sanguo, .meeting]
    private var mode: ModeKind { ModeKind(rawValue: modeRaw) ?? .classic }

    var body: some View {
        ZStack {
            background
            fanLayer
            GeometryReader { geo in
                ZStack(alignment: .topLeading) {
                    // 左上：logo + 标题 + 活动 + 实验室
                    HStack(spacing: 9) {
                        if let ui = Art.ui("ic_launcher") {
                            Image(uiImage: ui).resizable().scaledToFit().frame(width: 28, height: 28)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                        Text("五中装备牌")
                            .font(.system(size: 21, weight: .heavy))
                            .foregroundColor(Ink.paper)
                            .shadow(color: .black.opacity(0.8), radius: 6, y: 2)
                        Button { showActivity = true } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "gift.fill").font(.system(size: 11))
                                Text("活动").font(.system(size: 12, weight: .bold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 9).frame(height: 28)
                            .background(Capsule().fill(LinearGradient(colors: [Color(red: 1, green: 0.6, blue: 0.24),
                                                                              Color(red: 0.91, green: 0.27, blue: 0.38)],
                                                                     startPoint: .top, endPoint: .bottom)))
                            .overlay(Capsule().stroke(Color.white.opacity(0.8), lineWidth: 1))
                        }
                        .padding(.leading, 3)
                        NavigationLink(destination: LabView()) {
                            HStack(spacing: 4) {
                                Text("⚗").font(.system(size: 13))
                                Text("实验室").font(.system(size: 12, weight: .bold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 10).frame(height: 28)
                            .background(Capsule().fill(LinearGradient(colors: [Color(red: 0.61, green: 0.42, blue: 1),
                                                                              Color(red: 0.36, green: 0.18, blue: 0.66)],
                                                                     startPoint: .top, endPoint: .bottom)))
                            .overlay(Capsule().stroke(Color.white.opacity(0.8), lineWidth: 1))
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    .padding(.leading, 22).padding(.top, 14)

                    // 右上玩家条
                    HStack(spacing: 0) {
                        NavigationLink(destination: ProfileView()) {
                            HStack(spacing: 0) {
                                AvatarView(size: 30)
                                Text(rank.shortName)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(rank.claimable()
                                                     ? Color(red: 0.165, green: 0.102, blue: 0)
                                                     : Color(red: 1, green: 0.902, blue: 0.722))
                                    .padding(.horizontal, 7).padding(.vertical, 2)
                                    .background(Capsule().fill(rank.claimable()
                                                               ? Color(red: 1, green: 0.808, blue: 0.424)
                                                               : Color(red: 1, green: 0.808, blue: 0.424).opacity(0.20)))
                                    .overlay(Capsule().stroke(rank.claimable()
                                                             ? Color.clear
                                                             : Color(red: 1, green: 0.808, blue: 0.424).opacity(0.33), lineWidth: 1))
                                    .padding(.leading, 7)
                                Text(account.current.name)
                                    .font(.system(size: 13))
                                    .foregroundColor(Ink.paper)
                                    .padding(.leading, 8)
                                Image(systemName: "circle.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(Color(red: 1, green: 0.81, blue: 0.42))
                                    .padding(.leading, 12)
                                Text("\(account.current.coins)")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(Color(red: 1, green: 0.81, blue: 0.42))
                                    .padding(.leading, 4)
                            }
                            .padding(.leading, 7).padding(.trailing, 14).padding(.vertical, 5)
                            .background(Capsule().fill(Color(red: 0.04, green: 0.05, blue: 0.07).opacity(0.55)))
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    .frame(maxWidth: .infinity, alignment: .topTrailing)
                    .padding(.trailing, 20).padding(.top, 12)

                    // 左列功能：照安卓做成可上下滑动的列表，行高保持自然，小屏不压缩挤没
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 6) {
                            Button { beginStart(mode, training: true) } label: { menuRow("target", "训练场", nil, h: 48) }
                                .buttonStyle(PlainButtonStyle())
                            NavigationLink(destination: NetMenuView()) { menuRow("people", "联机对战", nil, h: 48) }
                                .buttonStyle(PlainButtonStyle())
                            NavigationLink(destination: MarketView()) { menuRow("crate", "市场", "交易行 · 挂单", h: 48, withCoin: true) }
                                .buttonStyle(PlainButtonStyle())
                            NavigationLink(destination: GalleryView()) { menuRow("cards", "图鉴", "全部牌 · 技能说明", h: 48) }
                                .buttonStyle(PlainButtonStyle())
                            Button { showSettings = true } label: { menuRow("gear", "设置", nil, h: 48) }
                                .buttonStyle(PlainButtonStyle())
                        }
                        .frame(width: 206)
                    }
                    .padding(.leading, 22).padding(.top, 84)

                    // 底部模式条（照安卓 buildTabRow：36 高、圆角 8、选中橙渐变、未选中深灰渐变）
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach(modes, id: \.self) { m in
                                modeTab(title: modeShort(m), icon: modeIcon(m), selected: m == mode) {
                                    modeRaw = m.rawValue
                                }
                            }
                            ForEach(lab.visiblePacks) { p in
                                modeTab(title: p.name, icon: "cards", selected: customPack?.id == p.id) {
                                    modeRaw = ModeKind.classic.rawValue
                                    customPack = p
                                    lab.activePackId = p.id                                }
                            }
                        }
                        .fixedSize(horizontal: true, vertical: false)
                    }
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.leading, 20)
                    .padding(.trailing, 190)
                    .padding(.bottom, 30)

                    // 右下开始对战（照安卓：158×56，右 22 底 28）
                    Button { beginStart(mode, training: false) } label: {
                        VStack(spacing: 0) {
                            HStack(spacing: 6) {
                                Text("›").font(.system(size: 20, weight: .bold)).foregroundColor(Color(red: 0.227, green: 0.102, blue: 0))
                                Text("开始对战").font(.system(size: 18, weight: .heavy)).foregroundColor(Color(red: 0.133, green: 0.063, blue: 0))
                            }
                            Text("START").font(.system(size: 8)).kerning(1).foregroundColor(Color(red: 0.361, green: 0.173, blue: 0).opacity(0.87))
                        }
                        .frame(width: 158, height: 56)
                        .background(RoundedRectangle(cornerRadius: 10)
                            .fill(LinearGradient(colors: [Color(red: 1, green: 0.612, blue: 0.243),
                                                          Color(red: 0.914, green: 0.345, blue: 0.031)],
                                                 startPoint: .top, endPoint: .bottom)))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(red: 1, green: 0.804, blue: 0.588), lineWidth: 1))
                        .shadow(color: .black.opacity(0.35), radius: 4, y: 3)
                    }
                    .buttonStyle(PlainButtonStyle())
                    .padding(.trailing, 22).padding(.bottom, 28)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)

                    // 「?」照安卓在开始对战正上方：44×44，右 64 底 92
                    Button { showModeHelp = true } label: {
                        Text("?")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(Color(red: 0.918, green: 0.949, blue: 1))
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(Color(red: 0.039, green: 0.055, blue: 0.09).opacity(0.69)))
                            .overlay(Circle().stroke(Color(red: 0.663, green: 0.776, blue: 0.910).opacity(0.53), lineWidth: 2))
                            .shadow(color: .black.opacity(0.3), radius: 3, y: 2)
                    }
                    .buttonStyle(PlainButtonStyle())
                    .padding(.trailing, 64).padding(.bottom, 92)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)

                    // 版本号照安卓在左下：left 24，贴底
                    Text("v1.0")
                        .font(.system(size: 9))
                        .foregroundColor(Color(red: 0.878, green: 0.894, blue: 0.933).opacity(0.69))
                        .padding(.leading, 24).padding(.bottom, 4)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                }
            }
        }
        .navigationBarHidden(true)
        // 安卓里这些是弹窗：一律做成窗口，不整页盖掉主菜单
        .overlay13 { if showActivity { WindowPanel(width: 420, height: 340, onClose: { showActivity = false }) { ActivityGiftView() } } }
        .overlay13 { if showModeHelp { WindowPanel(width: 520, height: 340, onClose: { showModeHelp = false }) { ModeHelpView(mode: mode) } } }
        .overlay13 { if showSettings { SettingsWindow(onClose: { showSettings = false }) } }
        .overlay13 { if showUpdate { WindowPanel(width: 460, height: 320, onClose: { showUpdate = false }) { UpdateNoticeView() } } }
        .overlay13 {
            if resumePrompt {
                if let s = resumeSave {
                    WindowPanel(width: 380, height: 300, onClose: { resumePrompt = false }) {
                        VStack(spacing: 14) {
                            Text("继续上局").font(.system(size: 18, weight: .heavy)).foregroundColor(Ink.paper)
                            Text("第 \(s.round) 轮 · \(s.turnName)")
                                .font(.system(size: 12)).foregroundColor(Ink.dim)
                            Button {
                                resumePrompt = false
                                if let sv = GameEngine.savedGame {
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                        battleWrap = BattleWrap(engine: GameEngine(save: sv))
                                    }
                                }
                            } label: {
                                Text("接着打").font(.system(size: 15, weight: .bold)).foregroundColor(.white)
                                    .frame(maxWidth: .infinity).frame(height: 42)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(red: 0.94, green: 0.48, blue: 0.09)))
                            }
                            Button {
                                GameEngine.clearSave()
                                resumePrompt = false
                                beginStart(mode, training: false)
                            } label: {
                                Text("新开一局（放弃残局）").font(.system(size: 13)).foregroundColor(Ink.dim)
                                    .frame(maxWidth: .infinity).frame(height: 38)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.1)))
                            }
                        }
                        .padding(18)
                    }
                }
            }
        }
        .overlay13 {
            if !menuToast.isEmpty {
                VStack {
                    Text(menuToast)
                        .font(.system(size: 12, weight: .semibold)).foregroundColor(.white)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Capsule().fill(Color.black.opacity(0.72)))
                    Spacer()
                }
                .padding(.top, 14)
                .allowsHitTesting(false)
            }
        }
        .overlay13 {
            if let m = startMode {
                StartWindow(mode: m, training: startTraining, onCancel: { startMode = nil }) { count, team in
                    let e = GameEngine(mode: m, playerCount: count, training: startTraining, pack: customPack, sgTeam: team)
                    startMode = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { battleWrap = BattleWrap(engine: e) }
                }
            }
        }
        .overlay13 {
            if let w = battleWrap {
                BattleView(engine: w.engine, onExit: { battleWrap = nil })
                    .zIndex(50)
            }
        }
        .onAppear {
            if GameEngine.hasSave {
                resumeSave = GameEngine.savedGame
                resumePrompt = true
            }
            if UserDefaults.standard.string(forKey: "wz_seen_update") != UpdateInfo.version {
                showUpdate = true
                UserDefaults.standard.set(UpdateInfo.version, forKey: "wz_seen_update")
            }
            _ = ActivityStore.shared
        }
        .onAppear {
            _ = LabStore.shared
            SoundPlayer.shared.startBGM()
            refillFan()
            let r = RankStore.shared
            if r.pendingTier >= 0 {
                rankUpFrom = max(0, r.pendingFrom)
                rankUpTo = r.pendingTier
            }
        }
        .overlay13 {
            if let to = rankUpTo {
                RankUpOverlay(fromTier: rankUpFrom, toTier: to) {
                    RankStore.shared.clearPending()
                    rankUpTo = nil
                }
            }
        }
        .onChange13(of: modeRaw) { _ in refillFan() }
    }

    private func menuRow(_ icon: String, _ title: String, _ sub: String?, h: CGFloat = 48, withCoin: Bool = false) -> some View {
        let big = h >= 50
        return HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(LinearGradient(colors: [Color(red: 1, green: 0.612, blue: 0.243),
                                                  Color(red: 0.839, green: 0.290, blue: 0.031)],
                                         startPoint: .top, endPoint: .bottom))
                AndroidIcon(kind: icon, tint: UIColor(red: 0.949, green: 0.965, blue: 0.988, alpha: 1))
                    .frame(width: big ? 18 : 16, height: big ? 18 : 16)
            }
            .frame(width: big ? 34 : 30, height: big ? 34 : 30)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.system(size: big ? 15.5 : 14.5, weight: .bold)).foregroundColor(Color(red: 0.953, green: 0.965, blue: 0.984))
                if let sub = sub {
                    Text(sub).font(.system(size: big ? 9 : 8.5)).foregroundColor(Color(red: 0.541, green: 0.573, blue: 0.643))
                }
            }
            Spacer()
            if withCoin {
                HStack(spacing: 4) {
                    Circle().fill(Color(red: 1, green: 0.808, blue: 0.424)).frame(width: 11, height: 11)
                    Text("\(account.current.coins)").font(.system(size: 10, weight: .bold)).foregroundColor(Color(red: 1, green: 0.808, blue: 0.424))
                }
                .padding(.horizontal, 5).padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color(red: 1, green: 0.733, blue: 0.235).opacity(0.11))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(red: 0.965, green: 0.749, blue: 0.353).opacity(0.59), lineWidth: 1)))
            } else {
                Text("›").font(.system(size: 16, weight: .bold)).foregroundColor(Color.white.opacity(0.6))
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .frame(height: h)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(LinearGradient(colors: [Color(red: 0.180, green: 0.208, blue: 0.275),
                                              Color(red: 0.051, green: 0.059, blue: 0.082)],
                                     startPoint: .top, endPoint: .bottom))
        )
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.24), lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
    }

    // 模式条单格：照安卓 36 高、圆角 8、选中橙渐变 #FF9C3E→#E95808、未选中 #1E232E→#0A0C12
    private func modeTab(title: String, icon: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                AndroidIcon(kind: icon, tint: selected ? UIColor(red: 0.149, green: 0.071, blue: 0.039, alpha: 1)
                                                     : UIColor(red: 0.918, green: 0.941, blue: 0.980, alpha: 1))
                    .frame(width: 15, height: 15)
                Text(title)
                    .font(.system(size: 10.5))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .foregroundColor(selected ? Color(red: 0.149, green: 0.071, blue: 0.039) : Ink.paper)
            .padding(.leading, 8)
            .padding(.trailing, 11)
            .frame(height: 36)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(selected
                          ? LinearGradient(colors: [Color(red: 1, green: 0.612, blue: 0.243),
                                                    Color(red: 0.914, green: 0.345, blue: 0.031)],
                                           startPoint: .top, endPoint: .bottom)
                          : LinearGradient(colors: [Color(red: 0.118, green: 0.137, blue: 0.180),
                                                    Color(red: 0.039, green: 0.047, blue: 0.071)],
                                           startPoint: .top, endPoint: .bottom))
            )
            .overlay(RoundedRectangle(cornerRadius: 8)
                .stroke(selected ? Color(red: 0.8, green: 1, blue: 0.839) : Color.white.opacity(0.15), lineWidth: 1))
            .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func miniChip(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(Ink.paper.opacity(0.68))
            .padding(.horizontal, 9).frame(height: 24)
            .background(Capsule().fill(Color(red: 0.04, green: 0.05, blue: 0.07).opacity(0.66)))
            .overlay(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 1))
    }

    private func modeIcon(_ m: ModeKind) -> String {
        switch m {
        case .classic: return "cards"
        case .cold: return "snow"
        case .field: return "grass"
        case .volley: return "volley"
        case .chaos: return "bomb"
        case .qin: return "wall"
        case .river: return "cards"
        case .sanguo: return "wall"
        case .meeting: return "cards"
        }
    }

    private func modeShort(_ m: ModeKind) -> String {
        switch m {
        case .classic: return "经典"
        case .cold: return "极寒"
        case .field: return "操场"
        case .volley: return "排球"
        case .chaos: return "狂轰"
        case .qin: return "大秦"
        case .river: return "河流"
        case .sanguo: return "三国"
        case .meeting: return "会议室"
        }
    }

    private var activityGiftSheet: some View {
        VStack(spacing: 12) {
            Text("活动 · 新号注册福利").font(.system(size: 18, weight: .heavy)).foregroundColor(Ink.paper)
            Text("领 2000 五中币，直接进当前账号。")
                .font(.system(size: 12)).foregroundColor(Ink.dim)
            Button {
                account.addCoins(2000)
                showActivity = false
            } label: {
                Text("领取").font(.system(size: 15, weight: .bold)).foregroundColor(.white)
                    .frame(width: 220, height: 42)
                    .background(RoundedRectangle(cornerRadius: 10).fill(LinearGradient(colors: [Color(red: 1, green: 0.6, blue: 0.24),
                                                                                             Color(red: 0.91, green: 0.27, blue: 0.38)],
                                                                         startPoint: .top, endPoint: .bottom)))
            }
            Button { showActivity = false } label: {
                Text("关闭").font(.system(size: 12)).foregroundColor(Ink.dim)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Ink.bg.edgesIgnoringSafeArea(.all))
    }

    // 主菜单底图：跟安卓 MODE_BGS 一样按模式换图，切模式 300ms 淡入
    private func bgAsset(_ m: ModeKind) -> String {
        switch m {
        case .cold:    return "menu_bg_snow"
        case .field:   return "menu_bg_grass"
        case .volley:  return "menu_bg_volley"
        case .chaos:   return "menu_bg_chaos"
        case .qin:     return "menu_bg_qin"
        case .river:   return "river_menu"
        case .sanguo:  return "menu_bg_sanguo"
        case .meeting: return "meeting_bg"
        default:       return "menu_bg_classic"
        }
    }

    private var background: some View {
        ZStack {
            Color(red: 0.043, green: 0.051, blue: 0.071)     // 安卓 0xFF0B0D12
            if let ui = Art.ui(bgAsset(mode)) {
                Image(uiImage: ui).resizable().scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity).clipped()
                    .id(modeRaw)
                    .transition(.opacity)
            }
            // 安卓：顶 150dp 0xB305070B → 透明
            LinearGradient(colors: [Color(red: 0.02, green: 0.027, blue: 0.043).opacity(0.70), .clear],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 150).frame(maxHeight: .infinity, alignment: .top)
            // 安卓：底 170dp 0xCC05070B → 透明
            LinearGradient(colors: [Color(red: 0.02, green: 0.027, blue: 0.043).opacity(0.80), .clear],
                           startPoint: .bottom, endPoint: .top)
                .frame(height: 170).frame(maxHeight: .infinity, alignment: .bottom)
        }
        .edgesIgnoringSafeArea(.all)
        .animation(.easeOut(duration: 0.3))
    }

    // 中间手绘牌：照安卓 fillCards，扇形 5 张，避开左侧功能列
    private var fanLayer: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(Array(fanIds.enumerated()), id: \.offset) { i, id in
                    if let ui = Art.ui(CardDB.assetName(id)) {
                        let restY = abs(Double(i) - 2) * 9
                        ZStack {
                            RoundedRectangle(cornerRadius: 4).fill(Color(red: 0.98, green: 0.973, blue: 0.949))
                            Image(uiImage: ui).resizable().scaledToFit()
                                .padding(2)
                                .clipShape(RoundedRectangle(cornerRadius: 3))
                        }
                        .frame(width: 86, height: 130)
                        .shadow(color: .black.opacity(0.55), radius: 8, x: 0, y: 5)
                        .rotationEffect(.degrees((Double(i) - 2) * 7))
                        // 入场动画照安卓：alpha 0→1、从 restY+26 落到 restY，逐张延迟 55ms
                        .opacity(fanAppeared ? 1 : 0)
                        .offset(x: (Double(i) - 2) * 64, y: fanAppeared ? restY : restY + 26)
                        .animation(.easeOut(duration: 0.30).delay(0.04 + Double(i) * 0.055), value: fanAppeared)
                    }
                }
            }
            .frame(width: geo.size.width - 218, height: geo.size.height)
            .offset(x: 212)
        }
        .allowsHitTesting(false)
        .edgesIgnoringSafeArea(.all)
    }

    private func refillFan() {
        let m = mode
        var pool = CardDB.pool.filter { c in
            if c.virtual == true { return false }
            if c.id == "tuankan" { return false }
            switch m {
            case .qin: return c.qinOnly == true
            case .sanguo: return c.qinOnly == true || c.sgOnly == true
            default: return c.qinOnly != true && c.sgOnly != true
            }
        }
        if pool.isEmpty {
            pool = CardDB.pool.filter { $0.virtual != true && $0.qinOnly != true && $0.sgOnly != true && $0.id != "tuankan" }
        }
        var picked: [String] = []
        var guardCount = 0
        while picked.count < 5 && guardCount < 200 && !pool.isEmpty {
            guardCount += 1
            let c = pool[Int.random(in: 0..<pool.count)]
            if Art.ui(CardDB.assetName(c.id)) == nil { continue }
            picked.append(c.id)
        }
        fanAppeared = false
        fanIds = picked
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { fanAppeared = true }
    }
}

// MARK: - 训练场（自由试牌，不判胜负）

struct TrainingView: View {
    @State private var engine = GameEngine(mode: .classic, playerCount: 2, training: true)

    var body: some View {
        BattleView(engine: engine)
    }
}

// MARK: - 继续上局

struct ResumeEntryView: View {
    @State private var engine: GameEngine? = nil
    @State private var failed = false

    var body: some View {
        Group {
            if let e = engine {
                BattleView(engine: e)
            } else {
                VStack(spacing: 14) {
                    Text(failed ? "没有可接的残局" : "正在恢复上一局…")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Ink.paper)
                    if failed {
                        Text("打完一局中途退出，或者点了退出，才会留残局存档。")
                            .font(.system(size: 12)).foregroundColor(Ink.dim)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Ink.bg.edgesIgnoringSafeArea(.all))
            }
        }
        .onAppear {
            if engine == nil {
                if let s = GameEngine.savedGame {
                    engine = GameEngine(save: s)
                } else {
                    failed = true
                }
            }
        }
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
        .listStyle(GroupedListStyle())
        .background(Ink.bg.edgesIgnoringSafeArea(.all))
        .navigationBarTitle("选择模式")
    }
}

func modeNote(_ m: ModeKind) -> String {
    switch m {
    case .classic: return "标准牌堆，把对方全打光"
    case .cold: return "冻结、雪球、冻坏牌"
    case .field: return "操场大风与足球"
    case .volley: return "排球来回打"
    case .chaos: return "四种牌 · 50 血 · 十轮后彻底疯狂"
    case .qin: return "六人单机 · 秦军与匈奴（停止维护）"
    case .river: return "河流战线与钓竿"
    case .sanguo: return "三国专属锦囊"
    case .meeting: return "清洁用品牌库"
    }
}

extension MenuView {
    // 照安卓 startBattle：大秦固定六人直接开（给一句提示），其余进「选择对战人数」窗口
    func beginStart(_ m: ModeKind, training: Bool) {
        if !training && GameEngine.hasSave {
            resumeSave = GameEngine.savedGame
            resumePrompt = true
            return
        }
        if m == .qin {
            menuToast = training ? "大秦模式训练场固定六人对局" : "大秦模式固定六人对局"
            let e = GameEngine(mode: m, playerCount: 6, training: training, pack: customPack)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { battleWrap = BattleWrap(engine: e) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { menuToast = "" }
            return
        }
        startTraining = training
        startMode = m
    }
}

// 选人数 → 开打
struct ModeStartView: View {
    var mode: ModeKind
    var training: Bool = false
    var pack: LabPack? = nil
    @State private var count: Int = 4
    @State private var go: Bool = false
    @State private var sgTeam: String = "shu"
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

            if mode == .sanguo {
                VStack(spacing: 10) {
                    Text("选阵营").font(.system(size: 13)).foregroundColor(Ink.dim)
                    HStack(spacing: 8) {
                        ForEach([("shu", "蜀"), ("wei", "魏"), ("wu", "吴")], id: \.0) { t in
                            Button { sgTeam = t.0 } label: {
                                Text(t.1)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(sgTeam == t.0 ? Ink.bg : Ink.paper)
                                    .frame(width: 70, height: 40)
                                    .background(RoundedRectangle(cornerRadius: 8)
                                        .fill(sgTeam == t.0 ? Ink.gold : Color.white.opacity(0.07)))
                            }
                        }
                    }
                    Text("六人三方，魏 15 血，蜀/吴 10 血")
                        .font(.system(size: 11)).foregroundColor(Ink.dim)
                }
                .padding(.top, 6)
            }

            VStack(spacing: 10) {
                Text("人数").font(.system(size: 13)).foregroundColor(Ink.dim)
                HStack(spacing: 8) {
                    ForEach(Array((mode == .sanguo ? 6 : mode.minPlayers)...6), id: \.self) { n in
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
                let pc = mode == .sanguo ? 6 : count
                UserDefaults.standard.set(pc, forKey: "wz_num")
                if !training { GameEngine.clearSave() }
                engine = GameEngine(mode: mode, playerCount: pc, training: training, pack: pack, sgTeam: sgTeam)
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
        .background(Ink.bg.edgesIgnoringSafeArea(.all))
        .navigationBarTitle(mode.title)
        .background(
            Group {
                if let e = engine {
                    NavigationLink(destination: BattleView(engine: e), isActive: $go) { EmptyView() }
                }
            }
        )
        .onAppear {
            let last = UserDefaults.standard.integer(forKey: "wz_num")
            count = min(6, max(mode.minPlayers, last > 0 ? last : 4))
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

                row("版本", "1.0")
                row("牌库", "\(CardDB.count) 张")
                row("最低系统", "iOS 13.0")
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
        .background(Ink.bg.edgesIgnoringSafeArea(.all))
        .navigationBarTitle("关于")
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
        .navigationBarTitle("设置")
    }
}
