import SwiftUI
import UIKit

// MARK: - 头像（照安卓 ProfileActivity：支持上传自己的图，没有图就用配色头像）

final class AvatarStore {
    static let shared = AvatarStore()
    private var cache: [String: UIImage] = [:]

    private func url(_ id: String) -> URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("wz_avatar_\(id).jpg")
    }

    func image(for id: String) -> UIImage? {
        if let c = cache[id] { return c }
        guard let d = try? Data(contentsOf: url(id)), let img = UIImage(data: d) else { return nil }
        cache[id] = img
        return img
    }

    func save(_ img: UIImage, for id: String) {
        let w: CGFloat = 256
        let scale = w / max(1, img.size.width)
        let size = CGSize(width: w, height: img.size.height * scale)
        UIGraphicsBeginImageContextWithOptions(size, true, 1)
        img.draw(in: CGRect(origin: .zero, size: size))
        let small = UIGraphicsGetImageFromCurrentImageContext() ?? img
        UIGraphicsEndImageContext()
        if let d = small.jpegData(compressionQuality: 0.86) {
            try? d.write(to: url(id))
        }
        cache[id] = small
    }

    func clear(for id: String) {
        try? FileManager.default.removeItem(at: url(id))
        cache.removeValue(forKey: id)
    }
}

struct AvatarView: View {
    var size: CGFloat = 44
    var body: some View {
        let acc = AccountStore.shared.current
        ZStack {
            if let img = AvatarStore.shared.image(for: acc.id) {
                Image(uiImage: img).resizable().scaledToFill()
            } else {
                Circle().fill(avatarColors[acc.avatar % avatarColors.count])
                Text(String(acc.name.prefix(1)))
                    .font(.system(size: size * 0.42, weight: .bold))
                    .foregroundColor(.white)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(Color.white.opacity(0.28), lineWidth: 1))
    }
}

// MARK: - 建号天数 / 每日签到（照安卓 ProfileActivity）

enum ProfileMeta {
    static func birth(_ id: String) -> Date {
        let k = "wz_birth_\(id)"
        if let t = UserDefaults.standard.object(forKey: k) as? Double {
            return Date(timeIntervalSince1970: t)
        }
        let now = Date()
        UserDefaults.standard.set(now.timeIntervalSince1970, forKey: k)
        return now
    }

    static func days(_ id: String) -> Int {
        let b = birth(id)
        let d = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: b),
                                                to: Calendar.current.startOfDay(for: Date())).day ?? 0
        return max(1, d + 1)
    }

    static func todayKey() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    static func claimedToday(_ id: String) -> Bool {
        UserDefaults.standard.string(forKey: "wz_daily_\(id)") == todayKey()
    }

    /// 每日 +5 五中币，一天只能领一次
    static func claimDaily(_ id: String) -> Bool {
        guard !claimedToday(id) else { return false }
        UserDefaults.standard.set(todayKey(), forKey: "wz_daily_\(id)")
        AccountStore.shared.addCoins(5)
        return true
    }

    /// 安卓的个人编号从 100086 起
    static func displayID(_ id: String) -> String {
        var h = 0
        for u in id.unicodeScalars { h = (h &* 31 &+ Int(u.value)) & 0x7fffffff }
        return "\(100086 + h % 900000)"
    }
}

// MARK: - 战绩（照安卓 Stats：总场次 / 胜场 / 冠军 / 胜率 / 历史）

struct StatRecord: Codable, Identifiable {
    var id: String = UUID().uuidString
    var mode: String
    var rank: Int
    var players: Int
    var win: Bool
    var coins: Int
    var date: Double
}

final class StatsStore: ObservableObject {
    static let shared = StatsStore()

    @Published var records: [StatRecord] = [] { didSet { save() } }

    private var key: String { "wz_stats_\(AccountStore.shared.current.id)" }

    init() { load() }

    func load() {
        if let d = UserDefaults.standard.data(forKey: key),
           let l = try? JSONDecoder().decode([StatRecord].self, from: d) {
            records = l
        }
    }

    private func save() {
        if let d = try? JSONEncoder().encode(Array(records.suffix(300))) {
            UserDefaults.standard.set(d, forKey: key)
        }
    }

