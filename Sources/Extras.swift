import SwiftUI

// MARK: - 排位（照安卓 Rank：六年级上~九年级下 八段，每段 100 分）

final class RankStore: ObservableObject {
    static let shared = RankStore()

    static let tiers = ["六年级上", "六年级下", "七年级上", "七年级下",
                        "八年级上", "八年级下", "九年级上", "九年级下"]
    static let shorts = ["六上", "六下", "七上", "七下", "八上", "八下", "九上", "九下"]
    static let seg = 100

    @Published var points: Int = 0 { didSet { save() } }
    @Published var best: Int = 0 { didSet { save() } }
    @Published var games: Int = 0 { didSet { save() } }
    @Published var loseStreak: Int = 0 { didSet { save() } }
    @Published var protectLeft: Int = 3 { didSet { save() } }
    @Published var lastDelta: Int = 0

    private var key: String { "wz_rank_\(AccountStore.shared.current.id)" }

    init() { load() }

    func load() {
        let d = UserDefaults.standard.dictionary(forKey: key) as? [String: Int] ?? [:]
        points = d["points"] ?? 0
        best = d["best"] ?? 0
        games = d["games"] ?? 0
        loseStreak = d["loseStreak"] ?? 0
        protectLeft = d["protectLeft"] ?? 3
    }

    private func save() {
        UserDefaults.standard.set(["points": points, "best": best, "games": games,
                                   "loseStreak": loseStreak, "protectLeft": protectLeft], forKey: key)
    }

    var tier: Int { min(Self.tiers.count - 1, max(0, points) / Self.seg) }
    var tierName: String { Self.tiers[tier] }
    var progress: Int {
        if tier == Self.tiers.count - 1 && points >= Self.tiers.count * Self.seg { return Self.seg }
        return max(0, points) % Self.seg
    }
    var toNext: Int { Self.seg - progress }

    @discardableResult
    func settle(win: Bool, rank: Int, players: Int, mode: Int, aiLevel: Int) -> Int {
        let before = points
        var delta: Int
        if win || rank == 1 {
            delta = 24
            if players >= 4 { delta += 3 }
        } else {
            delta = -18
            if rank == 2 { delta = Int((Double(delta) * 0.5).rounded()) }
            else if rank == 3 { delta = Int((Double(delta) * 0.25).rounded()) }
        }
        if aiLevel <= 0 { delta = Int((Double(delta) * 0.6).rounded()) }
        if mode != 0 { delta *= 2 }

        let newcomer = games < 10
        if delta < 0 {
            if newcomer {
                delta = 0
            } else if protectLeft > 0 {
                delta = 0
                protectLeft -= 1
            } else if loseStreak >= 3 {
                delta /= 2
            }
        }
        let oldTier = tier
        points = max(0, points + delta)
        best = max(points, best)
        games += 1
        if delta < 0 { loseStreak += 1 } else if win || rank == 1 { loseStreak = 0 }
        if tier > oldTier { protectLeft = 3 }
        lastDelta = points - before
        return lastDelta
    }
}

struct RankView: View {
    @ObservedObject var rank = RankStore.shared

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 6) {
                Text(rank.tierName)
                    .font(.system(size: 30, weight: .heavy))
                    .foregroundColor(Ink.gold)
                Text("\(rank.points) 分 · 历史最高 \(rank.best)")
                    .font(.system(size: 13))
                    .foregroundColor(Ink.paper.opacity(0.7))
            }
            .padding(.top, 18)

            VStack(spacing: 6) {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.08))
                        Capsule().fill(Ink.gold)
                            .frame(width: g.size.width * CGFloat(rank.progress) / 100)
                    }
                }
                .frame(height: 12)
                .padding(.horizontal, 60)
                Text(rank.tier == RankStore.tiers.count - 1 && rank.progress == 100
                     ? "已到最高段" : "距下一段还差 \(rank.toNext) 分")
                    .font(.system(size: 12))
                    .foregroundColor(Ink.dim)
            }

            HStack(spacing: 22) {
                statBox("总场次", "\(rank.games)")
                statBox("连败", "\(rank.loseStreak)")
                statBox("保分次数", "\(rank.protectLeft)")
                statBox("上一局", rank.lastDelta == 0 ? "±0" : (rank.lastDelta > 0 ? "+\(rank.lastDelta)" : "\(rank.lastDelta)"))
            }

            Text("规则同安卓：赢或第一 +24（四人以上 +27），第二 -9，第三 -5，其余 -18；前 10 局只加不扣，掉分有 3 次保分；玩法模式双倍。")
                .font(.system(size: 11))
                .foregroundColor(Ink.dim)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle("排位")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func statBox(_ t: String, _ v: String) -> some View {
        VStack(spacing: 4) {
            Text(v).font(.system(size: 18, weight: .bold)).foregroundColor(Ink.paper)
            Text(t).font(.system(size: 11)).foregroundColor(Ink.dim)
        }
        .frame(width: 84, height: 60)
        .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2))
    }
}

