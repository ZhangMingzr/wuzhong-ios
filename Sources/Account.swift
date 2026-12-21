import SwiftUI
import AVFoundation

// MARK: - 本地账号（照安卓 AccountManager 的昵称 + 头像 + 五中币）

struct Account: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var name: String
    var coins: Int
    var avatar: Int
}

final class AccountStore: ObservableObject {
    static let shared = AccountStore()

    @Published var accounts: [Account] = [] { didSet { save() } }
    @Published var currentIndex: Int = 0 { didSet { save() } }

    private let key = "wz_accounts_v1"
    private let curKey = "wz_account_current_v1"

    init() { load() }

    var current: Account {
        if accounts.isEmpty {
            accounts = [Account(name: "玩家", coins: 1000, avatar: 0)]
            currentIndex = 0
        }
        let i = min(max(currentIndex, 0), accounts.count - 1)
        return accounts[i]
    }

    func load() {
        let d = UserDefaults.standard
        if let data = d.data(forKey: key),
           let list = try? JSONDecoder().decode([Account].self, from: data) {
            accounts = list
        }
        currentIndex = d.integer(forKey: curKey)
        if accounts.isEmpty {
            accounts = [Account(name: "玩家", coins: 1000, avatar: 0)]
            currentIndex = 0
        }
    }

    func save() {
        let d = UserDefaults.standard
        if let data = try? JSONEncoder().encode(accounts) { d.set(data, forKey: key) }
        d.set(currentIndex, forKey: curKey)
    }

    func createAccount(name: String) {
        accounts.append(Account(name: name.isEmpty ? "玩家\(accounts.count + 1)" : name, coins: 1000, avatar: accounts.count % 6))
        currentIndex = accounts.count - 1
    }

    func switchTo(_ idx: Int) {
        guard idx >= 0 && idx < accounts.count else { return }
        currentIndex = idx
    }

    func delete(_ idx: Int) {
        guard accounts.count > 1, idx >= 0 && idx < accounts.count else { return }
        accounts.remove(at: idx)
        if currentIndex >= accounts.count { currentIndex = accounts.count - 1 }
    }

    func addCoins(_ n: Int) {
        guard currentIndex < accounts.count else { return }
        accounts[currentIndex].coins += n
    }

    func rename(_ name: String) {
        guard currentIndex < accounts.count, !name.isEmpty else { return }
        accounts[currentIndex].name = name
    }

    func setAvatar(_ a: Int) {
        guard currentIndex < accounts.count else { return }
        accounts[currentIndex].avatar = a
    }
}

let avatarColors: [Color] = [
    Color(red: 0.29, green: 0.62, blue: 1),
    Color(red: 0.09, green: 0.63, blue: 0.52),
    Color(red: 0.56, green: 0.27, blue: 0.68),
    Color(red: 0.94, green: 0.48, blue: 0.09),
    Color(red: 0.85, green: 0.29, blue: 0.29),
    Color(red: 0.2, green: 0.45, blue: 0.6)
]

// MARK: - 音效

final class SoundPlayer {
    static let shared = SoundPlayer()
    private var cache: [String: AVAudioPlayer] = [:]
    private var bgm: AVAudioPlayer?

    func play(_ name: String, volume: Float = 0.85) {
        guard UserDefaults.standard.object(forKey: "sfx_on") as? Bool ?? true else { return }
        if let p = cache[name] {
            p.currentTime = 0
            p.volume = volume
            p.play()
            return
        }
        guard let url = Bundle.main.url(forResource: name, withExtension: "mp3") else { return }
        if let p = try? AVAudioPlayer(contentsOf: url) {
            p.prepareToPlay()
            p.volume = volume
            p.play()
            cache[name] = p
        }
    }

    private var currentTrack = ""

    func startBGM(track: String = "bgm") {
        guard UserDefaults.standard.object(forKey: "bgm_on") as? Bool ?? true else { return }
        if currentTrack == track, let b = bgm, b.isPlaying { return }
        bgm?.stop()
        bgm = nil
        if let url = Bundle.main.url(forResource: track, withExtension: "mp3") {
            bgm = try? AVAudioPlayer(contentsOf: url)
            bgm?.numberOfLoops = -1
            bgm?.volume = 0.35
        }
        currentTrack = track
        bgm?.play()
    }

    /// 模式对应背景音乐（照安卓：狂轰乱炸/河流战争/操场各有自己的曲子）
    func startBGM(for mode: Int) {
        let track: String
        switch mode {
        case 4: track = "chaos_bgm"
        case 6: track = "river_bgm"
        case 2: track = "yundongyuanjinxingqu"
        default: track = "bgm"
        }
        startBGM(track: track)
    }