    func record(mode: String, rank: Int, players: Int, win: Bool, coins: Int) {
        records.append(StatRecord(mode: mode, rank: rank, players: players, win: win,
                                  coins: coins, date: Date().timeIntervalSince1970))
    }

    var games: Int { records.count }
    var wins: Int { records.filter { $0.win }.count }
    var champ: Int { records.filter { $0.rank == 1 }.count }
    var rate: Int { games == 0 ? 0 : Int(Double(wins) * 100 / Double(games)) }
}

// MARK: - 个人中心

struct ProfileView: View {
    @ObservedObject var account = AccountStore.shared
    @ObservedObject var rank = RankStore.shared
    @ObservedObject var stats = StatsStore.shared
    @ObservedObject var store = CardStore.shared

    @State private var nameText = ""
    @State private var tip = ""
    @State private var showPicker = false
    @State private var showStats = false

    private var acc: Account { account.current }
    private var totalCards: Int { CardDB.pool.filter { $0.qinOnly != true }.count }
    private var ownedKinds: Int { store.owned.count }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 16) {
                    Button { showPicker = true } label: {
                        AvatarView(size: 76)
                            .overlay(
                                Text("换头像")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                    .background(Capsule().fill(Color.black.opacity(0.55)))
                                    .offset(y: 26)
                            )
                    }
                    .buttonStyle(PlainButtonStyle())

                    VStack(alignment: .leading, spacing: 5) {
                        Text(acc.name).font(.system(size: 20, weight: .heavy)).foregroundColor(Ink.paper)
                        Text("ID \(ProfileMeta.displayID(acc.id)) · 建号第 \(ProfileMeta.days(acc.id)) 天")
                            .font(.system(size: 11)).foregroundColor(Ink.dim)
                        HStack(spacing: 8) {
                            Text(RankStore.tiers[rank.tier])
                                .font(.system(size: 11, weight: .bold)).foregroundColor(Ink.gold)
                            Text(rank.isMax ? "已满段 · \(rank.points) 分" : "\(rank.progress)/100 · 距下一段 \(rank.toNext) 分")
                                .font(.system(size: 11)).foregroundColor(Ink.dim)
                            if rank.claimable() {
                                Button {
                                    let got = rank.claimDaily()
                                    tip = got > 0 ? "今日登录 +5 分" : "今天已经领过"
                                } label: {
                                    Text("领今日 5 分")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(Color(red: 0.165, green: 0.102, blue: 0))
                                        .padding(.horizontal, 8).padding(.vertical, 3)
                                        .background(Capsule().fill(Color(red: 1, green: 0.808, blue: 0.424)))
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("\(acc.coins)").font(.system(size: 22, weight: .heavy))
                            .foregroundColor(Color(red: 1, green: 0.81, blue: 0.42))
                        Text("五中币").font(.system(size: 10)).foregroundColor(Ink.dim)
                    }
                }

                HStack(spacing: 10) {
                    statBox("总场次", "\(stats.games)")
                    statBox("胜场", "\(stats.wins)")
                    statBox("冠军", "\(stats.champ)")
                    statBox("胜率", "\(stats.rate)%")
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        Text("图鉴").font(.system(size: 13)).foregroundColor(Ink.paper)
                        Text("\(ownedKinds) / \(totalCards)")
                            .font(.system(size: 13, weight: .bold)).foregroundColor(Ink.gold)
                        Spacer()
                        Button {
                            if ProfileMeta.claimDaily(acc.id) {
                                tip = "今日 +5 五中币已领取"
                                SoundPlayer.shared.play("dianwaimai_ok")
                            } else {
                                tip = "今天已经领过了"
                            }
                        } label: {
                            Text(ProfileMeta.claimedToday(acc.id) ? "今日已领" : "今日 +5 领取")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(ProfileMeta.claimedToday(acc.id) ? Ink.dim : Ink.bg)
                                .frame(width: 132, height: 34)
                                .background(RoundedRectangle(cornerRadius: 8)
                                                .fill(ProfileMeta.claimedToday(acc.id) ? Color.white.opacity(0.08) : Ink.gold))
                        }
                    }
                    ProgressView(value: Double(ownedKinds), total: Double(max(1, totalCards)))
                        .progressViewStyle(LinearProgressViewStyle(tint: Ink.gold))
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 10).fill(Ink.bg2))

                HStack(spacing: 8) {
                    Text("头像").font(.system(size: 12)).foregroundColor(Ink.paper)
                    ForEach(0..<avatarColors.count, id: \.self) { i in
                        Button {
                            AvatarStore.shared.clear(for: acc.id)
                            account.setAvatar(i)
                            tip = "已换成配色头像"
                        } label: {
                            Circle().fill(avatarColors[i])
                                .frame(width: 24, height: 24)
                                .overlay(Circle().stroke(Color.white.opacity(acc.avatar == i ? 0.9 : 0.15),
                                                         lineWidth: acc.avatar == i ? 2 : 1))
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    Button("相册") { showPicker = true }
                        .font(.system(size: 11, weight: .bold)).foregroundColor(Ink.bg)
                        .padding(.horizontal, 10).frame(height: 24)
                        .background(Capsule().fill(Ink.gold))
                    Spacer()
                }

                HStack(spacing: 10) {
                    TextField("", text: $nameText)
                        .placeholder(when: nameText.isEmpty) { Text("昵称").foregroundColor(Ink.dim) }
                        .foregroundColor(Ink.paper)
                        .padding(.horizontal, 10).frame(height: 36)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2))
                    Button("保存") {
                        let n = nameText.trimmingCharacters(in: .whitespaces)
                        if n.isEmpty { tip = "名字不能为空"; return }
                        account.rename(n)
                        tip = "名字已保存"
                    }
                    .font(.system(size: 14, weight: .bold)).foregroundColor(Ink.bg)
                    .frame(width: 76, height: 36)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Ink.green))
                }

                if !tip.isEmpty {
                    Text(tip).font(.system(size: 12)).foregroundColor(Ink.gold)
                }

                HStack(spacing: 10) {
                    navButton("战绩记录", "list.bullet.rectangle") { showStats = true }
                    NavigationLink(destination: AccountView()) { navLabel("账号切换", "person.crop.circle") }
                    NavigationLink(destination: AccountBackupView()) { navLabel("备份导出", "externaldrive") }
                    NavigationLink(destination: FriendsView()) { navLabel("好友", "person.2") }
                }
                Spacer(minLength: 0)
            }
            .padding(18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle("个人中心")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { nameText = acc.name }
        .sheet(isPresented: $showPicker) {
            ImagePicker { img in
                if let img = img {
                    AvatarStore.shared.save(img, for: acc.id)
                    tip = "头像已更新"
                }
                showPicker = false
            }
        }
        .sheet(isPresented: $showStats) { NavigationView { StatsView() } }
    }

    private func statBox(_ t: String, _ v: String) -> some View {
        VStack(spacing: 3) {
            Text(v).font(.system(size: 17, weight: .heavy)).foregroundColor(Ink.paper)
            Text(t).font(.system(size: 10)).foregroundColor(Ink.dim)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 9).fill(Ink.bg2))
    }

    private func navButton(_ t: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { navLabel(t, icon) }.buttonStyle(PlainButtonStyle())
    }

    private func navLabel(_ t: String, _ icon: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 16)).foregroundColor(Ink.gold)
            Text(t).font(.system(size: 11)).foregroundColor(Ink.paper)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 9).fill(Ink.bg2))
    }
}