// MARK: - 兑换码（码表照安卓 RedemptionCodes）

final class RedemptionStore {
    static let shared = RedemptionStore()

    struct Reward {
        var coins: Int
        var cards: [String]
    }

    let codes: [String: Reward] = [
        "WZ2026": Reward(coins: 500, cards: []),
        "WZ5STAR": Reward(coins: 300, cards: ["zhongbiao", "quanti"]),
        "WZVIP888": Reward(coins: 1000, cards: ["football", "jixieyingpan"]),
        "WZ110K": Reward(coins: 110000, cards: [])
    ]

    private var key: String { "wz_redeemed_\(AccountStore.shared.current.id)" }

    func redeemed(_ code: String) -> Bool {
        let list = UserDefaults.standard.stringArray(forKey: key) ?? []
        return list.contains(code)
    }

    /// 返回 (成功, 提示)
    func redeem(_ raw: String) -> (Bool, String) {
        let code = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased().replacingOccurrences(of: " ", with: "")
        guard let r = codes[code] else { return (false, "兑换码不存在") }
        if redeemed(code) { return (false, "这个码在这个号上已经兑过了") }
        AccountStore.shared.addCoins(r.coins)
        var names: [String] = []
        for id in r.cards {
            CardStore.shared.add(id, 1)
            if let c = CardDB.card(id) { names.append(c.name) }
        }
        var list = UserDefaults.standard.stringArray(forKey: key) ?? []
        list.append(code)
        UserDefaults.standard.set(list, forKey: key)
        var msg = "兑换成功：五中币 +\(r.coins)"
        if !names.isEmpty { msg += "，牌 " + names.joined(separator: "、") }
        return (true, msg)
    }
}

struct RedeemView: View {
    @State private var text = ""
    @State private var msg = ""
    @State private var ok = false
    @ObservedObject var account = AccountStore.shared

    var body: some View {
        VStack(spacing: 16) {
            Text("兑换码")
                .font(.system(size: 22, weight: .heavy))
                .foregroundColor(Ink.paper)
                .padding(.top, 18)
            TextField("输入兑换码", text: $text)
                .textFieldStyle(PlainTextFieldStyle())
                .foregroundColor(Ink.paper)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .frame(width: 300)
                .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2))
                .autocapitalization(.allCharacters)
            Button {
                let r = RedemptionStore.shared.redeem(text)
                ok = r.0
                msg = r.1
                if r.0 { text = "" }
            } label: {
                Text("兑换")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Ink.bg)
                    .frame(width: 300, height: 40)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Ink.gold))
            }
            if !msg.isEmpty {
                Text(msg)
                    .font(.system(size: 13))
                    .foregroundColor(ok ? Ink.green : Ink.red)
            }
            Text("当前五中币 \(account.current.coins)")
                .font(.system(size: 12))
                .foregroundColor(Ink.dim)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle("兑换码")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 实验室：自定义牌

struct LabCard: Codable, Identifiable {
    var id: String
    var name: String
    var star: Int
    var kind: String      // attack / def / func
    var value: Int
    var ele: String       // phys / magic / true
    var desc: String
}

// 实验室「规则包」：自定义玩法模式的参数（照安卓实验室的玩法规则模组）
struct LabPack: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var name: String = "我的模式"
    var hp: Int = 10
    var handLimit: Int = 10
    var noWare: Bool = false
    var visible: Bool = false
    var bgAsset: String = ""
    var bgmName: String = ""
}