    func stopBGM() { bgm?.stop() }

    func refreshBGM() {
        let on = UserDefaults.standard.object(forKey: "bgm_on") as? Bool ?? true
        if on { startBGM() } else { stopBGM() }
    }
}

// MARK: - 账号界面

struct AccountView: View {
    @ObservedObject var store = AccountStore.shared
    @State private var newName: String = ""
    @State private var editingName: String = ""

    var body: some View {
        HStack(spacing: 0) {
            // 左：当前账号
            VStack(spacing: 12) {
                ZStack {
                    Circle().fill(avatarColors[store.current.avatar % avatarColors.count])
                        .frame(width: 76, height: 76)
                    Text(String(store.current.name.prefix(1)))
                        .font(.system(size: 30, weight: .heavy))
                        .foregroundColor(.white)
                }
                Text(store.current.name)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(Ink.paper)
                Text("五中币 \(store.current.coins)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Ink.gold)

                HStack(spacing: 6) {
                    ForEach(0..<avatarColors.count, id: \.self) { i in
                        Button {
                            store.setAvatar(i)
                        } label: {
                            Circle().fill(avatarColors[i])
                                .frame(width: 22, height: 22)
                                .overlay(
                                    Circle().stroke(store.current.avatar == i ? Color.white : Color.clear, lineWidth: 2)
                                )
                        }
                    }
                }

                HStack(spacing: 8) {
                    TextField("改昵称", text: $editingName)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .frame(width: 120)
                    Button("改名") {
                        store.rename(editingName)
                        editingName = ""
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Ink.gold)
                }
                .padding(.top, 4)

                Spacer()
            }
            .padding(20)
            .frame(width: 260)
            .background(Ink.bg2.opacity(0.6))

            // 右：账号列表
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("账号列表").font(.system(size: 15, weight: .bold)).foregroundColor(Ink.paper)
                    Spacer()
                    Text("\(store.accounts.count) 个").font(.system(size: 11)).foregroundColor(Ink.dim)
                }
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(Array(store.accounts.enumerated()), id: \.offset) { idx, acc in
                            HStack(spacing: 10) {
                                Circle().fill(avatarColors[acc.avatar % avatarColors.count])
                                    .frame(width: 30, height: 30)
                                    .overlay(Text(String(acc.name.prefix(1))).font(.system(size: 13, weight: .bold)).foregroundColor(.white))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(acc.name).font(.system(size: 14, weight: .semibold)).foregroundColor(Ink.paper)
                                    Text("五中币 \(acc.coins)").font(.system(size: 11)).foregroundColor(Ink.dim)
                                }
                                Spacer()
                                if idx == store.currentIndex {
                                    Text("当前").font(.system(size: 11, weight: .bold)).foregroundColor(Ink.green)
                                } else {
                                    Button("切换") { store.switchTo(idx) }
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(Ink.gold)
                                }
                                if store.accounts.count > 1 {
                                    Button {
                                        store.delete(idx)
                                    } label: {
                                        Image(systemName: "trash").font(.system(size: 12)).foregroundColor(Ink.dim)
                                    }
                                }
                            }
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2))
                        }
                    }
                }
                HStack(spacing: 8) {
                    TextField("新账号昵称", text: $newName)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                    Button("新建账号") {
                        store.createAccount(name: newName)
                        newName = ""
                    }
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Ink.bg)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Ink.gold))
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .background(Ink.bg.edgesIgnoringSafeArea(.all))
        .navigationBarTitle("账号")
    }
}

// MARK: - 设置界面

struct SettingsScreenBody: View {
    @Binding var route: String?
    @ObservedObject var account = AccountStore.shared
    @Binding var draftName: String
    @AppStorage("bgm_on") private var bgmOn: Bool = true
    @AppStorage("sfx_on") private var sfxOn: Bool = true
    @AppStorage("fx_master") private var fxMaster: Bool = true
    @AppStorage("kb_mode") private var kbMode: Bool = false
    @AppStorage("wz_copy_fix") private var copyFix: Bool = true
    @AppStorage("wz_card_scale") private var cardScale: Double = 1.0
    @AppStorage("wz_battle_scale") private var battleScale: Double = 1.0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // 开关区置顶：顺序与默认值照安卓设置弹窗
            switchRow("背景音乐", nil, bgmOn) { v in
                bgmOn = v; SoundPlayer.shared.refreshBGM()
            }
            switchRow("音效", nil, sfxOn) { sfxOn = $0 }
            switchRow("战斗特效", "一个开关管所有战斗表现：出牌从手里飞到战场、命中冲击圈与红闪、伤害和回血飘字、防御护罩。默认打开，觉得卡就关掉", fxMaster) { fxMaster = $0 }
            switchRow("外接键盘模式", "W/S、↑/↓ 上下选手牌；A/D、←/→ 左右选手牌；数字键 1~9 选对应位置手牌，空格/Enter 确认出牌，ESC 取消，R 重新开始，T 训练场，Q 仓库取牌，P 暂停", kbMode) { kbMode = $0 }
            switchRow("硬盘无限复制修复", "bug 修了是 bug，不修是特性", copyFix) { copyFix = $0 }

