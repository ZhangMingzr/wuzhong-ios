import Foundation

// MARK: - 技能（与安卓 wz.card.com.Skill 字段一一对应，全部按缺省可空处理）

struct DotEffect: Codable {
    var val: Int?
    var turns: Int?
}

struct Skill: Codable, Identifiable {
    var type: String?
    var val: Int?
    var ele: String?
    var text: String?

    // 攻击类
    var half: Bool?
    var quarter: Bool?
    var multiHit: Int?
    var sweep: Bool?
    var sweepCount: Int?
    var aoe: Int?
    var allOthers: Bool?
    var allInclusive: Bool?
    var trueDmg: Bool?
    var destroyHand: Bool?
    var virus: Bool?
    var withControl: Bool?
    var control: Bool?
    var steal: Bool?
    var passiveDodge: Bool?
    var dot: DotEffect?
    var drawOnHit: Int?
    var reflectMagicVal: Int?

    // 防御类
    var defMode: String?
    var dmg: Int?
    var eleBlock: String?
    var defOnly: String?
    var reflectPhys: Bool?
    var reflectVal: Int?
    var destroyOnDef: Bool?
    var reflect: Bool?
    var dismantle: Bool?
    var transferAll: Bool?
    var shieldBy: Bool?
    var keepDef: Bool?
    var lethalOnly: Bool?
    var randomTransfer: Bool?

    // 功能类
    var heal: Int?
    var draw: Int?
    var ammo: Int?
    var sleep: Bool?
    var immuneControl: Bool?
    var roundInvincible: Bool?
    var selfDodge: Int?
    var ctrlTurns: Int?
    var copySkill: Int?
    var stealCard: Bool?
    var stealSelect: Bool?
    var stealCount: Int?
    var bottleSteal: Bool?
    var takeBack: Bool?
    var extraPlays: Int?
    var delayedGas: Int?
    var sell: Int?
    var clearControl: Bool?
    var takeBackAny: Bool?
    var bag: Bool?
    var disguise: Bool?

    // 新牌扩展
    var randomKill: Bool?
    var slideCurse: Int?
    var hpScramble: Bool?
    var sweepHand: Bool?
    var sweepAway: Bool?
    var physBlockVal: Int?
    var transformTea: Bool?
    var candyDrawPct: Int?
    var candyCtrlPct: Int?
    var candyUses: Int?
    var crashPct: Int?
    var crashHp: Int?
    var crashCtrl: Int?
    var sweepOnDef: Bool?
    var selfCtrl: Int?
    var rewardAfterCtrl: String?
    var toolRoomPool: String?
    var hateTurns: Int?
    var maxHpSet: Int?
    var randomStatus: Bool?
    var delayedRandomStatus: Bool?
    var reflectOnce: Bool?
    var wolfExecute: Bool?
    var periodicDrawTurns: Int?
    var periodicDrawCards: Int?
    var farmTurns: Int?
    var handReset: Bool?
    var infectAll: Bool?
    var selfImmunoMagic: Int?
    var snowman: Int?
    var outdoorBin: Bool?
    var forceDiscard: Int?
    var swapHand: Bool?
    var piercePct: Int?

    var takeRoundCards: Bool?
    var selfVirus: Bool?
    var spyRounds: Int?
    var cdDrive: Bool?
    var ctrlBreakPct: Int?
    var ctrlBreakSelfDmg: Int?
    var slipHp: Int?
    var takeBack2: Bool?
    var drawStar3: Bool?
    var drawAfterCopy: Int?
    var removeBuff: Bool?
    var permDmgUp: Int?
    var permPhysBlockUp: Int?
    var taunt: Bool?
    var muscleDmg: Int?
    var killDirect: Bool?
    var unplayable: Bool?
    var clearOneNeg: Bool?
    var gainCardId: String?
    var infectPct: Int?
    var extraVal: Int?
    var extraEle: String?
    var controlAttackerOnDef: Bool?
    var coldOnly: Bool?

    // 装备类
    var eq: String?
    var turns: Int?

    // 三国
    var sgNoDraw: Bool?
    var sgBorrow: Bool?
    var sgBurn: Bool?
    var sgDraft: Bool?
    var sgOath: Bool?
    var sgNoWeiEarly: Bool?

    // 大会议室
    var wipeTable: Int?
    var giveCleaning: Bool?
    var freezeCold: Int?