// MARK: - 战绩页

struct StatsView: View {
    @ObservedObject var stats = StatsStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                box("总场次", "\(stats.games)")
                box("胜场", "\(stats.wins)")
                box("冠军", "\(stats.champ)")
                box("胜率", "\(stats.rate)%")
            }
            .padding(.horizontal, 14)

            Text("最近对局").font(.system(size: 13, weight: .bold)).foregroundColor(Ink.paper)
                .padding(.horizontal, 14)

            ScrollView {
                VStack(spacing: 6) {
                    if stats.records.isEmpty {
                        Text("还没打过对局。打完一局这里就有记录。")
                            .font(.system(size: 12)).foregroundColor(Ink.dim)
                            .padding(.top, 30)
                    }
                    ForEach(stats.records.reversed()) { r in
                        HStack(spacing: 10) {
                            Text(r.rank == 1 ? "冠" : "\(r.rank)")
                                .font(.system(size: 12, weight: .heavy))
                                .foregroundColor(r.rank == 1 ? Ink.bg : Ink.paper)
                                .frame(width: 26, height: 26)
                                .background(Circle().fill(r.rank == 1 ? Ink.gold : Color.white.opacity(0.1)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(r.mode) · \(r.players) 人")
                                    .font(.system(size: 12, weight: .semibold)).foregroundColor(Ink.paper)
                                Text(dateText(r.date))
                                    .font(.system(size: 9.5)).foregroundColor(Ink.dim)
                            }
                            Spacer()
                            Text(r.coins > 0 ? "+\(r.coins) 币" : "无币")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(r.coins > 0 ? Ink.green : Ink.dim)
                        }
                        .padding(.horizontal, 10).padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2))
                    }
                }
                .padding(.horizontal, 14)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle("战绩")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func box(_ t: String, _ v: String) -> some View {
        VStack(spacing: 3) {
            Text(v).font(.system(size: 16, weight: .heavy)).foregroundColor(Ink.paper)
            Text(t).font(.system(size: 10)).foregroundColor(Ink.dim)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 9).fill(Ink.bg2))
    }

    private func dateText(_ t: Double) -> String {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm"
        return f.string(from: Date(timeIntervalSince1970: t))
    }
}