            Text("名字：").font(.system(size: 12)).foregroundColor(Color(red: 0.8, green: 0.8, blue: 0.87))
            TextField("输入你的名字", text: $draftName)
                .textFieldStyle(PlainTextFieldStyle())
                .foregroundColor(Ink.paper)
                .padding(.horizontal, 12).frame(height: 38)
                .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2))

            Text("选头像：").font(.system(size: 12)).foregroundColor(Color(red: 0.8, green: 0.8, blue: 0.87))
            HStack(spacing: 10) {
                ForEach(0..<avatarColors.count, id: \.self) { i in
                    Button { account.setAvatar(i) } label: {
                        Circle().fill(avatarColors[i]).frame(width: 34, height: 34)
                            .overlay(Circle().stroke(account.current.avatar == i ? Color.white : Color.clear, lineWidth: 2))
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }

            sliderRow("牌大小", scale: $cardScale)
            sliderRow("战场牌大小", scale: $battleScale)

            Text("更多").font(.system(size: 15, weight: .bold)).foregroundColor(Ink.paper).padding(.top, 4)
            FlowGrid13(cells: [
                AnyView(moreButton("draw", "抽卡 \(DrawStore.shared.tickets)")),
                AnyView(moreButton("trade", "交易行")),
                AnyView(moreButton("rank", "排位")),
                AnyView(moreButton("redeem", "兑换码")),
                AnyView(moreButton("friends", "好友")),
                AnyView(moreButton("backup", "备份")),
                AnyView(moreButton("about", "关于"))
            ], cols: 2, spacing: 8)
            Text("版本 1.0 · 牌库 \(CardDB.count) 张").font(.system(size: 10)).foregroundColor(Ink.dim)
        }
        .padding(16)
    }

    private func switchRow(_ title: String, _ sub: String?, _ checked: Bool, _ onChange: @escaping (Bool) -> Void) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 14.5, weight: .semibold)).foregroundColor(Ink.paper)
                if let sub = sub {
                    Text(sub).font(.system(size: 11)).foregroundColor(Ink.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
            Toggle("", isOn: Binding(get: { checked }, set: onChange))
                .labelsHidden()
        }
        .padding(.horizontal, 15).padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(red: 0.078, green: 0.11, blue: 0.157))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(red: 0.663, green: 0.776, blue: 0.910).opacity(0.13), lineWidth: 1)))
    }

    private func sliderRow(_ title: String, scale: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.system(size: 12)).foregroundColor(Ink.paper)
                Spacer()
                Text("\(Int(round(scale.wrappedValue * 100)))%").font(.system(size: 11, weight: .bold)).foregroundColor(Ink.gold)
                Button { scale.wrappedValue = 1.0 } label: {
                    Text("还原").font(.system(size: 10, weight: .bold)).foregroundColor(Ink.paper)
                        .padding(.horizontal, 8).frame(height: 24)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Ink.bg2))
                }
                .buttonStyle(PlainButtonStyle())
            }
            Slider(value: scale, in: 0.7...1.3, step: 0.01)
        }
    }

    private func moreButton(_ key: String, _ title: String) -> some View {
        Button { route = key } label: {
            Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(Ink.paper)
            .frame(maxWidth: .infinity).frame(height: 30)
            .background(RoundedRectangle(cornerRadius: 7).fill(Ink.bg2))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
    }
}


// MARK: - 屏幕方向（照安卓「竖屏模式」）

enum Orient {
    static func lock(portrait: Bool) {
        let mask: UIInterfaceOrientationMask = portrait ? .portrait : .landscapeRight
        if #available(iOS 16.0, *) {
            // iOS 16 起 KVC 改 orientation 会报错/无效，必须走 requestGeometryUpdate
            guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
            let pref = UIWindowScene.GeometryPreferences.iOS(interfaceOrientations: mask)
            scene.requestGeometryUpdate(pref) { _ in }
            UIViewController.attemptRotationToDeviceOrientation()
        } else {
            UIDevice.current.setValue(portrait ? UIInterfaceOrientation.portrait.rawValue
                                              : UIInterfaceOrientation.landscapeRight.rawValue,
                                      forKey: "orientation")
            UIViewController.attemptRotationToDeviceOrientation()
        }
    }
}