final class LabStore: ObservableObject {
    static let shared = LabStore()

    @Published var cards: [LabCard] = [] { didSet { save(); sync() } }
    @Published var packs: [LabPack] = [] { didSet { savePacks() } }
    @Published var activePackId: String = "" { didSet { UserDefaults.standard.set(activePackId, forKey: packKeyActive) } }

    private var packKey: String { "wz_lab_packs_\(AccountStore.shared.current.id)" }
    private var packKeyActive: String { "wz_lab_pack_active_\(AccountStore.shared.current.id)" }

    var activePack: LabPack? { packs.first { $0.id == activePackId } }

    var visiblePacks: [LabPack] { packs.filter { $0.visible } }

    func addPack(_ p: LabPack) { packs.append(p) }
    func removePack(_ id: String) {
        packs.removeAll { $0.id == id }
        if activePackId == id { activePackId = "" }
    }
    func updatePack(_ p: LabPack) {
        if let i = packs.firstIndex(where: { $0.id == p.id }) { packs[i] = p }
    }

    private func savePacks() {
        if let d = try? JSONEncoder().encode(packs) {
            UserDefaults.standard.set(d, forKey: packKey)
        }
    }

    private func loadPacks() {
        if let d = UserDefaults.standard.data(forKey: packKey),
           let l = try? JSONDecoder().decode([LabPack].self, from: d) {
            packs = l
        }
        activePackId = UserDefaults.standard.string(forKey: packKeyActive) ?? ""
    }

    private var key: String { "wz_lab_\(AccountStore.shared.current.id)" }

    init() { load() }

    func load() {
        if let d = UserDefaults.standard.data(forKey: key),
           let list = try? JSONDecoder().decode([LabCard].self, from: d) {
            cards = list
        }
        loadPacks()
        sync()
    }

    private func save() {
        if let d = try? JSONEncoder().encode(cards) {
            UserDefaults.standard.set(d, forKey: key)
        }
    }

    /// 把自定义牌变成引擎能用的 Card，塞进牌库池
    private func sync() {
        CardDB.custom = cards.compactMap { lc -> Card? in
            let kindSkill: [String: Any] = {
                switch lc.kind {
                case "attack":
                    return ["type": "attack", "kind": "attack", "val": lc.value, "ele": lc.ele, "text": lc.desc]
                case "def":
                    return ["type": "def", "kind": "def", "dmg": lc.value, "eleBlock": lc.ele,
                            "defMode": "block", "text": lc.desc]
                default:
                    return ["type": "func", "kind": "func", "text": lc.desc]
                }
            }()
            let obj: [String: Any] = [
                "id": lc.id, "name": lc.name, "stars": lc.star,
                "custom": true, "skills": [kindSkill]
            ]
            guard let d = try? JSONSerialization.data(withJSONObject: obj) else { return nil }
            return try? JSONDecoder().decode(Card.self, from: d)
        }
    }

    func add(name: String, star: Int, kind: String, value: Int, ele: String, desc: String) -> Bool {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return false }
        let lc = LabCard(id: "lab_\(UUID().uuidString.prefix(8))", name: n, star: star,
                         kind: kind, value: value, ele: ele, desc: desc)
        cards.append(lc)
        return true
    }

    func remove(_ id: String) {
        cards.removeAll { $0.id == id }
    }
}

struct LabView: View {
    @ObservedObject var lab = LabStore.shared
    @State private var name = ""
    @State private var star = 3
    @State private var kind = "attack"
    @State private var value = 3
    @State private var ele = "phys"
    @State private var desc = ""
    @State private var packName = "我的模式"
    @State private var packHp = "10"
    @State private var packHand = "10"
    @State private var packNoWare = false
    @State private var packVisible = false
    @State private var packBg = ""
    @State private var packBgm = ""