// MARK: - 升段动画（照安卓 RankUpOverlay）

struct RankUpOverlay: View {
    var fromTier: Int
    var toTier: Int
    var onClose: () -> Void
    @State private var t0 = Date()
    @State private var closed = false

    private static let total: Double = 3.2

    var body: some View {
        TimelineView(.animation) { ctx in
            Canvas { g, size in
                draw(g, size: size, t: min(1, max(0, ctx.date.timeIntervalSince(t0) / Self.total)))
            }
        }
        .background(Color.black.opacity(0.001))
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .onAppear {
            t0 = Date()
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.total) { finish() }
            SoundPlayer.shared.play("dianwaimai_ok")
        }
        .ignoresSafeArea()
    }

    private func finish() {
        guard !closed else { return }
        closed = true
        onClose()
    }

    private func clamp(_ v: Double) -> Double { v < 0 ? 0 : (v > 1 ? 1 : v) }
    private func smooth(_ v: Double) -> Double { let x = clamp(v); return x * x * (3 - 2 * x) }
    private func backOut(_ v: Double) -> Double {
        let x = clamp(v), s = 1.9, u = x - 1
        return 1 + u * u * ((s + 1) * u + s)
    }

    private func draw(_ g: GraphicsContext, size: CGSize, t: Double) {
        let w = size.width, h = size.height
        let cx = w / 2, cy = h * 0.44
        let scrim = smooth(t / 0.12) * 0.88
        let fade = 1 - smooth((t - 0.86) / 0.14)

        // 1) 暗幕
        g.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)),
               with: .color(Color(red: 0.024, green: 0.031, blue: 0.047).opacity(scrim * fade)))
        if t < 0.06 { return }

        // 2) 背光
        let glow = smooth((t - 0.06) / 0.22) * fade
        g.fill(Path(ellipseIn: CGRect(x: cx - 230, y: cy - 230, width: 460, height: 460)),
               with: .radialGradient(Gradient(colors: [Color(red: 1, green: 0.827, blue: 0.478).opacity(0.40 * glow),
                                                       Color(red: 1, green: 0.761, blue: 0.290).opacity(0.13 * glow),
                                                       .clear]),
                                     center: CGPoint(x: cx, y: cy), startRadius: 0, endRadius: 230))

        // 3) 旋转光柱（12 根细长三角，慢转）
        let rayA = smooth((t - 0.14) / 0.3) * fade * 0.28
        if rayA > 0.004 {
            let rot = CGFloat(Date().timeIntervalSince(t0) * 0.012)
            for i in 0..<12 {
                let a = CGFloat(i) * .pi / 6 + rot
                let ca = cos(a), sa = sin(a)
                func pt(_ dx: CGFloat, _ dy: CGFloat) -> CGPoint {
                    CGPoint(x: cx + dx * ca - dy * sa, y: cy + dx * sa + dy * ca)
                }
                var r = Path()
                r.move(to: pt(-2.4, -58))
                r.addLine(to: pt(2.4, -58))
                r.addLine(to: pt(11, -300))
                r.addLine(to: pt(-11, -300))
                r.closeSubpath()
                g.fill(r, with: .color(Color(red: 1, green: 0.851, blue: 0.541).opacity(rayA)))
            }
        }

        // 4) 金环扩散（两道）
        ring(g, cx: cx, cy: cy, from: 0.16, to: 0.70, r0: 62, r1: 150, fade: fade, maxA: 0.75, t: t)
        ring(g, cx: cx, cy: cy, from: 0.30, to: 0.90, r0: 62, r1: 210, fade: fade, maxA: 0.42, t: t)

        // 5) 徽章
        let bp = clamp((t - 0.07) / 0.24)
        if bp <= 0 { return }
        let scale = bp < 1 ? 0.5 + 0.5 * backOut(bp) : 1 + 0.018 * sin(Date().timeIntervalSince(t0) / 0.26)
        let alphaB = smooth(bp * 2) * fade
        let R = 62 * scale

        // 外圈发光
        g.fill(Path(ellipseIn: CGRect(x: cx - R * 1.9, y: cy - R * 1.9, width: R * 3.8, height: R * 3.8)),
               with: .radialGradient(Gradient(colors: [Color(red: 1, green: 0.761, blue: 0.290).opacity(0.33 * alphaB),
                                                       Color(red: 1, green: 0.761, blue: 0.290).opacity(0.07 * alphaB),
                                                       .clear]),
                                     center: CGPoint(x: cx, y: cy), startRadius: R * 0.42, endRadius: R * 1.9))
        // 金色环
        g.stroke(Path(ellipseIn: CGRect(x: cx - R, y: cy - R, width: R * 2, height: R * 2)),
                 with: .color(Color(red: 1, green: 0.827, blue: 0.478).opacity(alphaB)), lineWidth: 4.5 * scale)
        g.stroke(Path(ellipseIn: CGRect(x: cx - R * 0.88, y: cy - R * 0.88, width: R * 1.76, height: R * 1.76)),
                 with: .color(Color(red: 1, green: 0.937, blue: 0.761).opacity(0.6 * alphaB)), lineWidth: 1.4 * scale)
        // 内盘
        g.fill(Path(ellipseIn: CGRect(x: cx - R * 0.84, y: cy - R * 0.84, width: R * 1.68, height: R * 1.68)),
               with: .radialGradient(Gradient(colors: [Color(red: 0.165, green: 0.192, blue: 0.251),
                                                       Color(red: 0.067, green: 0.078, blue: 0.106)]),
                                     center: CGPoint(x: cx, y: cy - R * 0.3), startRadius: 0, endRadius: R * 1.25))
        // 段位简称
        let short = Text(RankStore.shorts[min(RankStore.shorts.count - 1, max(0, toTier))])
            .font(.system(size: R * 0.62, weight: .bold))
            .foregroundColor(Color(red: 1, green: 0.871, blue: 0.604).opacity(alphaB))
        g.draw(g.resolve(short), at: CGPoint(x: cx, y: cy), anchor: .center)

        // 6) 文案
        drawText(g, "段 位 提 升", size: 17, color: Color(red: 1, green: 0.851, blue: 0.541),
                 x: cx, y: cy + 118, from: 0.26, dur: 0.12, t: t, fade: fade)
        drawText(g, RankStore.tiers[min(RankStore.tiers.count - 1, max(0, toTier))], size: 44, color: .white,
                 x: cx, y: cy + 176, from: 0.34, dur: 0.18, t: t, fade: fade)
        let fromName = RankStore.tiers[min(RankStore.tiers.count - 1, max(0, fromTier))]
        drawText(g, "\(fromName)  →  \(RankStore.tiers[min(RankStore.tiers.count - 1, max(0, toTier))])",
                 size: 15, color: Color(red: 0.722, green: 0.780, blue: 0.863),
                 x: cx, y: cy + 210, from: 0.44, dur: 0.14, t: t, fade: fade)

        // 7) 底部提示
        let hintA = smooth((t - 0.62) / 0.2) * fade * 0.55
        if hintA > 0.01 {
            let hint = Text("点击任意处继续")
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(hintA))
            g.draw(g.resolve(hint), at: CGPoint(x: cx, y: h - 42), anchor: .center)
        }
    }

    private func ring(_ g: GraphicsContext, cx: CGFloat, cy: CGFloat,
                      from: Double, to: Double, r0: CGFloat, r1: CGFloat,
                      fade: Double, maxA: Double, t: Double) {
        let v = clamp((t - from) / (to - from))
        if v <= 0 || v >= 1 { return }
        let e = 1 - (1 - v) * (1 - v)
        let r = r0 + (r1 - r0) * CGFloat(e)
        g.stroke(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)),
                 with: .color(Color(red: 1, green: 0.827, blue: 0.478).opacity((1 - v) * maxA * fade)),
                 lineWidth: 3.2 * CGFloat(1 - v) + 0.8)
    }

    private func drawText(_ g: GraphicsContext, _ s: String, size: CGFloat, color: Color,
                          x: CGFloat, y: CGFloat, from: Double, dur: Double, t: Double, fade: Double) {
        let v = clamp((t - from) / dur)
        if v <= 0 { return }
        let a = smooth(v) * fade
        let txt = Text(s).font(.system(size: size, weight: .bold)).foregroundColor(color.opacity(a))
        // 安卓是基线对齐，Canvas 用 center，往上抬 0.35 个字高才对得上
        g.draw(g.resolve(txt), at: CGPoint(x: x, y: y + (1 - smooth(v)) * 18 - size * 0.35), anchor: .center)
    }
}

