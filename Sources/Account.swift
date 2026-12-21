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
    @AppStorage("sfx_on") private var sfxOn: Bool = true
    @AppStorage("bgm_on") private var bgmOn: Bool = true
    @AppStorage("vibrate_on") private var vibrateOn: Bool = true
    @AppStorage("strong_fx") private var strongFx: Bool = false
    @AppStorage("card_anim") private var cardAnim: Bool = false
    @AppStorage("fx_master") private var fxMaster: Bool = true
    @AppStorage("kb_mode") private var kbMode: Bool = false
    @AppStorage("wz_copy_fix") private var copyFix: Bool = true
    @AppStorage("wz_ai_level") private var aiLevel: Int = 1
    @AppStorage("wz_card_scale") private var cardScale: Double = 1.0

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 14) {
                Text("声音").font(.system(size: 15, weight: .bold)).foregroundColor(Ink.paper)
                Toggle("音效", isOn: $sfxOn)
                    .foregroundColor(Ink.paper)
                    .onChange13(of: sfxOn) { v in
                        if v { SoundPlayer.shared.play("hit1") }
                    }
                Toggle("背景音乐", isOn: $bgmOn)
                Button { route = "crash" } label: {
                    HStack {
                        Text("崩溃日志").font(.system(size: 13)).foregroundColor(Ink.paper)
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 11)).foregroundColor(Ink.dim)
                    }
                    .padding(.horizontal, 10).frame(height: 34)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Ink.bg2))
                }
                .buttonStyle(PlainButtonStyle())
                    .foregroundColor(Ink.paper)
                    .onChange13(of: bgmOn) { _ in SoundPlayer.shared.refreshBGM() }
                Toggle("震动反馈", isOn: $vibrateOn)
                    .foregroundColor(Ink.paper)
            }
            .frame(width: 240)

            VStack(alignment: .leading, spacing: 14) {
                Text("画面").font(.system(size: 15, weight: .bold)).foregroundColor(Ink.paper)
                Toggle("战斗特效（总开关）", isOn: $fxMaster)
                    .foregroundColor(Ink.paper)
                    .onChange13(of: fxMaster) { v in
                        strongFx = v
                        cardAnim = v
                    }
                Toggle("更强打击效果", isOn: $strongFx).foregroundColor(Ink.paper).disabled(!fxMaster)
                Toggle("出牌动画", isOn: $cardAnim).foregroundColor(Ink.paper).disabled(!fxMaster)
                Toggle("外接键盘模式", isOn: $kbMode).foregroundColor(Ink.paper)
                HStack(spacing: 8) {
                    Text("AI 难度").font(.system(size: 12)).foregroundColor(Ink.paper)
                    ForEach(Array(["简单", "普通", "困难"].enumerated()), id: \.offset) { i, t in
                        Button { aiLevel = i } label: {
                            Text(t)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(aiLevel == i ? Ink.bg : Ink.paper)
                                .padding(.horizontal, 10).frame(height: 26)
                                .background(Capsule().fill(aiLevel == i ? Ink.gold : Color.white.opacity(0.08)))
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    Spacer()
                }
                HStack(spacing: 8) {
                    Text("手牌大小").font(.system(size: 12)).foregroundColor(Ink.paper)
                    ForEach(Array([("小", 0.85), ("中", 1.0), ("大", 1.18)].enumerated()), id: \.offset) { i, o in
                        Button { cardScale = o.1 } label: {
                            Text(o.0)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(abs(cardScale - o.1) < 0.02 ? Ink.bg : Ink.paper)
                                .padding(.horizontal, 10).frame(height: 26)
                                .background(Capsule().fill(abs(cardScale - o.1) < 0.02 ? Ink.gold : Color.white.opacity(0.08)))
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    Spacer()
                }
                Toggle("硬盘无限复制修复", isOn: $copyFix).foregroundColor(Ink.paper)
                Text("关掉「硬盘无限复制修复」后，硬盘每次出手都按满次数算（老版本的无限复制特性）。")
                    .font(.system(size: 10))
                    .foregroundColor(Ink.dim)
                    .fixedSize(horizontal: false, vertical: true)
                Text("更强打击效果：挨打时战场抖屏加闪红；出牌动画：牌从手牌滑进战场。")
                    .font(.system(size: 11))
                    .foregroundColor(Ink.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: 260)

            VStack(alignment: .leading, spacing: 10) {
                Text("更多").font(.system(size: 15, weight: .bold)).foregroundColor(Ink.paper)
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
                Spacer()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { SoundPlayer.shared.refreshBGM() }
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
        let value = portrait ? UIInterfaceOrientation.portrait.rawValue
                             : UIInterfaceOrientation.landscapeRight.rawValue
        UIDevice.current.setValue(value, forKey: "orientation")
        UIViewController.attemptRotationToDeviceOrientation()
    }
}