    private let bgOptions: [(String, String)] = [
        ("", "跟随模式"), ("menu_bg_classic", "经典"), ("menu_bg_snow", "极寒"),
        ("menu_bg_grass", "操场"), ("menu_bg_volley", "排球"), ("menu_bg_chaos", "狂轰"),
        ("menu_bg_qin", "大秦"), ("menu_bg_sanguo", "三国"), ("meeting_bg", "会议室"),
        ("river_field", "河流")
    ]
    private let bgmOptions: [(String, String)] = [
        ("", "跟随模式"), ("bgm", "默认 BGM"), ("chaos_bgm", "狂轰曲"),
        ("river_bgm", "河流曲"), ("yundongyuanjinxingqu", "运动员进行曲")
    ]

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            // 左：新建
            VStack(alignment: .leading, spacing: 8) {
                Text("新建自定义牌").font(.system(size: 15, weight: .bold)).foregroundColor(Ink.paper)
                field("牌名", $name)
                HStack(spacing: 6) {
                    Text("星级").font(.system(size: 12)).foregroundColor(Ink.dim)
                    ForEach(1...5, id: \.self) { i in
                        Button { star = i } label: {
                            Text("\(i)").font(.system(size: 12, weight: .bold))
                                .foregroundColor(star == i ? Ink.bg : Ink.paper)
                                .frame(width: 26, height: 24)
                                .background(RoundedRectangle(cornerRadius: 5).fill(star == i ? Ink.gold : Color.white.opacity(0.08)))
                        }
                    }
                }
                HStack(spacing: 6) {
                    Text("类型").font(.system(size: 12)).foregroundColor(Ink.dim)
                    ForEach(["attack", "def", "func"], id: \.self) { k in
                        Button { kind = k } label: {
                            Text(k == "attack" ? "攻击" : (k == "def" ? "防御" : "功能"))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(kind == k ? Ink.bg : Ink.paper)
                                .padding(.horizontal, 10).frame(height: 24)
                                .background(RoundedRectangle(cornerRadius: 5).fill(kind == k ? Ink.gold : Color.white.opacity(0.08)))
                        }
                    }
                }
                HStack(spacing: 6) {
                    Text(kind == "def" ? "格挡值" : "数值").font(.system(size: 12)).foregroundColor(Ink.dim)
                    ForEach([1, 2, 3, 5], id: \.self) { v in
                        Button { value = v } label: {
                            Text("\(v)").font(.system(size: 12, weight: .bold))
                                .foregroundColor(value == v ? Ink.bg : Ink.paper)
                                .frame(width: 26, height: 24)
                                .background(RoundedRectangle(cornerRadius: 5).fill(value == v ? Ink.gold : Color.white.opacity(0.08)))
                        }
                    }
                }
                HStack(spacing: 6) {
                    Text("伤害类型").font(.system(size: 12)).foregroundColor(Ink.dim)
                    ForEach(["phys", "magic", "true"], id: \.self) { e in
                        Button { ele = e } label: {
                            Text(e == "phys" ? "物理" : (e == "magic" ? "魔法" : "真伤"))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(ele == e ? Ink.bg : Ink.paper)
                                .padding(.horizontal, 8).frame(height: 24)
                                .background(RoundedRectangle(cornerRadius: 5).fill(ele == e ? Ink.gold : Color.white.opacity(0.08)))
                        }
                    }
                }
                field("技能描述", $desc)
                Button {
                    if lab.add(name: name, star: star, kind: kind, value: value, ele: ele, desc: desc) {
                        name = ""; desc = ""
                    }
                } label: {
                    Text("加入牌库")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Ink.bg)
                        .frame(maxWidth: .infinity).frame(height: 34)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Ink.gold))
                }
                Divider().background(Color.white.opacity(0.1))

                Text("自定义玩法模式（规则包）").font(.system(size: 14, weight: .bold)).foregroundColor(Ink.paper)
                field("模式名", $packName)
                HStack(spacing: 8) {
                    Text("血量上限").font(.system(size: 12)).foregroundColor(Ink.dim)
                    TextField("10", text: $packHp).keyboardType(.numberPad)
                        .textFieldStyle(PlainTextFieldStyle()).foregroundColor(Ink.paper)
                        .padding(.horizontal, 8).frame(width: 60, height: 26)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Ink.bg2))
                    Text("手牌上限").font(.system(size: 12)).foregroundColor(Ink.dim)
                    TextField("10", text: $packHand).keyboardType(.numberPad)
                        .textFieldStyle(PlainTextFieldStyle()).foregroundColor(Ink.paper)
                        .padding(.horizontal, 8).frame(width: 60, height: 26)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Ink.bg2))
                }
                HStack(spacing: 10) {
                    toggleChip("禁用仓库", packNoWare) { packNoWare.toggle() }
                    toggleChip("主菜单显示", packVisible) { packVisible.toggle() }
                }
                Menu {
                    ForEach(bgOptions, id: \.0) { o in
                        Button(o.1) { packBg = o.0 }
                    }
                } label: {
                    Text("战场底图：" + (bgOptions.first { $0.0 == packBg }?.1 ?? "跟随模式"))
                        .font(.system(size: 11)).foregroundColor(Ink.paper)
                        .padding(.horizontal, 9).frame(height: 26)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.08)))
                }
                Menu {
                    ForEach(bgmOptions, id: \.0) { o in
                        Button(o.1) { packBgm = o.0 }
                    }
                } label: {
                    Text("背景音乐：" + (bgmOptions.first { $0.0 == packBgm }?.1 ?? "跟随模式"))
                        .font(.system(size: 11)).foregroundColor(Ink.paper)
                        .padding(.horizontal, 9).frame(height: 26)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.08)))
                }
                Button {
                    lab.addPack(LabPack(name: packName.isEmpty ? "我的模式" : packName,
                                        hp: Int(packHp) ?? 10,
                                        handLimit: Int(packHand) ?? 10,
                                        noWare: packNoWare, visible: packVisible,
                                        bgAsset: packBg, bgmName: packBgm))
                } label: {
                    Text("保存规则包")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Ink.bg)
                        .frame(maxWidth: .infinity).frame(height: 30)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Ink.green))
                }
                if !lab.packs.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(lab.packs) { p in
                            HStack(spacing: 6) {
                                Text(p.name).font(.system(size: 11, weight: .semibold)).foregroundColor(Ink.paper)
                                Text("\(p.hp)血/\(p.handLimit)手").font(.system(size: 9)).foregroundColor(Ink.dim)
                                Spacer()
                                Button(lab.activePackId == p.id ? "已启用" : "启用") {
                                    lab.activePackId = lab.activePackId == p.id ? "" : p.id
                                }
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(lab.activePackId == p.id ? Ink.green : Ink.dim)
                                Button("删") { lab.removePack(p.id) }
                                    .font(.system(size: 9)).foregroundColor(Ink.red)
                            }
                        }
                    }
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Ink.bg2.opacity(0.6)))
                }
                Spacer()
            }
            .frame(width: 320)

            // 右：我的自定义牌
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 10) {
                    ForEach(lab.cards) { lc in
                        VStack(spacing: 3) {
                            if let c = CardDB.card(lc.id) {
                                CardFace(card: c, width: 88)
                            }
                            Text(lc.name).font(.system(size: 11, weight: .semibold)).foregroundColor(Ink.paper).lineLimit(1)
                            Text(skillLine(lc))
                                .font(.system(size: 9)).foregroundColor(Ink.dim)
                            Button { lab.remove(lc.id) } label: {
                                Text("删除").font(.system(size: 10))
                                    .foregroundColor(Ink.red)
                            }
                        }
                        .padding(5)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2.opacity(0.7)))
                    }
                }
                .padding(4)
            }
        }
        .padding(16)
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle("实验室")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func toggleChip(_ t: String, _ on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.system(size: 11, weight: .semibold))
                .foregroundColor(on ? Ink.bg : Ink.paper)
                .padding(.horizontal, 9).frame(height: 24)
                .background(RoundedRectangle(cornerRadius: 6).fill(on ? Ink.gold : Color.white.opacity(0.08)))
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func skillLine(_ lc: LabCard) -> String {
        let head: String
        switch lc.kind {
        case "def": head = "格挡"
        case "attack": head = "伤害"
        default: head = "数值"
        }
        return "\(lc.star)星 · " + head + "\(lc.value)"
    }

    private func field(_ title: String, _ b: Binding<String>) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.system(size: 12)).foregroundColor(Ink.dim).frame(width: 56, alignment: .leading)
            TextField("", text: b)
                .textFieldStyle(PlainTextFieldStyle())
                .foregroundColor(Ink.paper)
                .padding(.horizontal, 8).frame(height: 26)
                .background(RoundedRectangle(cornerRadius: 6).fill(Ink.bg2))
        }
    }
}