    // 2026-12-14 批次
    var noBlock: Bool?
    var repeatPlay: Bool?
    var dmgTrueTurns: Int?
    var ctrlAllOthers: Bool?
    var immuneCtrlTurns: Int?
    var reviveOnce: Bool?
    var blockBoth: Bool?
    var blockVehicle: Bool?
    var blockAllNonTrue: Bool?
    var killMagic: Bool?
    var randomKillCount: Int?
    var equipPersist: Bool?
    var permDmgMul: Int?
    var equipImmuneCtrl: Bool?
    var coldBreak: String?
    var coldTurnId: String?
    var coldSelfCtrl: Int?
    var delayGainId: String?
    var delayGainTurns: Int?
    var delayGainFailPct: Int?
    var delayGainCtrl: Int?
    var ctrlTargetTurns: Int?
    var thenTransformId: String?
    var stealBuff: Bool?
    var returnIfNoBuff: Bool?
    var healIfHit: Int?
    var noiseTurns: Int?
    var noiseDmg: Int?
    var noiseDraw: Int?
    var clearAllNeg: Bool?
    var buyDelayed: Bool?
    var buyDelayTurns: Int?
    var immuneAllNeg: Bool?
    var weakDmgUp: Int?
    var chainTurns: Int?
    var milkTeaPct: Int?
    var peekHand: Bool?
    var pickFromDeck: Bool?
    var reuseUses: Int?
    var choiceHealDmg: Bool?

    var id: String { (type ?? "?") + "|" + (text ?? "") }

    // 便捷取值（安卓里默认 false / 0）
    func b(_ v: Bool?) -> Bool { v ?? false }
    func i(_ v: Int?) -> Int { v ?? 0 }

    var kind: String { type ?? "func" }
    var kindName: String { Skill.kindName(kind) }
    var elementName: String? {
        switch ele {
        case "phys": return "物理"
        case "magic": return "魔法"
        default: return nil
        }
    }
    var describe: String { text ?? "" }

    static func kindName(_ k: String) -> String {
        switch k {
        case "attack": return "攻击"
        case "def": return "防御"
        case "control": return "控制"
        case "equip": return "装备"
        default: return "功能"
        }
    }

    /// 防御型装备的 eq 白名单（与安卓 Game.isDefensiveEquip 对齐）：口罩、静音耳机、疫苗、护具、盾、永久防御、免控
    static func isDefensiveEquip(_ eq: String?) -> Bool {
        guard let e = eq else { return false }
        return ["headphoneMagic", "kouzhaoArmor", "immuno_magic", "physBlock1", "physBlock2",
                "adminGuard", "transferBoot", "immune_ctrl", "immune_neg"].contains(e)
    }
}

// MARK: - 牌

struct Card: Codable, Identifiable {
    var id: String
    var name: String
    var stars: Int?
    var skills: [Skill]?
    var qinOnly: Bool?
    var sgOnly: Bool?
    var redStar: Bool?
    var ranged: Bool?
    var virtual: Bool?
    var custom: Bool?
    var snowCount: Int?
    var copyRemain: Int?
    var freezeLeft: Int?

    var starCount: Int {
        let s = stars ?? 1
        return min(max(s, 1), 5)
    }
    var skillList: [Skill] { skills ?? [] }

    var mainKind: String {
        guard let first = skillList.first else { return "func" }
        return first.kind
    }
    var mainKindName: String { Skill.kindName(mainKind) }

    /// 能不能挡伤害：防御技能，或挂上去一直挡伤害的防御型装备（口罩、静音耳机、疫苗、护具、盾、免控）
    var hasDefense: Bool {
        skillList.contains { s in
            s.kind == "def" || (s.kind == "equip" && Skill.isDefensiveEquip(s.eq))
        }
    }

    /// 纯防御牌：一张也主动打不出去（没有攻击技能、没有主动功能技能），只剩防御用：
    /// 修正带、橡皮、垃圾桶盖、口罩、静音耳机、太极拳这类
    var isPureDefense: Bool {
        let list = skillList
        if list.isEmpty { return false }
        if hasAttack { return false }
        for s in list {
            if s.kind == "def" { continue }
            if s.kind == "equip" && Skill.isDefensiveEquip(s.eq) { continue }
            return false   // 带主动功能（控制/摸牌/回血/复制）的不算纯防御
        }
        return hasDefense
    }

    var activeSkillIndexes: [Int] {
        var out: [Int] = []
        for (i, s) in skillList.enumerated() where s.kind != "def" {
            out.append(i)
        }
        return out
    }