// MARK: - 邀请好友进房（照安卓 InviteDialog：没有服务器就发邀请文本 / 房间名）

struct InviteSheet: View {
    var roomName: String
    @ObservedObject var friends = FriendsStore.shared
    @Environment(\.presentationMode) var presentation
    @State private var tip = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("邀请好友").font(.system(size: 19, weight: .heavy)).foregroundColor(Ink.paper)
            Text("房间：\(roomName)").font(.system(size: 12)).foregroundColor(Ink.dim)
            Button {
                UIPasteboard.general.string = "来打五中装备牌，房间：\(roomName)（同一个 Wi-Fi 打开联机对战 → 加入房间）"
                tip = "邀请内容已复制，发给好友就行"
            } label: {
                Text("复制邀请内容")
                    .font(.system(size: 14, weight: .bold)).foregroundColor(Ink.bg)
                    .frame(maxWidth: .infinity).frame(height: 40)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Ink.gold))
            }
            Text("好友").font(.system(size: 13, weight: .bold)).foregroundColor(Ink.paper)
            ScrollView {
                VStack(spacing: 6) {
                    if friends.list.isEmpty {
                        Text("好友名单还是空的，先去「好友」里加人。")
                            .font(.system(size: 12)).foregroundColor(Ink.dim)
                    }
                    ForEach(friends.list) { f in
                        HStack {
                            Text(f.name).font(.system(size: 13)).foregroundColor(Ink.paper)
                            Spacer()
                            Button {
                                UIPasteboard.general.string = "\(f.name)，来打五中装备牌，房间：\(roomName)"
                                tip = "已复制给 \(f.name)"
                            } label: {
                                Text("邀请")
                                    .font(.system(size: 12, weight: .bold)).foregroundColor(Ink.bg)
                                    .padding(.horizontal, 12).frame(height: 28)
                                    .background(Capsule().fill(Ink.green))
                            }
                        }
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2))
                    }
                }
            }
            if !tip.isEmpty { Text(tip).font(.system(size: 12)).foregroundColor(Ink.green) }
            Button("关闭") { presentation.wrappedValue.dismiss() }
                .font(.system(size: 13)).foregroundColor(Ink.dim)
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(20)
        .frame(maxWidth: 460)
        .background(Ink.bg.ignoresSafeArea())
    }
}

// MARK: - 系统相册选图（iOS 15 用 UIImagePickerController）

struct ImagePicker: UIViewControllerRepresentable {
    var onPick: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.sourceType = .photoLibrary
        p.delegate = context.coordinator
        return p
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coord { Coord(onPick: onPick) }

    final class Coord: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        var onPick: (UIImage?) -> Void
        init(onPick: @escaping (UIImage?) -> Void) { self.onPick = onPick }
        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onPick(info[.originalImage] as? UIImage)
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { onPick(nil) }
    }
}