    var hasAttack: Bool { skillList.contains { $0.kind == "attack" } }
    var isDefOnly: Bool { let l = skillList; return !l.isEmpty && l.allSatisfy { $0.kind == "def" } }
    var typeName: String {
        hasAttack && isDefOnly ? "攻防牌" : hasAttack ? "攻击牌" : isDefOnly ? "防御牌" : "功能牌"
    }
    var effectText: String {
        skillList.compactMap { ($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
            .joined(separator: "\n")
    }

    var tags: [String] {
        var t: [String] = []
        if qinOnly == true { t.append("大秦") }
        if sgOnly == true { t.append("三国") }
        if redStar == true { t.append("红星") }
        if ranged == true { t.append("远程") }
        return t
    }

    var searchKey: String { (name + " " + id).lowercased() }
}

enum CardDB {
    static let all: [Card] = load()
    /// 实验室自定义牌（本地造，参与牌堆与图鉴）
    static var custom: [Card] = []
    static var pool: [Card] { all + custom }

    private static func load() -> [Card] {
        guard let url = Bundle.main.url(forResource: "cards", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        if let list = try? JSONDecoder().decode([Card].self, from: data) { return list }
        return []
    }

    static let aliases: [String: String] = [
        "502jiaoshui": "n502jiaoshui",
        "naichabing": "mixuebingbingnaicha"
    ]

    static func assetName(_ id: String) -> String { aliases[id] ?? id }

    static var count: Int { all.count }

    static func card(_ id: String) -> Card? { byId[id] }

    static var byId: [String: Card] {
        var m: [String: Card] = [:]
        for c in all { m[c.id] = c }
        for c in custom { m[c.id] = c }
        return m
    }
}

// MARK: - 建牌堆（照安卓 Game.buildDeck / deckAllowed）

enum ModeKind: Int, CaseIterable {
    case classic = 0     // 经典
    case cold = 1        // 极寒
    case field = 2       // 操场草坪
    case volley = 3      // 排球场
    case chaos = 4       // 狂轰乱炸
    case qin = 5         // 大秦
    case river = 6       // 河流战争
    case sanguo = 7      // 三国
    case meeting = 8     // 四楼大会议室

    var title: String {
        switch self {
        case .classic: return "经典模式"
        case .cold: return "极寒模式"
        case .field: return "操场草坪"
        case .volley: return "排球场"
        case .chaos: return "狂轰乱炸"
        case .qin: return "大秦模式"
        case .river: return "河流战争"
        case .sanguo: return "三国模式"
        case .meeting: return "四楼大会议室"
        }
    }

    var minPlayers: Int {
        switch self {
        case .qin, .sanguo: return 6
        default: return 2
        }
    }
}

enum DeckBuilder {
    static let chaosCards: Set<String> = ["mudengzi", "tiejiazi", "diaosedianzi", "zhuozishangdengzi"]
    static let meetingCards: Set<String> = ["mabu", "shiyiyangdemabu", "xieshuazi", "shuipen", "matong",
                                            "yizi", "shiyongxiaosuda", "zhuozi", "tuobu", "fenfen", "fenbitou"]
    static let rare: Set<String> = ["xinguan", "van", "tietuguan", "chanche", "chaojisaozhou", "tuankan",
                                    "hanjiaxiaomao", "cilei", "huailedeshizhong", "wuzhonghonglanxiaofu",
                                    "zhongbiaopro", "xiangpi", "bijibendiannao", "zuqiuwang", "jiangzhuang",
                                    "chanchehong"]

    // 极寒：被冻坏、出了没效果的牌（出了当场报废，钟表例外变成坏了的时钟收回手里）
    static let coldDead: Set<String> = ["zhongbiao", "zhongbiaopro", "zhujieren", "fasheqi", "mugong", "guangbo",
                                    "yingshoutai", "jixieyingpan", "upan", "nongfusanquan", "kongshuiping",
                                    "tiaosheng", "zhujieshe", "shiyangdefengshan", "xiaofengshan",
                                    "hanjialaoshu", "dapaofeibo",
                                    "tuolaji", "qiche", "diansanlun", "shouji", "wawayu", "wawayu2", "shengqidejingboyu"]
    // 极寒：冻成冰的茶饮，主动打出变成 2 物理攻击牌，不能回血、不能当防御牌
    static let frozenTea: Set<String> = ["datongbinghongcha", "math_tea", "fly_tea", "geyebinghongcha", "mixuebingbingnaicha"]

    static func allowed(_ d: Card, mode: ModeKind) -> Bool {
        if d.virtual == true { return false }
        // coldOnly：只有极寒模式才拿得到的技能牌
        let coldOnly = d.skillList.contains { $0.coldOnly == true }
        if coldOnly && mode != .cold { return false }
        switch mode {
        case .chaos: return chaosCards.contains(d.id)
        case .meeting: return meetingCards.contains(d.id)
        case .qin: return d.qinOnly == true
        case .sanguo: return (d.qinOnly == true && d.id != "daqinlvfa") || d.sgOnly == true
        default:
            if d.custom == true { return true }
            if d.qinOnly == true { return false }
            if d.sgOnly == true { return false }
            if d.id == "xuekuai" { return false }
            if mode != .cold && ["xueqiu", "bingliuzi", "manxuedeqiao"].contains(d.id) { return false }
            return true
        }
    }

    static func meetingCopies(_ id: String) -> Int {
        switch id {
        case "mabu": return 16
        case "xieshuazi": return 8
        case "yizi": return 10
        case "fenbitou": return 10
        case "tuobu": return 8
        case "fenfen": return 8
        case "shuipen": return 6
        case "shiyiyangdemabu": return 5
        case "matong": return 5
        case "shiyongxiaosuda": return 5
        case "zhuozi": return 5
        default: return 4
        }
    }

    static func sgCopies(_ id: String) -> Int {
        switch id {
        case "bingliangduan": return 6
        case "guohechaiqiao": return 6
        case "kongzhipai": return 4
        case "jiedaosharen": return 4
        case "xietianzi": return 3
        case "huoshaolianying": return 2
        case "sanguimaolu": return 2
        case "baguazhen": return 4
        default: return 1
        }
    }

    static func build(mode: ModeKind, seed: UInt64 = UInt64(Date().timeIntervalSince1970)) -> [Card] {
        var rng = SeededRandom(seed: seed)
        var deck: [Card] = []
        let all = CardDB.pool

        if mode == .meeting {
            for d in all where allowed(d, mode: mode) {
                let n = meetingCopies(d.id)
                for _ in 0..<n { deck.append(d) }
            }
            deck.shuffle(using: &rng)
            return deck
        }
        if mode == .chaos {
            for d in all where chaosCards.contains(d.id) {
                let n = d.id == "tiejiazi" ? 0 : 40
                for _ in 0..<n { deck.append(d) }
            }
            deck.shuffle(using: &rng)
            return deck
        }
        if mode == .sanguo {
            for d in all where allowed(d, mode: mode) {
                if d.id == "chanchehong" { continue }
                let n = d.sgOnly == true ? sgCopies(d.id) : 8
                for _ in 0..<n { deck.append(d) }
            }
            deck.shuffle(using: &rng)
            return deck
        }

        let giveRedChanche = rng.nextDouble() < 0.01
        let giveChengnan = rng.nextDouble() < 0.05
        let giveTieBall = rng.nextDouble() < 0.01
        // 屎一样的跑操音乐：一局只有 2.5% 概率发到，整局最多一张
        let givePaocao = rng.nextDouble() < 0.025
        for d in all where allowed(d, mode: mode) {
            if d.id == "chanchehong" {
                if giveRedChanche { deck.append(d) }
                continue
            }
            if d.id == "chengnanlaohu" {
                if giveChengnan { deck.append(d) }
                continue
            }
            // 铁实心球：一局只有 1% 概率发到，整局最多一张
            if d.id == "tieshixinqiu" {
                if giveTieBall { deck.append(d) }
                continue
            }
            // 跑操音乐：一局只有 2.5% 概率发到，整局最多一张
            if d.id == "shiyiyangdepaocaoyinyue" {
                if givePaocao { deck.append(d) }
                continue
            }
            deck.append(d)
            if !rare.contains(d.id) { deck.append(d) }
            if !rare.contains(d.id) && d.isPureDefense {
                deck.append(d)
                deck.append(d)
            }
        }
        // 关键防御牌保底：口罩、静音耳机、垃圾桶盖、美国队长的盾，每局至少各 3 张
        for id in ["kouzhao", "jingyin", "lajitonggai", "meiguodun"] {
            guard let d = all.first(where: { $0.id == id }), allowed(d, mode: mode) else { continue }
            var have = deck.filter { $0.id == id }.count
            while have < 3 {
                deck.append(d)
                have += 1
            }
        }
        // 防御牌比例兜底：整局防御牌不低于 40%（照安卓 ensureDefenseRatio）：
        // 先补纯被动防御牌（口罩/静音耳机/垃圾桶盖/修正带/橡皮），不够再补带攻击的防御牌
        var defCount = deck.filter { $0.hasDefense }.count
        if defCount * 10 <= deck.count * 4 {
            let allowedDef = all.filter { allowed($0, mode: mode) && $0.hasDefense }
            var order = allowedDef.filter { $0.isPureDefense }
            order.append(contentsOf: allowedDef.filter { !$0.isPureDefense })
            order.shuffle(using: &rng)
            var i = 0, guardCount = 0
            while defCount * 10 <= deck.count * 4 && !order.isEmpty && guardCount < 600 {
                deck.append(order[i % order.count])
                i += 1
                guardCount += 1
                defCount += 1
            }
        }
        deck.shuffle(using: &rng)
        return deck
    }
}

// 可复现随机
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
    mutating func nextDouble() -> Double {
        Double(next() % 100000) / 100000.0
    }
    mutating func nextInt(_ bound: Int) -> Int {
        guard bound > 0 else { return 0 }
        return Int(next() % UInt64(bound))
    }
}
