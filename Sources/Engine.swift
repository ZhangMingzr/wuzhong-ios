import Foundation
import SwiftUI

// MARK: - 运行时玩家（照安卓 wz.card.com.Player）

final class Player: Identifiable {
    let index: Int
    var name: String
    var isAI: Bool
    var hp: Int = 10
    var maxHp: Int = 10

    var hand: [Card] = []
    var equips: [Card] = []

    var bonusDmg: Int = 0
    var dmgMul: Int = 1
    var permPhysBlock: Int = 0
    var ammo: Int = 0
    var extraPlays: Int = 0
    var extraPlaysNext: Int = 0   // 强力胶棒：已粘住的累计次数，从下个自己回合起每回合多出这么多张（跨回合不清零）
    var burst: Int = 0

    var controlled: Bool = false
    var ctrlTurns: Int = 0
    var controlSkipped: Bool = false   // 被控后是否已跳过一次出牌（该轮保持控制，下轮恢复）
    var ctrlChain: Int = 0             // 连续被控跳过回合数，满 3 回合强制挣脱
    var seenTurnSerial: Int = -1       // 已处理过哪一次回合推进，防同一回合重复 beginTurn
    var virus: Int = 0
    var dot: Int = 0
    var dotVal: Int = 1

    var deathsave: Bool = false
    var ondraw: Bool = false
    var sleep: Bool = false
    var immuneControl: Bool = false
    var immuneCtrlTurns: Int = 0
    var roundInvincible: Bool = false
    var reviveOnce: Bool = false

    var immunoMagic: Int = 0
    var headphoneMagic: Int = 0
    var maskMagic: Int = 0
    var reflectAllMagic: Int = 0
    var reflectOnce: Bool = false

    var hate: [Int: Int] = [:]
    var dead: Bool = false
    var handReset: Bool = false
    var periodicLeft: Int = 0
    var periodicCards: Int = 0
    var periodicTurns: Int = 0

    var tauntBy: Int? = nil
    var lastPlayed: Card? = nil
    var lastPlayed2: Card? = nil

    var colorIndex: Int = 0
    var team: String? = nil
    var skipWall: Bool = false      // 大秦：免被抓修长城
    var xiangyu: Bool = false       // 大秦：项羽状态（无防御，血<3 自刎）
    var qinKing: Bool = false       // 大秦：秦始皇（每回合抓人修长城）
    var qinRevived: Bool = false    // 大秦：已用掉一次满血复活
    // 训练场/标签口径与安卓对齐用（安卓引擎里这些是真状态）
    var curseSlideLeft: Int = 0     // 滑飞
    var dodgeCount: Int = 0         // 闪避
    var spyLeft: Int = 0            // 伪装
    var snowmanLeft: Int = 0        // 雪人
    var keepWarm: Int = 0           // 保暖
    var slipLeft: Int = 0           // 滑倒
    var physBlock: Int = 0          // 防御+N
    var coldControl: Bool = false    // 冻手（极寒冰控，区别于普通被控）
    var atkStreak: Int = 0          // 极寒：连续主动出牌计数，满 3 下回合冻手
    var muscleArmed: Bool = false   // 练肌肉（武装中，尚未转化为伤害）
    var jin: Bool = false            // 三国·晋
    var zhuhou: Bool = false         // 三国·诸侯
    var revivedKing: Bool = false    // 复活过的人（陈胜吴广→霸王）

    var id: Int { index }

    init(index: Int, name: String, isAI: Bool, colorIndex: Int) {
        self.index = index
        self.name = name
        self.isAI = isAI
        self.colorIndex = colorIndex
    }

    var alive: Bool { !dead && hp > 0 }
    var hpText: String { "\(max(0, hp))/\(maxHp)" }
    var hpRatio: CGFloat { maxHp > 0 ? max(0, CGFloat(hp) / CGFloat(maxHp)) : 0 }

    var hasAttackSkill: Bool {
        for c in hand {
            for i in c.activeSkillIndexes where c.skillList[i].kind == "attack" {
                return true
            }
        }
        return false
    }
}

struct DefenseRequest: Identifiable, Codable {
    var id = UUID()
    var attackerName: String
    var cardName: String
    var dmg: Int
    var ele: String
    var isControl: Bool
    var killMagic: Bool = false
    var validIndexes: [Int]
}

/// 路灯 / 显卡：把对方一手牌摊在屏幕上（对齐安卓 showEnemyHand）
struct EnemyHandInfo: Identifiable {
    let id = UUID()
    let title: String
    let cards: [Card]
}

// MARK: - 引擎

final class GameEngine: ObservableObject {
    @Published var tick: Int = 0
    @Published var logLines: [String] = []
    @Published var gameOver: Bool = false
    @Published var winnerName: String? = nil
    @Published var battleCard: Card? = nil
    /// 本轮退回手牌的牌（钓钩没钩到增益这类）：结束时不进弃牌堆
    var handReturnedCard: Card? = nil
    @Published var battleDefenseCard: Card? = nil
    @Published var defenseRequest: DefenseRequest? = nil
    /// 路灯照亮 / 显卡偷看：待展示的对方手牌（界面层弹出手牌查看窗）
    @Published var enemyHand: EnemyHandInfo? = nil
    @Published var myTurn: Bool = false
    /// 狂轰乱炸·彻底疯狂：无回合制、不能防御、手牌上限 100、铁架/桌凳 3 物理、垫子 2 魔法
    @Published var chaosCrazy: Bool = false
    static let chaosAttackIDs: Set<String> = ["tiejiazi", "zhuozishangdengzi", "diaosedianzi"]
    @Published var busy: Bool = false
    @Published var roundNo: Int = 1
    @Published var turnPlayerName: String = ""
    @Published var rankList: [String] = []
    @Published var hitFlash: Int = 0
    @Published var hitTarget: Int = -1
    @Published var hitValue: Int = 0
    @Published var attackTick: Int = 0
    @Published var attackTarget: Int = -1

    let mode: ModeKind
    var sgTeam: String = "shu"
    private(set) var players: [Player] = []
    var deck: [Card] = []
    var discard: [Card] = []
    var turnIdx: Int = 0
    /// 回合推进流水号：每推进一次 +1，用来识别"同一回合被重复 beginTurn"
    var turnSerial: Int = 0
    var pendingGas: Int = 0
    /// 跑操音乐：本次攻击是「听死」，没被挡就直接致死（对齐安卓 pendingKillMagic）
    private var pendingKillMagic = false
    /// 广播控制器：被控住的人（索引）与《运动员进行曲》是否在放（对齐安卓 broadcastControlled / broadcastMusicOn）
    private var broadcastControlled: [Int] = []
    private var broadcastMusicOn = false
    private var turnChain: Int = 0
    /// 大炮肥波：全员强制集火目标与剩余回合
    var globalHateTarget: Int? = nil
    var globalHateTurns: Int = 0
    var aimTarget: Int? = nil
    /// 三国·八王之乱：是否已进入晋/诸侯阶段
    var bagongStarted: Bool = false
    var bagongStartRound: Int = 1
    var sgAllianceBroken: Bool = false

    // 联机：本机不操控的第 index 位玩家由远端操作，主机跑引擎、把状态推过去
    /// 联机座位（可以多个客人）
    var remoteSeats: Set<Int> = []
    var remoteIndex: Int? {
        get { remoteSeats.min() }
        set {
            if let v = newValue { remoteSeats.insert(v) } else { remoteSeats.removeAll() }
        }
    }
    var remoteSinks: [Int: (String) -> Void] = [:]
    var remotePromptSinks: [Int: (String) -> Void] = [:]
    var onStateText: ((String) -> Void)? = nil
    var onPromptText: ((String) -> Void)? = nil
    private var lastStateSent: Double = 0
    private var pendingRemoteDefense: [Int: (Card?, Skill?) -> Void] = [:]
    var aiDelay: Double = 0.85

    private var rng: SeededRandom
    private var pendingDefenseResume: (() -> Void)? = nil

    convenience init(save: GameSave) {
        self.init(mode: ModeKind(rawValue: save.mode) ?? .classic, playerCount: max(2, save.players.count), autoStart: false)
        applySave(save)
    }

    let training: Bool
    var handLimit: Int = 10
    var packName: String = ""
    var noWare: Bool = false
    var packRef: LabPack? = nil
    var copyFix: Bool = (UserDefaults.standard.object(forKey: "wz_copy_fix") as? Bool) ?? true
    // 每张复制牌在本局还剩多少次（照安卓 copyRemain；关掉修复就每次满值）
    private var copyLeft: [String: Int] = [:]
    // 大/小样糖剩余可吃次数（照安卓牌上 copyRemain 递减）
    private var candyLeft: [String: Int] = [:]

    init(mode: ModeKind, playerCount: Int, autoStart: Bool = true, training: Bool = false,
         pack: LabPack? = nil, sgTeam: String = "shu") {
        self.sgTeam = sgTeam
        self.training = training
        self.mode = mode
        if let pk = pack {
            packRef = pk
            handLimit = max(3, pk.handLimit)
            packName = pk.name
            noWare = pk.noWare
        }
        self.rng = SeededRandom(seed: UInt64(Date().timeIntervalSince1970 * 1000))
        let aiNames = ["钢筋甲", "蓝精灵", "小红", "烈焰鸟", "铁管生"]
        var myName = AccountStore.shared.current.name.trimmingCharacters(in: .whitespaces)
        if myName.isEmpty || myName == "你" { myName = "玩家" }
        if mode == .sanguo {
            // 三国：六人三方，照安卓 GameActivity 的 roster 顺序与血量口径
            let team = sgTeam
            players.append(Player(index: 0, name: myName, isAI: false, colorIndex: 1))
            players[0].team = team
            players[0].maxHp = 15
            players[0].hp = team == "wei" ? 15 : 10
            noWare = true     // 三国用专属牌库，本局不从仓库取牌
            let roster: [(String, String)] = [("关兴", "shu"), ("张飞", "shu"),
                                              ("曹操", "wei"), ("夏侯惇", "wei"),
                                              ("孙权", "wu"), ("周瑜", "wu")]
            var needShu = 0, needWei = 0, needWu = 0
            if team == "shu" { needShu = 1; needWei = 2; needWu = 2 }
            else if team == "wei" { needShu = 2; needWei = 1; needWu = 2 }
            else { needShu = 2; needWei = 2; needWu = 1 }
            var ci = 0
            for r in roster {
                var need = 0
                switch r.1 { case "shu": need = needShu; case "wei": need = needWei; default: need = needWu }
                if need <= 0 { continue }
                switch r.1 { case "shu": needShu -= 1; case "wei": needWei -= 1; default: needWu -= 1 }
                let u = Player(index: players.count, name: r.0, isAI: true, colorIndex: (ci % 5) + 1)
                ci += 1
                u.team = r.1
                u.maxHp = 15
                u.hp = r.1 == "wei" ? 15 : 10
                players.append(u)
            }
            self.startNewGame()
            return
        }
        let count = mode == .qin ? 5 : max(2, playerCount)
        players.append(Player(index: 0, name: myName, isAI: false, colorIndex: 0))
        let qinNames = ["农民军", "秦军", "秦始皇", "匈奴"]
        for i in 1..<count {
            let n = mode == .qin ? qinNames[i - 1] : aiNames[(i - 1) % aiNames.count]
            players.append(Player(index: i, name: n, isAI: true, colorIndex: i))
        }
        self.startNewGame()
        if let b = pack?.bgmName, !b.isEmpty {
            SoundPlayer.shared.startBGM(track: b)
        }
    }

    // MARK: 开局

    func restartGame() {
        self.startNewGame()
    }

    private func startNewGame() {
        deck = DeckBuilder.build(mode: mode, seed: UInt64(Date().timeIntervalSince1970 * 1000))
        if let pk = packRef {
            deck = filterDeck(deck, pack: pk)
            log("实验室规则包【\(pk.name)】生效：血量 \(pk.hp)，手牌上限 \(pk.handLimit)")
        }
        discard.removeAll()
        logLines.removeAll()
        enemyHand = nil
        turnIdx = 0
        roundNo = 1
        gameOver = false
        winnerName = nil

        if mode == .qin {
            for p in players {
                switch p.index {
                case 0: p.team = "min"; p.maxHp = 10; p.hp = 10
                case 1: p.team = "min"; p.maxHp = 10; p.hp = 10
                case 2: p.team = "qin"; p.maxHp = 50; p.hp = 50
                case 3: p.team = "qin"; p.maxHp = 30; p.hp = 30; p.qinKing = true
                default: p.team = "qin"; p.maxHp = 5; p.hp = 5
                }
            }
            // 匈奴开局不在场上
            if let h = players.last {
                h.dead = true
                h.hp = 0
            }
            players[1].name = "农民军"
            players[2].name = "秦军"
            players[3].name = "秦始皇"
            players[4].name = "匈奴"
        }
        if mode == .sanguo {
            // 三国：魏 15 血满血，蜀/吴 10 血（上限 15）
            for p in players {
                p.maxHp = 15
                p.hp = p.team == "wei" ? 15 : 10
                p.dead = false
            }
        }
        if mode == .chaos {
            chaosCrazy = false
            handLimit = 25
            for p in players {
                p.maxHp = 50
                p.hp = 50
            }
        }
        if training, players.count > 1 {
            players[1].maxHp = 99
            players[1].hp = 99
        }
        SoundPlayer.shared.startBGM(for: mode.rawValue)
        self.log("【\(mode.title)】牌堆 \(deck.count) 张，\(players.count) 人对局")
        for p in players {
            if let pk = packRef {
                p.maxHp = max(1, pk.hp)
            }
            p.hp = p.maxHp
            if let pk = packRef {
                if let sp = pk.startPhys, sp > 0 { p.permPhysBlock += sp }
                if let db = pk.dmgBonus, db != 0, p.index == 0 { p.bonusDmg += db }
            }
            p.dead = false
            p.hand.removeAll()
            p.equips.removeAll()
            p.burst = 0
            if mode == .chaos {
                chaosOpeningHand(p)
            } else {
                self.draw(p, handLimit)
            }
        }
        self.beginTurn()
    }

    /// 实验室规则包：不放回血 / 控制 / 真伤 / 纯防御牌
    private func filterDeck(_ input: [Card], pack: LabPack) -> [Card] {
        let noHeal = pack.noHeal ?? false
        let noCtrl = pack.noCtrl ?? false
        let noTrue = pack.noTrue ?? false
        let noDef = pack.noPureDef ?? false
        guard noHeal || noCtrl || noTrue || noDef else { return input }
        return input.filter { c in
            for sk in c.skillList {
                if noHeal, let h = sk.heal, h > 0 { return false }
                if noCtrl, sk.kind == "control" { return false }
                if noTrue, sk.b(sk.trueDmg) { return false }
                if noDef, sk.kind == "def" { return false }
            }
            return true
        }
    }

    /// 狂轰乱炸开局：15 木凳 + 5 掉色垫子 + 3 桌凳 + 2 铁架子
    private func chaosOpeningHand(_ p: Player) {
        let plan: [(String, Int)] = [("mudengzi", 15), ("diaosedianzi", 5),
                                     ("zhuozishangdengzi", 3), ("tiejiazi", 2)]
        for (id, n) in plan {
            guard let proto = CardDB.card(id) else { continue }
            for _ in 0..<n { p.hand.append(proto) }
        }
        p.hand.shuffle()
    }

    /// 狂轰补牌：疯狂前低于 10 张补到 25，疯狂后低于 100 张补到 100（铁架子不再生成）
    /// 全场即时补牌：不管是不是自己回合，谁手牌 ≤3 张就马上补到上限
    private func refillAll() {
        if mode == .chaos { return }
        for q in players where q.alive {
            guard q.hp > 0, q.hand.count <= 3 else { continue }
            let before = q.hand.count
            let need = handLimit - q.hand.count
            if need > 0 {
                self.draw(q, need)
                self.log("\(q.name)手牌只剩 \(before) 张，补到 \(q.hand.count) 张")
            }
        }
    }

    private func refillChaos(_ p: Player) {
        guard mode == .chaos, p.alive else { return }
        let cap = chaosCrazy ? 100 : 25
        let trigger = chaosCrazy ? 100 : 10
        guard p.hand.count < trigger else { return }
        let ids = ["mudengzi", "diaosedianzi", "zhuozishangdengzi"]
        var guardCount = 0
        while p.hand.count < cap && guardCount < 200 {
            guardCount += 1
            guard let id = ids.randomElement(), let proto = CardDB.card(id) else { break }
            p.hand.append(proto)
        }
        self.log("\(p.name)手牌补到\(p.hand.count)张")
    }

    private func chaosAttackSkill(_ id: String) -> Skill {
        if id == "diaosedianzi" {
            return Skill(type: "attack", val: 2, ele: "magic", text: "疯狂：2 魔法伤害")
        }
        return Skill(type: "attack", val: 3, ele: "phys", text: "疯狂：3 物理伤害")
    }

    private func bump() {
        tick += 1
        pushState(force: false)
    }

    func pushState(force: Bool) {
        guard !remoteSeats.isEmpty else { return }
        let now = Date().timeIntervalSince1970
        if !force && now - lastStateSent < 0.12 { return }
        lastStateSent = now
        for seat in remoteSeats {
            let snap = snapshot(for: seat)
            guard let data = try? JSONEncoder().encode(snap),
                  let text = String(data: data, encoding: .utf8) else { continue }
            if let cb = remoteSinks[seat] { cb(text) }
            else if let cb = onStateText, seat == remoteIndex { cb(text) }
        }
    }

    func snapshot(for index: Int) -> StateSnap {
        var ps: [PlayerSnap] = []
        for p in players {
            ps.append(PlayerSnap(name: p.name, hp: max(0, p.hp), maxHp: p.maxHp,
                                 handCount: p.hand.count, equips: p.equips.map { $0.name },
                                 dead: !p.alive, controlled: p.controlled, virus: p.virus,
                                 dot: p.dot, bonus: p.bonusDmg, sleep: p.sleep,
                                 colorIndex: p.colorIndex, isMe: p.index == index))
        }
        let hand = (index >= 0 && index < players.count) ? players[index].hand : []
        return StateSnap(players: ps, hand: hand, log: logLines,
                         battle: battleCard, turnName: turnPlayerName,
                         myTurn: index >= 0 && !gameOver && (chaosCrazy
                                  ? (players[index].alive && players[index].controlled == false)
                                  : (turnIdx == index && currentPlayer()?.controlled == false)),
                         gameOver: gameOver, winner: winnerName, round: roundNo,
                         modeTitle: mode.title)
    }

    func log(_ t: String) {
        logLines.append(t)
        if logLines.count > 400 { logLines.removeFirst(logLines.count - 400) }
        self.bump()
    }

    // MARK: 牌堆

    private func drawFromDeck() -> Card? {
        if deck.isEmpty {
            if discard.isEmpty { return nil }
            deck = discard.shuffled()
            discard.removeAll()
            self.log("弃牌堆洗回牌堆")
        }
        return deck.popLast()
    }

    func draw(_ p: Player, _ n: Int) {
        var i = 0
        while i < n {
            guard let c = drawFromDeck() else { break }
            if c.id == "sanguimaolu" { }
            p.hand.append(c)
            i += 1
        }
    }

    private func removeFromHand(_ p: Player, _ idx: Int) -> Card? {
        guard idx >= 0 && idx < p.hand.count else { return nil }
        return p.hand.remove(at: idx)
    }

    // MARK: 回合流程

    /// 广播控制器：被控的人全解控了就把《运动员进行曲》撤掉，恢复当前模式的背景音乐
    private func checkBroadcastMusicEnd() {
        guard broadcastMusicOn else { return }
        broadcastControlled.removeAll { idx in
            guard idx >= 0 && idx < players.count else { return true }
            let t = players[idx]
            return !t.alive || !t.controlled || t.ctrlTurns <= 0
        }
        if broadcastControlled.isEmpty {
            broadcastMusicOn = false
            SoundPlayer.shared.startBGM(for: mode.rawValue)
            self.log("广播控制器控的人都缓过来了，《运动员进行曲》停，背景音乐切回来")
        }
    }

    func beginTurn() {
        if gameOver { return }
        turnChain += 1
        if turnChain > 60 {
            log("全场都动不了，强制清掉所有人的控制")
            for q in players { q.controlled = false; q.ctrlTurns = 0; q.controlSkipped = false; q.ctrlChain = 0 }
            turnChain = 0
        }
        guard let p = currentPlayer() else { return }
        // 防重复回合：同一次回合推进被 beginTurn 走到两次时只认第一次，
        // 否则第二次会把"被控跳过"当成"控制已耗完"，解掉控制照常出牌
        if p.seenTurnSerial == turnSerial { return }
        p.seenTurnSerial = turnSerial
        if !p.alive {
            p.dead = true
            self.nextTurn()
            return
        }

        // 一次性状态
        p.immuneControl = p.immuneCtrlTurns > 0
        // 限时免控（广播控制器这类）按回合递减；99 表示装备给的永久免控
        if p.immuneCtrlTurns > 0 && p.immuneCtrlTurns < 99 { p.immuneCtrlTurns -= 1 }
        p.roundInvincible = false
        p.busyReset()

        // 强力胶棒：新回合本回合额外次数先清零，再叠加胶棒累计（对齐安卓 beginTurn）
        p.extraPlays = 0
        if p.extraPlaysNext > 0 {
            p.extraPlays += p.extraPlaysNext
            self.log("强力胶棒生效，\(p.name)本回合可多出\(p.extraPlaysNext)张牌（已粘住的次数一直累加）")
        }

        // 疫苗清负面
        if p.immunoMagic > 0 && (p.virus > 0 || p.dot > 0 || p.sleep || p.controlled) {
            p.virus = 0
            p.dot = 0
            p.sleep = false
            p.controlled = false
            self.log("\(p.name)疫苗清除了身上所有负面状态！")
        }

        // 隔夜冰红茶的屁
        if pendingGas > 0 {
            let gas = pendingGas
            pendingGas = 0
            self.log("隔夜冰红茶的屁炸开了，对所有人造成\(gas)点魔法伤害！")
            for v in players where v.alive {
                _ = self.applyDamage(target: v, source: p, rawDmg: gas, ele: "magic", isAOE: true)
            }
            if gameOver { return }
        }

        // 红笔
        if p.dot > 0 {
            p.hp = max(0, p.hp - max(1, p.dotVal))
            p.dot -= 1
            self.log("\(p.name)红笔-\(max(1, p.dotVal))")
            if p.hp <= 0 { self.killPlayer(p, by: "红笔") ; if gameOver { return } }
        }
        // 病毒
        if p.virus > 0 {
            p.hp = max(0, p.hp - 1)
            p.virus -= 1
            self.log("\(p.name)病毒发作-1")
            if p.hp <= 0 { self.killPlayer(p, by: "病毒"); if gameOver { return } }
        }

        // 免疫装备倒计时
        if p.immunoMagic > 0 {
            p.immunoMagic -= 1
            if p.immunoMagic == 0 {
                self.removeEquip(p, eq: "immuno_magic")
                self.log("\(p.name)的疫苗过期了")
            }
        }
        if p.headphoneMagic > 0 { p.headphoneMagic -= 1 }
        if p.maskMagic > 0 { p.maskMagic -= 1 }

        // 睡醒
        if p.sleep { p.sleep = false }

        // 三国：阵营回血 + 第 6 回合蜀吴同盟解除
        if mode == .sanguo { self.sanGuoTurnStart(p) }

        // 被广播控制器控的人要是死了/被别的效果解了控，也要把进行曲撤掉
        checkBroadcastMusicEnd()

        // 被控：挂着控制就一律跳过这个回合，每跳过一次消耗一层控制，层数扣完这一回合仍然跳过、下一回合才恢复
        if p.controlled {
            if p.ctrlChain >= 3 && p.ctrlTurns <= 0 {
                p.controlled = false
                p.coldControl = false
                p.ctrlTurns = 0
                p.controlSkipped = false
                p.ctrlChain = 0
                p.immuneControl = true
                self.log("\(p.name)连续被控太久，忍无可忍挣脱了！本回合免疫控制")
                checkBroadcastMusicEnd()
            } else if p.ctrlTurns > 0 || !p.controlSkipped {
                if p.ctrlTurns <= 0 { p.ctrlTurns = 1 }   // 兜底：标签还挂着就至少算一层
                p.ctrlTurns -= 1
                p.controlSkipped = true
                p.ctrlChain += 1
                if p.ctrlTurns > 0 {
                    self.log("\(p.name)被控跳过出牌（还剩 \(p.ctrlTurns) 回合控制）")
                } else {
                    self.log("\(p.name)被控跳过出牌，下回合才能动")
                    // 控的这一回合已经跳完：控制当场结束，标签立刻消失
                    p.controlled = false
                    p.coldControl = false
                    p.ctrlTurns = 0
                    self.checkBroadcastMusicEnd()
                }
                self.nextTurn()
                return
            } else {
                // 控制层数已经跳完：这一回合恢复
                p.controlled = false
                p.coldControl = false
                p.ctrlTurns = 0
                p.controlSkipped = false
                p.ctrlChain = 0
                checkBroadcastMusicEnd()
                self.log("\(p.name)恢复了，可以正常出牌")
            }
        }

        // 鸿合管家：轮到自己把手牌重置到 10 张
        if p.handReset && p.hand.count > handLimit {
            while p.hand.count > handLimit { discard.append(p.hand.removeLast()) }
            self.log("\(p.name)的鸿合管家把手牌压回 \(handLimit) 张")
        }

        // 补牌到上限（狂轰乱炸按本模式规则：疯狂前补到 25，疯狂后补到 100）
        if mode == .chaos {
            refillChaos(p)
        } else if p.hand.count < handLimit {
            let need = handLimit - p.hand.count
            self.draw(p, need)
            self.log("\(p.name)补牌 \(need) 张，手牌 \(p.hand.count) 张")
        }

        // 周期摸牌
        if p.periodicTurns > 0 {
            p.periodicLeft -= 1
            if p.periodicLeft <= 0 {
                self.draw(p, p.periodicCards)
                p.periodicLeft = p.periodicTurns
                self.log("\(p.name)的大垃圾桶自动摸了 \(p.periodicCards) 张")
            }
        }

        if let pk = packRef, let extra = pk.drawPerTurn, extra > 0 {
            self.draw(p, extra)
            self.log("\(p.name)按规则包多摸 \(extra) 张")
        }
        modeRoundStart(p)
        turnChain = 0
        turnPlayerName = p.name
        self.bump()
        if remoteSeats.contains(p.index) {
            myTurn = false
            busy = false
            self.pushState(force: true)
        } else if mode == .chaos && chaosCrazy {
            myTurn = me.alive && !me.controlled
            busy = false
            self.bump()
            if p.isAI { self.schedule(after: aiDelay) { self.aiTurn(p) } }
        } else if p.isAI {
            myTurn = false
            busy = true
            self.schedule(after: aiDelay) { self.aiTurn(p) }
        } else {
            myTurn = true
            busy = false
            self.bump()
        }
    }

    func nextTurn() {
        if gameOver { return }
        autoSave()
        if players.filter({ $0.alive }).isEmpty {
            gameOver = true
            self.bump()
            return
        }
        var spins = 0
        repeat {
            turnIdx = (turnIdx + 1) % players.count
            if turnIdx == 0 {
                roundNo += 1
                if let pk = packRef, let sr = pk.suddenRound, sr > 0, roundNo >= sr {
                    let sh = max(1, pk.suddenHp ?? 1)
                    log("突然死亡：第 \(roundNo) 轮起全场每轮掉 \(sh) 点血")
                    for q in players where q.alive {
                        _ = applyDamage(target: q, source: q, rawDmg: sh, ele: "true", isAOE: true)
                    }
                    if gameOver { return }
                }
                // 每过一整轮：集火回合数 -1、练肌肉状态解除
                clearHateIfNeeded()
                for q in players { q.muscleArmed = false }
            }
            spins += 1
        } while !players[turnIdx].alive && spins < players.count * 3

        battleCard = nil
        battleDefenseCard = nil
        busy = false
        turnSerial += 1
        // 换人前先给全场补齐：不是自己回合也该有牌
        refillAll()
        self.beginTurn()
    }

    /// 大秦分队后按阵营找敌人；其他模式就是除自己以外的存活者
    func foes(_ p: Player) -> [Player] {
        players.filter { q in
            guard q.alive && q.index != p.index else { return false }
            if mode == .sanguo {
                if bagongStarted {
                    // 八王之乱后队伍解散；诸侯前 3 回合之间不能互砍
                    if p.zhuhou && q.zhuhou && roundNo < bagongStartRound + 3 { return false }
                    return true
                }
                // 同阵营不互打（魏打不了魏、蜀打不了蜀、吴打不了吴）
                if let pt = p.team, pt == q.team { return false }
                return true
            }
            return p.team == nil || q.team == nil || q.team != p.team
        }
    }

    func allies(_ p: Player) -> [Player] {
        players.filter { q in
            q.alive && q.index != p.index && p.team != nil && q.team == p.team
        }
    }

    /// 除自己外所有活人（不分阵营，显卡偷看选目标用）
    func aliveOthers(_ p: Player) -> [Player] {
        players.filter { $0.alive && $0.index != p.index }
    }

    /// 摊开对方手牌：对齐安卓——只有出牌者是真人且不是目标本人时才弹；AI 拿牌不弹
    private func showEnemyHand(_ target: Player, source: String, viewer: Player?) {
        guard let v = viewer, !v.isAI, v.index != target.index else { return }
        let title = source == "路灯"
            ? "路灯照亮 · \(target.name) 的手牌"
            : "\(source) · 偷看 \(target.name) 的手牌"
        enemyHand = EnemyHandInfo(title: title, cards: target.hand)
    }

    /// 保暖装备（免疫冻手被控 / 免疫寒冷掉血）
    private static let coldArmor: Set<String> = ["saoba", "chaojisaozhou", "shisaozhou", "tieqiao",
        "mianshoutao", "maozi", "kouzhao", "qixiaoxiaofu", "xiaofu", "xiaofu6", "bingliangtie",
        "luobodixie", "suliaotiao", "shijiaoqiao"]
    private func hasColdArmor(_ p: Player) -> Bool {
        p.equips.contains { Self.coldArmor.contains($0.id) }
    }

    /// 极寒报废文案（照安卓 coldBreak 映射）
    private func coldWord(_ card: Card) -> String? {
        for sk in card.skillList {
            guard let cb = sk.coldBreak else { continue }
            switch cb {
            case "滑飞": return "滑飞了"
            case "打不着火": return "打不着火了"
            case "冻坏": return "被冻坏了"
            case "冻关机": return "冻关机了"
            case "冻死": return "冻死了"
            default: return cb
            }
        }
        return nil
    }

    /// 极寒：被冻坏的牌打出来没效果（钟表变成坏了的时钟收回手里）
    private func coldDeadPlay(_ p: Player, _ card: Card) {
        if card.id == "zhongbiao" || card.id == "zhongbiaopro" {
            if let bad = CardDB.card("huailedeshizhong") {
                p.hand.append(Card(id: bad.id, name: bad.name, stars: bad.stars, skills: bad.skills))
                self.log("\(card.name)在极寒里冻得指针不走，拨不回去了——变成了【坏了的时钟】，收回手里")
            }
            finishPlay(p)
            return
        }
        let cw = coldWord(card)
        if card.id == "tiaosheng" {
            self.log("\(card.name)被冻硬冻断了，打出去没有任何效果")
        } else if let cw = cw {
            self.log("\(card.name)在极寒里\(cw)，打出去没有任何效果")
        } else if card.id == "zhujieshe" || card.id == "hanjialaoshu" || card.id == "dapaofeibo" {
            self.log("\(card.name)被冻死了，打出去没有任何效果")
        } else {
            self.log("\(card.name)被冻坏了，打出去没有任何效果")
        }
        finishPlay(p)
    }

    /// 极寒：铲车（红星）冰面打滑失控，随机撞死一个存活者（含出牌人自己）
    private func slipCrash(_ who: Player) {
        let alive = players.filter { $0.alive }
        guard !alive.isEmpty else { return }
        let victim = alive.randomElement()!
        self.log("\(who.name)的铲车在冰面上打滑失控，随机撞死一个人（也可能撞到自己）")
        self.log("铲车撞上了\(victim.name)，\(victim === who ? "把自己也撞死了！" : "当场撞死！")")
        victim.hp = 0
        victim.dead = true
        self.checkWin()
    }

    /// 冻成冰的茶饮 / 百岁山：2 物理攻击牌
    private func frozenTeaSkill(_ card: Card) -> Skill {
        if card.id == "baisuishan" {
            return Skill(type: "attack", val: 2, ele: "phys", text: "百岁山冻成冰：2物理伤害")
        }
        return Skill(type: "attack", val: 2, ele: "phys", text: card.name + "冻成冰：造成2物理伤害")
    }

    private func attackTarget(_ p: Player, _ targetIndex: Int?) -> Player? {
        if let ti = targetIndex, ti >= 0, ti < players.count, players[ti].alive {
            return players[ti]
        }
        return foes(p).randomElement()
    }

    /// 是否正被全员集火（肥波）
    func isHated(_ p: Player) -> Bool {
        globalHateTurns > 0 && globalHateTarget == p.index && p.alive
    }

    func hateTurnsLeft() -> Int { globalHateTurns }

    private func clearHateIfNeeded() {
        guard globalHateTurns > 0 else { return }
        if let t = globalHateTarget, let tp = players.first(where: { $0.index == t }), !tp.alive {
            globalHateTurns = 0; globalHateTarget = nil
            return
        }
        globalHateTurns -= 1
        if globalHateTurns <= 0 { globalHateTarget = nil }
    }

    func currentPlayer() -> Player? {
        guard turnIdx >= 0 && turnIdx < players.count else { return nil }
        return players[turnIdx]
    }

    var me: Player { players[0] }

    private func schedule(after: Double, _ block: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + after, execute: block)
    }

    // MARK: 各模式回合事件（照安卓 coldTurnStart / stadiumWind / stadiumBall / volleyHit / volleyFetch）

    private func modeRoundStart(_ p: Player) {
        switch mode {
        case .cold:
            if roundNo >= 10 && roundNo % 3 == 0 {
                for q in players where q.alive { _ = applyDamage(target: q, source: p, rawDmg: 1, ele: "true", isAOE: true) }
                log("冻了这么久，全场都被冻掉 1 点血")
            }
            if Int.random(in: 0..<100) < 18 {
                p.controlled = true
                p.controlSkipped = false
                p.ctrlChain = 0
                p.ctrlTurns = max(1, p.ctrlTurns)
                log("\(p.name)手冻僵了，这回合出不了牌")
            }
            // 雪球乱飞：随机一个人被砸中冻一回合
            if Int.random(in: 0..<100) < 25, let t = players.filter({ $0.alive }).randomElement() {
                t.controlled = true
                t.controlSkipped = false
                t.ctrlChain = 0
                t.ctrlTurns = max(1, t.ctrlTurns)
                log("一个雪球砸中\(t.name)，冻住一回合")
            }
            // 堆雪人：每 6 轮有人堆好雪人，挨一下免伤
            if roundNo % 6 == 0, let t = players.filter({ $0.alive }).randomElement() {
                t.roundInvincible = true
                log("\(t.name)堆好一个雪人，这回合挨打不算")
            }
        case .field:
            for q in players where q.alive && !q.hand.isEmpty {
                let i = Int.random(in: 0..<q.hand.count)
                let c = q.hand.remove(at: i)
                discard.append(c)
                log("操场刮大风，\(q.name)的【\(c.name)】被吹飞")
            }
            if roundNo % 5 == 0 {
                for q in players where q.alive { _ = applyDamage(target: q, source: p, rawDmg: 1, ele: "true", isAOE: true) }
                log("一个足球砸下来，全场 1 点真伤")
            }
        case .volley:
            if roundNo % 3 == 0 {
                for q in players where q.alive { _ = applyDamage(target: q, source: p, rawDmg: 1, ele: "true", isAOE: true) }
                log("排球飞过来，全场 1 点真伤")
            }
            if roundNo % 6 == 0 {
                if let t = players.filter({ $0.alive }).randomElement() {
                    t.controlled = true
                    t.controlSkipped = false
                    t.ctrlChain = 0
                    t.ctrlTurns = 1
                    log("\(t.name)去捡球，被控一回合")
                }
            }
        case .chaos:
            if roundNo >= 10 && !chaosCrazy {
                chaosCrazy = true
                handLimit = 100
                for q in players { q.controlled = false; q.ctrlTurns = 0; q.controlSkipped = false; q.ctrlChain = 0; q.burst = 0 }
                for q in players where q.alive { refillChaos(q) }
                SoundPlayer.shared.play("crazy_sfx")
                log("第 10 轮，彻底疯狂：全员解控、无回合制、不能防御、手牌上限 100，铁架桌凳 3 物理、垫子 2 魔法")
            }
        case .meeting:
            if roundNo % 2 == 0 {
                var cleaned = 0
                for q in players where q.alive {
                    if q.dot > 0 { q.dot -= 1; cleaned += 1 }
                    if q.virus > 0 { q.virus -= 1; cleaned += 1 }
                }
                log(cleaned > 0 ? "拿抹布擦了一遍桌子，清掉 \(cleaned) 层脏东西" : "抹布擦桌子，桌面本来就干净")
            }
            if roundNo % 6 == 0 {
                for q in players where q.alive && !q.hand.isEmpty {
                    let i = Int.random(in: 0..<q.hand.count)
                    let c = q.hand.remove(at: i)
                    discard.append(c)
                    log("水盆结冰了，\(q.name)的【\(c.name)】粘在冰上拿不回来")
                }
            }
        case .river:
            if roundNo % 3 == 0, let t = players.filter({ $0.alive }).randomElement() {
                draw(t, 1)
                log("\(t.name)从河里捞到一条河鱼，摸一张")
            }
            if roundNo % 5 == 0 {
                for q in players where q.alive && !q.hand.isEmpty {
                    let i = Int.random(in: 0..<q.hand.count)
                    let c = q.hand.remove(at: i)
                    discard.append(c)
                    log("河水涨了，\(q.name)的【\(c.name)】被冲走")
                }
            }
        case .qin:
            qinTick(p)
            if roundNo % 3 == 0, let qin = players.first(where: { $0.index == 2 && $0.alive }), qin.hp < qin.maxHp {
                qin.hp = min(qin.maxHp, qin.hp + 2)
                log("秦军粮草到了，回 2 点血，现在 \(qin.hp)")
            }
        default:
            break
        }
    }

    // MARK: 大秦

    private func qinTick(_ p: Player) {
        // 匈奴：出场 3 回合 → 撤退 3 回合 → 满血回归
        if let h = players.last, h.team == "qin" {
            if roundNo >= 3 {
                let phase = (roundNo - 3) % 6
                let shouldBeOut = phase < 3
                if shouldBeOut && h.dead {
                    h.dead = false
                    h.hp = h.maxHp
                    log("匈奴杀进来了（血 \(h.maxHp)）")
                } else if !shouldBeOut && !h.dead {
                    h.dead = true
                    h.hp = 0
                    log("匈奴撤了，走了 3 回合")
                }
            }
        }
        // 秦始皇抓人修长城
        if let king = players.first(where: { $0.qinKing && $0.alive }) {
            let pool = players.filter { $0.team == "min" && $0.alive && !$0.skipWall }
            if let t = pool.randomElement() {
                t.controlled = true
                t.controlSkipped = false
                t.ctrlChain = 0
                t.ctrlTurns = max(1, t.ctrlTurns)
                log("\(king.name)抓\(t.name)去修长城，\(t.name)这回合动不了")
            }
        }
    }

    private func switchToChuHan() {
        if let peasant = players.first(where: { $0.index == 1 }) {
            peasant.name = "项羽"
            peasant.xiangyu = true
            peasant.bonusDmg += 3
            peasant.permPhysBlock = 0
            peasant.dmgMul = 1
            log("秦军倒了，农民军成了项羽（伤害 +3，没有防御，血低于 3 就乌江自刎）")
        }
        if let me = players.first {
            me.permPhysBlock += 2
            me.dmgMul = 1
            log("秦军倒了，你转成防守：永久物防 +2，加成不再叠")
        }
    }

    // MARK: 出牌（人类）

    func humanPlay(handIndex: Int, skillIndex: Int, targetIndex: Int?) {
        play(playerIndex: 0, handIndex: handIndex, skillIndex: skillIndex, targetIndex: targetIndex)
    }

    func remotePlay(handIndex: Int, skillIndex: Int, targetIndex: Int?, seat: Int? = nil) {
        guard let ri = seat ?? remoteIndex, remoteSeats.contains(ri) else { return }
        play(playerIndex: ri, handIndex: handIndex, skillIndex: skillIndex, targetIndex: targetIndex)
    }

    func remotePass(seat: Int? = nil) {
        guard let ri = seat ?? remoteIndex, remoteSeats.contains(ri),
              currentPlayer()?.index == ri, !gameOver else { return }
        self.log("\(players[ri].name)选择不出牌")
        busy = true
        self.schedule(after: 0.35) { self.nextTurn() }
    }

    private func play(playerIndex: Int, handIndex: Int, skillIndex: Int, targetIndex: Int?) {
        aimTarget = targetIndex
        guard !gameOver, !busy, playerIndex >= 0, playerIndex < players.count else { return }
        let p = players[playerIndex]
        // 彻底疯狂没有回合制，谁都能随时出牌
        if !(mode == .chaos && chaosCrazy) {
            guard currentPlayer() === p else { return }
        }
        guard p.alive, handIndex >= 0, handIndex < p.hand.count else { return }
        guard !p.controlled else { self.log("\(p.name)被控住了，不能主动出牌"); return }
        let card = p.hand[handIndex]
        var skill = (skillIndex >= 0 && skillIndex < card.skillList.count) ? card.skillList[skillIndex] : (card.skillList.first ?? Skill(type: "func"))
        let lv = packRef?.aiLevel ?? (UserDefaults.standard.object(forKey: "wz_ai_level") as? Int ?? 1)
        let chaosAtk = mode == .chaos && chaosCrazy && Self.chaosAttackIDs.contains(card.id)
        // 狂轰乱炸简单/普通、未彻底疯狂：桌凳当 3 物理攻击牌；困难及其它模式仍控人；疯狂后由 chaosAtk 统一打 3 物理
        let deskAtk = card.id == "zhuozishangdengzi" && mode == .chaos && !chaosCrazy && lv != 2
        if chaosAtk || deskAtk {
            skill = chaosAttackSkill(card.id)
        } else {
            guard skill.kind != "def" else { self.log("这张牌只能用来防御"); return }
        }

        removeFromHand(p, handIndex)
        p.lastPlayed2 = p.lastPlayed
        p.lastPlayed = card
        myTurn = false
        busy = true
        battleCard = card
        battleDefenseCard = nil
        switch card.id {
        case "chanchehong": SoundPlayer.shared.play("chanche_red_sfx")
        case "dianwaimai": SoundPlayer.shared.play("dianwaimai_ok")
        case "heitao": SoundPlayer.shared.play("spade_sfx")
        case "haitun": SoundPlayer.shared.play("dolphin_sfx")
        default: break
        }
        self.log("\(p.name)打出【\(card.name)】：\(skill.text ?? "")")
        self.bump()

        // ===== 极寒模式的特殊判定 =====
        if mode == .cold {
            if DeckBuilder.coldDead.contains(card.id) {
                coldDeadPlay(p, card)
                return
            }
            if card.id == "chanche" {
                self.log("极寒地滑，铲车直接滑飞了，没有造成伤害")
                finishPlay(p)
                return
            }
            if card.id == "chanchehong" {
                slipCrash(p)
                finishPlay(p)
                return
            }
            if DeckBuilder.frozenTea.contains(card.id) || card.id == "baisuishan" {
                self.log("【\(card.name)】在极寒里冻硬了，只能当 2 物理攻击牌打，喝不了")
                let t = attackTarget(p, targetIndex)
                if let t = t {
                    self.dealAttack(attacker: p, defender: t, card: card, skill: frozenTeaSkill(card)) {
                        self.finishPlay(p)
                    }
                } else {
                    self.finishPlay(p)
                }
                return
            }
        }

        switch skill.kind {
        case "attack":
            guard let ti = targetIndex, ti < players.count, players[ti].alive else {
                // 没有目标（全灭），直接进下一人
                self.finishPlay(p)
                return
            }
            let target = players[ti]
            self.dealAttack(attacker: p, defender: target, card: card, skill: skill) {
                self.finishPlay(p)
            }
        case "control":
            guard let ti = targetIndex, ti < players.count, players[ti].alive else {
                self.finishPlay(p)
                return
            }
            self.resolveControl(attacker: p, target: players[ti], card: card, skill: skill) {
                self.finishPlay(p)
            }
        case "equip":
            self.applyEquip(p, card: card, skill: skill)
            self.schedule(after: 0.6) { self.finishPlay(p) }
        default:
            self.resolveFunc(p, card: card, skill: skill) {
                self.finishPlay(p)
            }
        }
    }

    func passTurn() {
        guard !gameOver, myTurn, !busy else { return }
        if mode == .chaos && chaosCrazy {
            myTurn = true
            self.log("彻底疯狂阶段没有回合制，想打随时点牌")
            return
        }
        self.log("你选择不出牌")
        myTurn = false
        busy = true
        self.schedule(after: 0.35) { self.nextTurn() }
    }

    private func finishPlay(_ p: Player) {
        if gameOver { return }
        // 极寒：连续 3 回合主动出牌 → 下回合冻手（被控），穿保暖装备可免疫
        if mode == .cold {
            p.atkStreak += 1
            if p.atkStreak >= 3 {
                p.atkStreak = 0
                if !self.hasColdArmor(p) {
                    p.controlled = true
                    p.controlSkipped = false
                    p.ctrlChain = 0
                    p.ctrlTurns = max(1, p.ctrlTurns)
                    p.coldControl = true
                    self.log("\(p.name)连续3回合出牌，手冻僵了，下回合被冻住不能出牌！")
                } else {
                    self.log("\(p.name)身上够暖和，没被冻僵")
                }
            }
        }
        if let rc = handReturnedCard {
            handReturnedCard = nil   // 退回手牌的牌不进弃牌堆
        } else {
            discard.append(battleCard ?? p.lastPlayed ?? Card(id: "none", name: "?", stars: 1, skills: []))
        }
        // 补牌：手上只剩 3 张（含）以下直接补到上限
        if p.hand.count <= 3 {
            self.draw(p, handLimit - p.hand.count)
            self.log("\(p.name)手牌不足4张，直接补牌到\(p.hand.count)张")
        }
        // 别人手牌被打飞/偷走的，也在这一手结束时补回来
        refillAll()
        // 彻底疯狂：没有回合制，出完接着出；AI 按难度决定连打几张
        if mode == .chaos && chaosCrazy && !gameOver {
            if !p.isAI {
                battleCard = nil
                battleDefenseCard = nil
                busy = false
                myTurn = true
                self.bump()
                return
            } else {
                let lv = packRef?.aiLevel ?? (UserDefaults.standard.object(forKey: "wz_ai_level") as? Int ?? 1)
                let keepGoing: Bool
                if lv <= 0 {
                    keepGoing = false                       // 简单档：仍按回合制
                } else if lv == 1 {
                    if p.burst >= 8 { p.burst = 0; keepGoing = false } else { p.burst += 1; keepGoing = true }
                } else {
                    keepGoing = true                        // 困难档：一直连打
                }
                if keepGoing {
                    battleCard = nil
                    battleDefenseCard = nil
                    busy = false
                    self.bump()
                    self.schedule(after: 0.24) { self.aiTurn(p) }
                    return
                }
            }
        }
        if p.extraPlays > 0 {
            p.extraPlays -= 1
            self.log("\(p.name)还能多出一张牌（剩余\(p.extraPlays)次）")
            battleCard = nil
            busy = false
            if p.isAI {
                self.schedule(after: 0.6) { self.aiTurn(p) }
            } else {
                myTurn = true
                self.bump()
            }
            return
        }
        busy = true
        self.bump()
        self.schedule(after: 1.0) {
            self.battleCard = nil
            self.battleDefenseCard = nil
            self.bump()
            self.schedule(after: 0.3) { self.nextTurn() }
        }
    }

    // MARK: 攻击与防御

    private func baseDamage(attacker: Player, defender: Player, skill: Skill) -> Int {
        var dmg = skill.i(skill.val) + attacker.bonusDmg
        if skill.b(skill.half) { dmg = max(1, defender.hp / 2) }
        if skill.b(skill.quarter) { dmg = max(1, defender.hp / 4) }
        if attacker.dmgMul > 1 { dmg *= attacker.dmgMul }
        if attacker.jin { dmg *= 2 }   // 八王之乱：晋伤害常驻 ×2
        return max(0, dmg)
    }

    private func dealAttack(attacker: Player, defender: Player, card: Card, skill: Skill, completion: @escaping () -> Void) {
        attackTarget = defender.index
        attackTick += 1
        var dmg = self.baseDamage(attacker: attacker, defender: defender, skill: skill)
        let ele = skill.ele ?? "phys"
        let isTrue = skill.b(skill.trueDmg)
        var eleKey = ele
        if isTrue { eleKey = "true" }

        // 分裂（粉笔 aoe>=2）：对目标分裂次数内连续命中，这里按次数逐次结算
        let hits = max(1, skill.i(skill.multiHit))

        func hitOnce(_ remaining: Int) {
            if gameOver || !defender.alive || !attacker.alive {
                completion()
                return
            }
            // 真伤：不可防御，不弹任何防御窗口，直接硬吃（对齐安卓 handleTrueDmg）
            if isTrue {
                self.log("真伤无法防御，硬吃！")
                self.discard.append(card)
                let landed = self.applyDamage(target: defender, source: attacker, rawDmg: dmg, ele: "true", isAOE: hits > 1)
                if landed > 0 { self.applyHitExtras(attacker: attacker, defender: defender, skill: skill) }
                if defender.alive && !self.gameOver && (skill.b(skill.withControl) || skill.b(skill.control)) {
                    self.applyControl(attacker: attacker, target: defender, turns: skill.ctrlTurns ?? 1)
                }
                if remaining > 1 {
                    self.schedule(after: 0.5) { hitOnce(remaining - 1) }
                } else {
                    if skill.b(skill.allOthers) {
                        for t in self.players where t.alive && t.index != attacker.index && t.index != defender.index {
                            let d = self.baseDamage(attacker: attacker, defender: t, skill: skill)
                            _ = self.applyDamage(target: t, source: attacker, rawDmg: d, ele: "true", isAOE: true)
                        }
                    }
                    self.schedule(after: 0.4) { completion() }
                }
                return
            }
            self.promptDefense(defender: defender, attacker: attacker, card: card, dmg: dmg, ele: eleKey, isControl: false, killMagic: skill.b(skill.killMagic)) { defCard, defSkill in
                var finalDmg = dmg
                var controlled = false
                if skill.b(skill.killMagic) {
                    // 跑操音乐：转移/替扛类防御牌真的把「听死」甩给别人；其它防御牌挡下就完全没事；没防住自己听死
                    var canPass = false
                    if let ds = defSkill, defCard != nil {
                        canPass = ds.b(skill.transferAll) || ds.b(skill.shieldBy) || ds.b(skill.randomTransfer)
                    }
                    if canPass, let dc = defCard, let ds = defSkill {
                        self.battleDefenseCard = dc
                        self.discard.append(dc)
                        self.pendingKillMagic = false
                        finalDmg = 0
                        let others = self.players.filter { $0.alive && $0.index != defender.index && $0.index != attacker.index }
                        var pick: Player? = nil
                        if ds.b(skill.randomTransfer) {
                            pick = others.randomElement()
                            if pick == nil, attacker.alive, attacker.index != defender.index { pick = attacker }
                        } else {
                            pick = others.max(by: { $0.hp < $1.hp })
                        }
                        if let t = pick {
                            self.log("\(defender.name)的【\(dc.name)】把【\(card.name)】的听死转给\(t.name)")
                            self.pendingKillMagic = true
                            _ = self.applyDamage(target: t, source: attacker, rawDmg: max(1, t.hp), ele: ele, isAOE: false)
                            self.pendingKillMagic = false
                        } else {
                            self.log("\(defender.name)的【\(dc.name)】没别人可转，听死还是落在自己头上")
                            self.pendingKillMagic = true
                            finalDmg = max(1, defender.hp)
                        }
                    } else if let dc = defCard {
                        self.battleDefenseCard = dc
                        self.discard.append(dc)
                        self.pendingKillMagic = false
                        finalDmg = 0
                        self.log("\(defender.name)用【\(dc.name)】挡下了【\(card.name)】，没被听死")
                    } else {
                        self.pendingKillMagic = true
                        finalDmg = max(1, defender.hp)
                    }
                } else if skill.b(skill.noBlock), let dc = defCard, !(defSkill?.b(defSkill?.blockAllNonTrue) ?? false) {
                    // 铁实心球：普通防御牌当场砸碎；路障这类全防牌拦得住，不砸碎
                    self.discard.append(dc)
                    self.log("\(defender.name)的【\(dc.name)】被【\(card.name)】砸碎了，挡不住")
                } else if let dc = defCard, let ds = defSkill {
                    SoundPlayer.shared.play("defend_sfx")
                    self.battleDefenseCard = dc
                    self.discard.append(dc)
                    self.log("\(defender.name)用【\(dc.name)】防御")
                    if ds.b(ds.blockAllNonTrue) && !skill.b(skill.trueDmg) {
                        finalDmg = 0
                        self.log("\(defender.name)的【\(dc.name)】把这一下全挡了！")
                    } else if ds.defMode == "dodge" {
                        finalDmg = 0
                        self.log("\(defender.name)完全闪避了这次攻击")
                    } else if ds.b(skill.dismantle) {
                        finalDmg = 0
                        self.log("\(defender.name)拆掉了这张攻击牌")
                    } else if ds.b(skill.reflectPhys) {
                        finalDmg = 0
                        let back = ds.i(skill.reflectVal)
                        self.log("\(defender.name)反打 \(back) 点物理伤害")
                        _ = self.applyDamage(target: attacker, source: defender, rawDmg: back, ele: "phys", isAOE: false)
                    } else if let eb = ds.eleBlock, eb == ele && eb != "control" {
                        finalDmg = 0
                        self.log("\(defender.name)免疫了这次\(ele == "magic" ? "魔法" : "物理")伤害")
                    } else if let block = ds.blockOrNil(), block > 0 {
                        finalDmg = max(0, dmg - block)
                        self.log("\(defender.name)格挡 \(block) 点，剩 \(finalDmg)")
                    } else if ds.b(skill.transferAll) || ds.b(skill.shieldBy) || ds.b(skill.randomTransfer) {
                        let others = self.players.filter { $0.alive && $0.index != defender.index && $0.index != attacker.index }
                        if let t = others.max(by: { $0.hp < $1.hp }) {
                            finalDmg = 0
                            self.log("\(defender.name)把伤害转给了\(t.name)")
                            _ = self.applyDamage(target: t, source: attacker, rawDmg: dmg, ele: ele, isAOE: false)
                        } else {
                            // 无可转移目标（只剩自己和攻击者）：伤害落回自己，对齐安卓 transferOrShield 兜底
                            finalDmg = dmg
                        }
                    } else if ds.b(skill.destroyOnDef) {
                        finalDmg = 0
                        if !attacker.hand.isEmpty {
                            let i = Int.random(in: 0..<attacker.hand.count)
                            let c = attacker.hand.remove(at: i)
                            self.discard.append(c)
                            self.log("\(defender.name)打碎了\(attacker.name)的【\(c.name)】")
                        }
                    } else if ds.b(skill.keepDef) {
                        self.log("\(defender.name)的防御牌保留")
                    }
                    _ = controlled
                }
                if finalDmg > 0 {
                    let landed = self.applyDamage(target: defender, source: attacker, rawDmg: finalDmg, ele: isTrue ? "true" : ele, isAOE: hits > 1)
                    if landed > 0 { self.applyHitExtras(attacker: attacker, defender: defender, skill: skill) }
                }
                // 命中后附带控制
                if defender.alive && !self.gameOver && (skill.b(skill.withControl) || skill.b(skill.control)) {
                    self.applyControl(attacker: attacker, target: defender, turns: skill.ctrlTurns ?? 1)
                }
                if remaining > 1 {
                    self.schedule(after: 0.5) { hitOnce(remaining - 1) }
                } else {
                    if skill.b(skill.allOthers) {
                        for t in self.players where t.alive && t.index != attacker.index && t.index != defender.index {
                            let d = self.baseDamage(attacker: attacker, defender: t, skill: skill)
                            _ = self.applyDamage(target: t, source: attacker, rawDmg: d, ele: ele, isAOE: true)
                        }
                    }
                    self.schedule(after: 0.4) { completion() }
                }
            }
        }
        hitOnce(hits)
    }

    private func promptDefense(defender: Player, attacker: Player, card: Card, dmg: Int, ele: String, isControl: Bool, killMagic: Bool = false, completion: @escaping (Card?, Skill?) -> Void) {
        if gameOver || !defender.alive { completion(nil, nil); return }
        // 彻底疯狂：全员免防御，不弹防御界面
        if mode == .chaos && chaosCrazy { completion(nil, nil); return }
        let valid = self.validDefenseIndexes(defender: defender, ele: ele, isControl: isControl, killMagic: killMagic)
        if remoteSeats.contains(defender.index) {
            if valid.isEmpty {
                self.log("\(defender.name)没有能挡的牌，硬吃这一下")
                self.pushState(force: true)
                completion(nil, nil)
                return
            }
            let req = DefenseRequest(attackerName: attacker.name, cardName: card.name, dmg: dmg,
                                     ele: ele, isControl: isControl, killMagic: killMagic, validIndexes: valid)
            self.pendingRemoteDefense[defender.index] = completion
            self.pushState(force: true)
            if let data = try? JSONEncoder().encode(req),
               let text = String(data: data, encoding: .utf8) {
                if let cb = self.remotePromptSinks[defender.index] { cb(text) }
                else if defender.index == remoteIndex, let cb = self.onPromptText { cb(text) }
            }
            return
        }
        if defender.isAI {
            if let idx = self.aiPickDefense(defender: defender, valid: valid, dmg: dmg) {
                let c = defender.hand[idx]
                let s = c.skillList.filter { $0.kind == "def" }.first
                defender.hand.remove(at: idx)
                completion(c, s)
            } else {
                completion(nil, nil)
            }
            return
        }
        if valid.isEmpty {
            self.log("你没有能挡的牌，硬吃这一下")
            completion(nil, nil)
            return
        }
        var d = dmg
        if ele == "true" { d = dmg }
        defenseRequest = DefenseRequest(attackerName: attacker.name, cardName: card.name, dmg: d, ele: ele, isControl: isControl, killMagic: killMagic, validIndexes: valid)
        pendingDefenseResume = { completion(nil, nil) }
        self.pendingDefenseHandler = completion
        self.bump()
    }

    private var pendingDefenseHandler: ((Card?, Skill?) -> Void)? = nil

    func remoteDefend(handIndex: Int?, seat: Int? = nil) {
        let ri = seat ?? remoteIndex ?? -1
        guard let handler = pendingRemoteDefense[ri] else { return }
        pendingRemoteDefense.removeValue(forKey: ri)
        if let idx = handIndex, idx >= 0, idx < players[ri].hand.count {
            let c = players[ri].hand.remove(at: idx)
            let s = c.skillList.filter { $0.kind == "def" }.first
            self.bump()
            handler(c, s)
        } else {
            self.log("\(players[ri].name)没有防御")
            self.bump()
            handler(nil, nil)
        }
    }

    func humanDefend(handIndex: Int?) {
        guard let handler = pendingDefenseHandler else { return }
        defenseRequest = nil
        pendingDefenseHandler = nil
        if let idx = handIndex, idx >= 0, idx < me.hand.count {
            let c = me.hand.remove(at: idx)
            let s = c.skillList.filter { $0.kind == "def" }.first
            self.bump()
            handler(c, s)
        } else {
            self.log("你选择了不防御")
            self.bump()
            handler(nil, nil)
        }
    }

    func validDefenseIndexes(defender: Player, ele: String, isControl: Bool, killMagic: Bool = false) -> [Int] {
        var out: [Int] = []
        for (i, c) in defender.hand.enumerated() {
            let defs = c.skillList.filter { $0.kind == "def" }
            if defs.isEmpty { continue }
            let ok = defs.contains { s in
                if s.defMode == "dodge" {
                    if s.eleBlock == "control" { return false } // 跑操：控制专用，普通攻击防御不出
                    return true
                }
                if isControl { return false }
                if killMagic { return true } // 跑操音乐：魔法伤害，任何防御牌都能挡下这一下
                if s.b(skill_electraTrue) { return false }
                if s.wolfExecute == true { return false } // 暴起的狼：纯被动反咬，不进手动防御选项
                if s.controlAttackerOnDef == true { return ele == "magic" } // 禁止抽音：只收魔法
                if s.defMode == "special_vaccine" { return false } // 特殊疫苗：不进手动防御选项
                if ele == "true" { return false }
                if s.b(s.blockAllNonTrue) { return true } // 路障：除真伤外全挡
                // 反打类：全挡/只免疫某系/无限制全挡，照安卓顺序
                if s.b(s.reflectPhys) {
                    if s.b(s.blockBoth) { return true }
                    if let eb = s.eleBlock { return eb == ele }
                    return true
                }
                if s.b(s.destroyOnDef) { return true }
                if let eb = s.eleBlock { return eb == ele }
                if let only = s.defOnly { return only == ele }
                if s.b(s.dismantle) || s.b(s.transferAll) || s.b(s.shieldBy) { return true }
                if let block = s.dmg, block > 0 { return ele == "phys" } // 普通格挡只防物理
                return true
            }
            if ok { out.append(i) }
        }
        return out
    }

    private let skill_electraTrue = false

    private func aiPickDefense(defender: Player, valid: [Int], dmg: Int) -> Int? {
        guard !valid.isEmpty else { return nil }
        // 优先闪避（不掉血），其次格挡值高的
        var best: Int? = nil
        var bestScore = -1
        for i in valid {
            let c = defender.hand[i]
            guard let s = c.skillList.filter({ $0.kind == "def" }).first else { continue }
            var score = 1
            if s.defMode == "dodge" { score = 3 }
            if let b = s.dmg, b > 0 { score = b >= dmg ? 4 : 2 }
            if s.b(s.reflectPhys) { score = 5 }
            if score > bestScore { bestScore = score; best = i }
        }
        return best
    }

    // MARK: 控制

    func resolveControl(attacker: Player, target: Player, card: Card, skill: Skill, completion: @escaping () -> Void) {
        // 路灯：先照亮对方手牌（对齐安卓 applyControl 开头），再走免疫判定
        if card.id == "ludeng" {
            self.log("【路灯】照亮了\(target.name)的手牌")
            self.showEnemyHand(target, source: "路灯", viewer: attacker)
        }
        if target.immuneControl || target.immuneCtrlTurns > 0 {
            self.log("\(target.name)免疫了控制")
            completion()
            return
        }
        self.promptDefense(defender: target, attacker: attacker, card: card, dmg: 0, ele: "control", isControl: true) { defCard, _ in
            if let dc = defCard {
                self.battleDefenseCard = dc
                self.discard.append(dc)
                self.log("\(target.name)用【\(dc.name)】挡下了控制")
            } else {
                self.applyControl(attacker: attacker, target: target, turns: max(1, skill.ctrlTurns ?? 1))
            }
            self.schedule(after: 0.4) { completion() }
        }
    }

    private func applyControl(attacker: Player, target: Player, turns: Int) {
        if target.immuneControl || target.immuneCtrlTurns > 0 {
            self.log("\(target.name)免疫了控制")
            return
        }
        target.controlled = true
        target.ctrlTurns = max(target.ctrlTurns, turns)
        target.controlSkipped = false   // 新挂上的控制：本回合必跳过
        target.ctrlChain = 0
        self.log("\(target.name)被控 \(turns) 回合")
        // 铜线圈子断裂
        self.bump()
    }

    // MARK: 伤害

    @discardableResult
    func applyDamage(target: Player, source: Player?, rawDmg: Int, ele: String, isAOE: Bool) -> Int {
        let killNow = pendingKillMagic
        pendingKillMagic = false
        if gameOver || !target.alive || rawDmg <= 0 { return 0 }
        var dmg = rawDmg

        // 尺子碎片：挡下并原样反弹一次
        if target.reflectOnce {
            target.reflectOnce = false
            self.log("\(target.name)的尺子碎片挡下并反打 \(dmg) 点")
            if let s = source { _ = self.applyDamage(target: s, source: target, rawDmg: dmg, ele: ele, isAOE: false) }
            return 0
        }
        // 屁转魔法
        if target.reflectAllMagic > 0 && ele == "magic" {
            target.reflectAllMagic -= 1
            self.log("\(target.name)免疫了魔法，把伤害转成屁打给其他人")
            for t in players where t.alive && t.index != target.index {
                _ = self.applyDamage(target: t, source: target, rawDmg: dmg, ele: "magic", isAOE: true)
            }
            return 0
        }
        if target.roundInvincible {
            self.log("\(target.name)本回合无敌，伤害无效")
            return 0
        }
        if ele == "magic" {
            if target.immunoMagic > 0 { self.log("\(target.name)疫苗免疫了魔法伤害"); return 0 }
            if target.headphoneMagic > 0 { self.log("\(target.name)耳机免疫了魔法伤害"); return 0 }
            if target.maskMagic > 0 { target.maskMagic -= 1; self.log("\(target.name)口罩免疫了魔法伤害"); return 0 }
        }
        if ele == "phys" {
            // 猪鼻子这类装备的物理防御
            var block = target.equips.reduce(0) { $0 + (physBlockOf($1)) }
            block += target.permPhysBlock
            if block > 0 {
                let used = min(block, dmg)
                dmg -= used
                self.log("\(target.name)的物理防御抵消 \(used) 点，剩 \(dmg)")
            }
        }
        // 免疫魔法（3470卫士）
        if ele == "magic" {
            if target.equips.contains(where: { $0.skillList.contains { $0.eq == "admin_guard" } }) {
                self.log("\(target.name)的370卫士挡住了魔法")
                return 0
            }
        }

        if dmg <= 0 { return 0 }

        if killNow {
            // 跑操音乐：没被挡住就直接听死，不看血量多少，也不飘伤害数字
            target.hp = 0
            hitFlash = 0
            hitTarget = target.index
            hitValue = 0
            SoundPlayer.shared.play("kill")
            let who = (source == nil || source!.index == target.index) ? "" : "\(source!.name)把"
            self.log("\(who)\(target.name)听死了！")
        } else {
            target.hp = max(0, target.hp - dmg)
            hitFlash = dmg
            hitTarget = target.index
            hitValue = dmg
            SoundPlayer.shared.play(dmg >= 3 ? "hit2" : "hit1")
            if UserDefaults.standard.object(forKey: "vibrate_on") as? Bool ?? true {
                UIImpactFeedbackGenerator(style: dmg >= 3 ? .heavy : .light).impactOccurred()
            }
            if let s = source { target.hate[s.index, default: 0] += dmg }
            self.log("\(target.name)受到 \(dmg) 点\(eleName(ele))伤害，剩 \(max(0, target.hp))")
        }
        if target.xiangyu && target.hp > 0 && target.hp < 3 {
            target.hp = 0
            self.log("\(target.name)血只剩一点，乌江自刎")
        }

        // 竹节蛇：挨打摸一张
        if target.ondraw {
            self.draw(target, 1)
            target.ondraw = false
            self.removeEquip(target, eq: "ondraw")
            self.log("\(target.name)的竹节蛇摸了一张")
        }
        // 免死
        if target.hp <= 0 {
            if target.reviveOnce {
                target.reviveOnce = false
                target.hp = target.maxHp
                self.log("\(target.name)的司母戒顶触发，满血复活！")
            } else if target.deathsave {
                target.deathsave = false
                target.hp = 1
                self.removeEquip(target, eq: "deathsave")
                self.log("\(target.name)的免死护符挡下了致命伤，回到 1 血")
            }
        }
        if target.hp <= 0 { self.killPlayer(target, by: "伤害") }
        self.checkWin()
        self.bump()
        return dmg
    }

    private func eleName(_ e: String) -> String {
        switch e {
        case "magic": return "魔法"
        case "true": return "真实"
        default: return "物理"
        }
    }

    private func physBlockOf(_ card: Card) -> Int {
        var n = 0
        for s in card.skillList {
            if let v = s.physBlockVal { n += v }
        }
        return n
    }

    private func applyHitExtras(attacker: Player, defender: Player, skill: Skill) {
        if skill.b(skill_virus) {
            defender.virus += 1
            self.log("\(defender.name)感染了新冠")
        }
        if let d = skill.dot, let v = d.val, let t = d.turns {
            defender.dot += t
            defender.dotVal = v
            self.log("\(defender.name)中了红笔，持续 \(t) 回合 -\(v)")
        }
        if skill.b(skill_destroyHand) && !defender.hand.isEmpty {
            let i = Int.random(in: 0..<defender.hand.count)
            let c = defender.hand.remove(at: i)
            discard.append(c)
            self.log("\(defender.name)被打碎一张手牌【\(c.name)】")
        }
        if skill.b(skill_steal) && !defender.hand.isEmpty {
            let n = max(1, skill.i(skill.stealCount))
            for _ in 0..<n where !defender.hand.isEmpty {
                let i = Int.random(in: 0..<defender.hand.count)
                let c = defender.hand.remove(at: i)
                attacker.hand.append(c)
                self.log("\(attacker.name)偷走了\(defender.name)的【\(c.name)】")
            }
        }
        if skill.i(skill.drawOnHit) > 0 {
            self.draw(attacker, skill.i(skill.drawOnHit))
            self.log("\(attacker.name)命中后摸了 \(skill.i(skill.drawOnHit)) 张")
        }
        if skill.b(skill_sweep) && !defender.hand.isEmpty {
            let n = max(1, skill.i(skill.sweepCount))
            for _ in 0..<n where !defender.hand.isEmpty {
                let i = Int.random(in: 0..<defender.hand.count)
                let c = defender.hand.remove(at: i)
                discard.append(c)
                self.log("\(defender.name)的【\(c.name)】被扫飞")
            }
        }
        // 水盆：极寒里命中把对方冻住，控 N 回合不能出牌
        if mode == .cold, let fc = skill.freezeCold, fc > 0, defender.alive {
            self.applyControl(attacker: attacker, target: defender, turns: fc)
        }
    }

    private let skill_virus = true
    private let skill_destroyHand = true
    private let skill_steal = true
    private let skill_sweep = true

    private func killPlayer(_ p: Player, by: String) {
        if !p.alive { return }
        if mode == .qin {
            // 秦军没死之前，楚军这边被打死一次就满血复活并变强
            let qinAlive = players.contains { $0.team == "qin" && $0.alive && $0.index == 2 }
            if p.team == "min" && qinAlive && !p.qinRevived && !p.xiangyu {
                p.qinRevived = true
                p.maxHp *= 2
                p.hp = p.maxHp
                p.permPhysBlock += 1
                p.dmgMul *= 2
                p.skipWall = true
                self.log("\(p.name)被打死了，秦军还没倒，硬撑着满血站起来：血上限 \(p.maxHp)，永久物防 +1，伤害 ×2，抓不动去修长城了")
                self.bump()
                return
            }
        }
        p.dead = true
        p.hp = 0
        SoundPlayer.shared.play("kill\(Int.random(in: 1...5))")
        let cards = p.hand
        p.hand.removeAll()
        discard.append(contentsOf: cards)
        self.log("\(p.name)出局了（\(by)）")
        if mode == .qin && p.index == 2 && !p.xiangyu {
            switchToChuHan()
        }
        self.checkWin()
    }

    func checkWin() {
        if gameOver || training { return }
        if mode == .qin {
            let qinAlive = players.filter { $0.team == "qin" && $0.alive }
            let minAlive = players.filter { $0.team == "min" && $0.alive }
            if qinAlive.isEmpty || minAlive.isEmpty {
                gameOver = true
                winnerName = qinAlive.isEmpty ? "楚" : "秦"
                rankList = players.sorted { $0.hp > $1.hp }.map { "\($0.name) \(max(0, $0.hp)) 血" }
                self.log(qinAlive.isEmpty ? "秦军全灭了，楚这边赢" : "楚这边全灭了，秦赢")
                self.bump()
                return
            }
        }
        if mode == .sanguo {
            if bagongStarted {
                var jinAlive = 0, zhuAlive = 0
                for q in players where q.alive {
                    if q.jin { jinAlive += 1 } else if q.zhuhou { zhuAlive += 1 }
                }
                if jinAlive == 0 || zhuAlive == 0 {
                    let jinWin = zhuAlive == 0
                    gameOver = true
                    winnerName = players.first(where: { $0.alive && (jinWin ? $0.jin : $0.zhuhou) })?.name
                    self.log(jinWin ? "晋灭尽诸侯，八王之乱结束——晋胜！" : "诸侯联手打垮了晋，八王之乱结束——诸侯共同获胜！")
                    self.bump()
                    return
                }
            } else {
                var teams = Set<String>()
                for q in players where q.alive {
                    if let t = q.team { teams.insert(t) }
                }
                if teams.count <= 1 {
                    self.startBagong()
                    self.checkWin()
                    return
                }
            }
        }
        let alive = players.filter { $0.alive }
        if alive.count <= 1 {
            gameOver = true
            winnerName = alive.first?.name
            if let w = winnerName, alive.first?.index == 0 {
                self.log("你赢了！")
            } else {
                self.log("\(winnerName ?? "无人")赢了这一局")
            }
            self.bump()
        }
    }

    /// 三国·八王之乱：一方统一天下后转为晋，其余被灭者以诸侯身份复活围攻晋
    private func startBagong() {
        bagongStarted = true
        bagongStartRound = max(1, roundNo)
        let jinTeam = players.first(where: { $0.alive })?.team
        var zhuCount = 0
        for p in players {
            if jinTeam != nil && p.team == jinTeam {
                p.jin = true
                p.zhuhou = false
                p.team = "jin"
                p.maxHp += 8
                p.hp = p.maxHp
            } else {
                p.jin = false
                p.zhuhou = true
                p.dead = false
                p.maxHp = 10
                p.hp = 10
                p.controlled = false
                p.ctrlTurns = 0
                p.hand.removeAll()
                zhuCount += 1
            }
        }
        self.log("【八王之乱】已统一天下，转为「晋」！其余 \(zhuCount) 人作为诸侯复活，围攻晋")
        self.log("晋：血上限+8、每回合回 1 血、伤害常驻×2；诸侯：血上限 10，前 3 回合诸侯之间不能互砍")
        self.bump()
    }

    /// 三国：阵营回血（魏每回合+1；吴前 6 回合+1；晋常驻回 1），第 6 回合蜀吴同盟解除
    private func sanGuoTurnStart(_ p: Player) {
        if roundNo >= 6 && !sgAllianceBroken {
            sgAllianceBroken = true
            self.log("第 6 回合：蜀吴同盟解除！从这一回合起，蜀军与吴军也能互相攻击")
        }
        let heal = p.jin || p.team == "wei" || (!bagongStarted && p.team == "wu" && roundNo <= 6)
        if heal && p.hp < p.maxHp {
            p.hp = min(p.maxHp, p.hp + 1)
            self.log("\(p.name)阵营加成：回血 +1（\(p.hp)/\(p.maxHp)）")
        }
    }

    // MARK: 装备

    private func applyEquip(_ p: Player, card: Card, skill: Skill) {
        p.equips.append(card)
        switch skill.eq {
        case "ondraw": p.ondraw = true
        case "deathsave": p.deathsave = true
        case "reviveOnce": p.reviveOnce = true
        case "bonusdmg": p.bonusDmg += skill.i(skill.val)
        case "immuno_magic": p.immunoMagic = skill.i(skill.turns)
        case "physBlock1":
            // 语文老师的帽子：永久防具，进不可消耗的防御池，挨打不掉
            if skill.b(skill.equipPersist) { p.permPhysBlock += 1 } else { p.physBlock += 1 }
        default: break
        }
        if let v = skill.physBlockVal, v > 0 { self.log("\(p.name)物理防御 +\(v)") }
        if skill.b(skill.equipImmuneCtrl) { p.immuneCtrlTurns = 99 }
        // 广播控制器：自己接下来 N 回合免疫控制（对齐安卓 immuneCtrlTurns 分支）
        if let n = skill.immuneCtrlTurns, n > 0, n < 99 {
            p.immuneCtrlTurns = max(p.immuneCtrlTurns, n)
            p.immuneControl = true
            self.log("\(p.name)接下来\(n)回合免疫控制")
        }
        if let mul = skill.permDmgMul, mul > 1 { p.dmgMul = mul }
        self.log("【\(card.name)】装备到\(p.name)的场上")
        self.bump()
    }

    private func removeEquip(_ p: Player, eq: String) {
        if let i = p.equips.firstIndex(where: { $0.skillList.contains { $0.eq == eq } }) {
            let c = p.equips.remove(at: i)
            discard.append(c)
        }
    }

    /// 钓钩尺：偷一个增益过来；没增益返回 false（牌退回手牌）。对齐安卓 stealOneBuff
    @discardableResult
    private func stealOneBuff(_ me: Player, _ t: Player) -> Bool {
        if t.dmgMul > 1 {
            me.dmgMul = t.dmgMul; t.dmgMul = 1
            self.log("\(me.name)用【钓钩尺】把\(t.name)的伤害×2钩了过来！")
            return true
        }
        if t.bonusDmg > 0 {
            let v = t.bonusDmg; t.bonusDmg = 0; me.bonusDmg += v
            self.log("\(me.name)钩走了\(t.name)的伤害 +\(v)")
            return true
        }
        if t.permPhysBlock > 0 {
            let v = t.permPhysBlock; t.permPhysBlock = 0; me.permPhysBlock += v
            self.log("\(me.name)钩走了\(t.name)的永久物防 \(v)")
            return true
        }
        if t.physBlock > 0 {
            let v = t.physBlock; t.physBlock = 0; me.physBlock += v
            self.log("\(me.name)钩走了\(t.name)的物防 \(v)")
            return true
        }
        if t.immunoMagic > 0 || t.headphoneMagic > 0 {
            let v = t.immunoMagic + t.headphoneMagic
            t.immunoMagic = 0; t.headphoneMagic = 0; me.immunoMagic += v
            self.log("\(me.name)钩走了\(t.name)的免魔 \(v) 回合")
            return true
        }
        if t.immuneCtrlTurns > 0 {
            let v = t.immuneCtrlTurns; t.immuneCtrlTurns = 0; t.immuneControl = false
            me.immuneCtrlTurns = max(me.immuneCtrlTurns, v)
            self.log("\(me.name)钩走了\(t.name)的免控")
            return true
        }
        if t.ammo > 0 {
            let v = t.ammo; t.ammo = 0; me.ammo += v
            self.log("\(me.name)钩走了\(t.name)的弹药 \(v)")
            return true
        }
        // 挂在身上的装备也算增益：370安全卫士、免魔口罩/耳机、跟我跑、反弹甲、物防装都能钩走
        if stealEquipBuff(me, t) { return true }
        self.log("\(t.name)身上没有增益，钩了个空")
        return false
    }

    /// 钓钩尺：从对方场上挑一件增益装备搬到自身，挂在对方身上的数值一并撤掉
    private func stealEquipBuff(_ me: Player, _ t: Player) -> Bool {
        guard !t.equips.isEmpty else { return false }
        for (i, e) in t.equips.enumerated() {
            guard let es = e.skillList.first(where: { $0.kind == "equip" }) else { continue }
            // 免死/复活类是保命件，不当增益钩走
            if es.eq == "reviveOnce" || es.eq == "deathsave" || e.id == "wuzhongqiqi" { continue }
            let c = t.equips.remove(at: i)
            clearEquipBuff(t, es)
            applyEquip(me, card: c, skill: es)
            self.log("\(me.name)用【钓钩尺】把\(t.name)的【\(c.name)】钩了过来")
            return true
        }
        return false
    }

    /// 把某件装备挂在原主身上的效果撤掉（装备本身已被钩走）
    private func clearEquipBuff(_ p: Player, _ sk: Skill) {
        guard let eq = sk.eq else { return }
        switch eq {
        case "ondraw": p.ondraw = false
        case "perm_dmg_x2": p.dmgMul = 1
        case "immune_ctrl": p.immuneCtrlTurns = 0; p.immuneControl = false
        case "bonusdmg": p.bonusDmg = max(0, p.bonusDmg - sk.i(sk.val))
        case "immuno_magic": p.immunoMagic = max(0, p.immunoMagic - sk.i(sk.turns))
        case "headphoneMagic": p.headphoneMagic = 0
        case "reflectAllMagic": p.reflectAllMagic = 0
        case "physBlock1":
            if sk.b(sk.equipPersist) { p.permPhysBlock = max(0, p.permPhysBlock - 1) }
            else { p.physBlock = max(0, p.physBlock - 1) }
        case "physBlock2":
            let v = sk.physBlockVal ?? 2
            p.physBlock = max(0, p.physBlock - v)
        case "kouzhaoArmor": p.maskMagic = 0
        default: break
        }
    }

    // MARK: 功能牌

    func resolveFunc(_ p: Player, card: Card, skill: Skill, completion: @escaping () -> Void) {
        var lines: [String] = []

        // 显卡：偷看别人一次手牌（对齐安卓 peekHand 分支）
        if skill.b(skill.peekHand) {
            let os = aliveOthers(p)
            if let t = p.isAI ? os.randomElement() : os.first {
                self.showEnemyHand(t, source: "显卡", viewer: p)
                self.log("\(p.name)用【显卡】看了\(t.name)的手牌")
                lines.append("看了\(t.name)一次手牌")
            } else {
                self.log("场上没别人，显卡没得看")
                lines.append("场上没别人，没得看")
            }
        }

        // 广播控制器：控除自己外所有人 N 回合；只要控住人就切《运动员进行曲》
        if skill.b(skill.ctrlAllOthers) {
            let turns = max(1, skill.i(skill.ctrlTurns))
            var gotAnyone = false
            for t in aliveOthers(p) {
                if t.immuneControl || t.immuneCtrlTurns > 0 {
                    self.log("\(t.name)免疫控制，【\(card.name)】控不住他")
                    continue
                }
                t.controlled = true
                t.controlSkipped = false
                t.ctrlChain = 0
                t.ctrlTurns = max(t.ctrlTurns, turns)
                t.coldControl = false
                self.log("【\(card.name)】：\(t.name)被控\(turns)回合不能出牌")
                gotAnyone = true
                if card.id == "guangbokongzhiqi" && !broadcastControlled.contains(t.index) {
                    broadcastControlled.append(t.index)
                }
            }
            if gotAnyone && card.id == "guangbokongzhiqi" && !broadcastMusicOn {
                broadcastMusicOn = true
                SoundPlayer.shared.startBGM(track: "yundongyuanjinxingqu")
                self.log("广播开始播《运动员进行曲》——被控的人还没缓过来，音乐就不停")
            }
            lines.append(gotAnyone ? "控住全场 \(turns) 回合" : "场上没别人，广播空空地响了一下")
            completion()
            return
        }

        if let heal = skill.heal, heal > 0 {
            let amount = heal >= 99 ? p.maxHp : heal
            let before = p.hp
            p.hp = min(p.maxHp, p.hp + amount)
            lines.append("回了 \(p.hp - before) 血（\(p.hp)/\(p.maxHp)）")
            // 大/小样糖：第一次吃剥一张糖纸入手；每次有概率被控；次数吃完弃牌
            if let candy = skill.candyUses, candy > 0 {
                let tea = skill.b(skill.transformTea)
                let ck = "\(p.index)|\(card.id)"
                var left = candyLeft[ck] ?? candy
                let firstBite = left >= candy
                if firstBite && !tea, let tz = CardDB.card("tangzhi") {
                    p.hand.append(tz)
                    lines.append("把【\(card.name)】的糖纸剥了下来，收进手里（这张糖只给这一次）")
                }
                if let cp = skill.candyCtrlPct, cp > 0, Int.random(in: 0..<100) < cp {
                    p.controlled = true
                    p.controlSkipped = false
                    p.ctrlTurns = max(1, p.ctrlTurns)
                    lines.append("被老师发现，被控一回合！")
                }
                left -= 1
                candyLeft[ck] = left
                if left > 0 {
                    p.hand.append(card)
                    handReturnedCard = card
                    lines.append("【\(card.name)】还能吃 \(left) 次")
                } else {
                    lines.append("【\(card.name)】吃完了")
                }
            }
        }
        if let n = skill.draw, n > 0 {
            self.draw(p, n)
            lines.append("摸了 \(n) 张")
        }
        if skill.b(skill.selfVirus) {
            p.virus = max(p.virus, 1)
            lines.append("感染新冠")
        }
        if let n = skill.ammo, n > 0 {
            p.ammo += n
            lines.append("弹药 +\(n)")
        }
        if skill.b(skill.sleep) {
            p.sleep = true
            lines.append("进入睡眠，这回合不会被打")
        }
        if skill.b(skill.immuneControl) {
            p.immuneControl = true
            lines.append("本回合免疫控制")
        }
        if skill.b(skill.roundInvincible) {
            p.roundInvincible = true
            lines.append("本回合免疫所有伤害")
        }
        if let n = skill.selfDodge, n > 0 {
            p.roundInvincible = true
            lines.append("接下来 \(n) 回合免疫伤害")
        }
        if skill.b(skill.clearControl) {
            p.controlled = false
            p.ctrlTurns = 0
            lines.append("化解了身上的控制")
        }
        if skill.b(skill.takeBack), let last = p.lastPlayed {
            p.hand.append(last)
            lines.append("拿回了【\(last.name)】")
        }
        if let n = skill.extraPlays, n > 0 {
            if card.id == "qianglijiaobang" {
                p.extraPlaysNext += n
                lines.append("用强力胶棒把自己粘住，已粘住\(p.extraPlaysNext)张，下个自己回合起每回合多出\(p.extraPlaysNext)张牌")
            } else {
                p.extraPlays += n
                lines.append("额外出牌 +\(n)")
            }
        }
        if let n = skill.permDmgUp, n > 0 {
            p.bonusDmg += n
            lines.append("永久伤害 +\(n)")
        }
        if let n = skill.permPhysBlockUp, n > 0 {
            p.permPhysBlock += n
            lines.append("永久物理防御 +\(n)")
        }
        if let n = skill.maxHpSet, n > 0 {
            p.maxHp = n
            p.hp = min(p.hp, p.maxHp)
            lines.append("血上限设为 \(n)")
        }
        if skill.b(skill.handReset) {
            p.handReset = true
            lines.append("以后每轮开始手牌重置到 10 张")
        }
        if let t = skill.periodicDrawTurns, let c = skill.periodicDrawCards, t > 0 {
            p.periodicTurns = t
            p.periodicCards = c
            p.periodicLeft = t
            lines.append("每 \(t) 回合自动摸 \(c) 张")
        }
        if skill.b(skill.infectAll) {
            for t in foes(p) {
                t.virus += 1
            }
            lines.append("除自己外所有人感染新冠")
        }
        if let n = skill.selfImmunoMagic, n > 0 {
            p.immunoMagic = n
            lines.append("\(n) 回合免疫魔法")
        }
        if skill.b(skill.taunt) {
            for t in foes(p) {
                t.tauntBy = p.index
            }
            lines.append("其他人下次只能打自己")
        }
        if skill.b(skill.killDirect) {
            let others = foes(p)
            if let t = others.min(by: { $0.hp < $1.hp }) {
                if let rb = t.hand.first(where: { $0.id == "luzhang" }) {
                    t.hand.removeAll { $0.id == "luzhang" }
                    self.discard.append(rb)
                    self.discard.append(card)
                    self.log("\(t.name)甩出【路障】把铲车拦下，没被铲死")
                } else {
                    self.log("铲车直接铲向\(t.name)，挡不住！")
                    self.killPlayer(t, by: "铲车")
                }
            }
            lines.append("直接铲死一人")
        }
        if skill.b(skill.stealCard) && !foes(p).isEmpty {
            let others = foes(p)
            if let t = others.randomElement(), !t.hand.isEmpty {
                let i = Int.random(in: 0..<t.hand.count)
                let c = t.hand.remove(at: i)
                p.hand.append(c)
                lines.append("偷走了\(t.name)的【\(c.name)】")
            }
        }
        // 钓钩尺：偷走对方身上的增益（含装备）；没增益就退回手牌、接着出下一张
        if skill.b(skill.stealBuff) {
            let valid = foes(p)
            if valid.isEmpty {
                p.hand.append(card)
                handReturnedCard = card
                lines.append("没有可钩的人，钓钩尺退回手牌")
            } else {
                let t = p.isAI ? valid.randomElement()!
                    : (valid.first { $0.index == aimTarget && $0.alive } ?? valid.first!)
                if stealOneBuff(p, t) {
                    lines.append("钩走了\(t.name)的增益")
                } else {
                    p.hand.append(card)
                    handReturnedCard = card
                    p.extraPlays = max(p.extraPlays, 1)
                    lines.append("\(t.name)身上没有增益，钓钩尺退回手牌")
                }
            }
        }
        if skill.b(skill.sweepHand) || skill.b(skill.sweepAway) {
            let others = players.filter { $0.alive && $0.index != p.index && !$0.hand.isEmpty }
            if let t = others.randomElement() {
                let i = Int.random(in: 0..<t.hand.count)
                let c = t.hand.remove(at: i)
                discard.append(c)
                lines.append("吹飞了\(t.name)的【\(c.name)】")
            }
        }
        if let n = skill.forceDiscard, n > 0 {
            let others = foes(p)
            if let t = others.randomElement() {
                for _ in 0..<n where !t.hand.isEmpty {
                    let i = Int.random(in: 0..<t.hand.count)
                    let c = t.hand.remove(at: i)
                    discard.append(c)
                    lines.append("\(t.name)被迫弃掉【\(c.name)】")
                }
            }
        }
        if skill.b(skill.randomStatus) {
            let roll = Int.random(in: 0..<3)
            switch roll {
            case 0: p.virus += 1; lines.append("随机到新冠感染")
            case 1: p.dot += 2; p.dotVal = 1; lines.append("随机到红笔持续伤害")
            default: p.bonusDmg += 1; lines.append("随机到伤害 +1")
            }
        }
        if let n = skill.selfCtrl, n > 0 {
            p.controlled = true
            p.controlSkipped = false
            p.ctrlChain = 0
            p.ctrlTurns = n
            lines.append("自己被控 \(n) 回合")
        }
        if mode == .cold, let n = skill.coldSelfCtrl, n > 0 {
            // 超级小苏打：极寒里自己用会冻僵，自被控 N 回合
            p.controlled = true
            p.controlSkipped = false
            p.ctrlChain = 0
            p.ctrlTurns = n
            lines.append("极寒里撒小苏打，手全冻僵了——自己被控 \(n) 回合")
        }
        if let n = skill.healIfHit, n > 0 {
            p.hp = min(p.maxHp, p.hp + n)
            lines.append("回了 \(n) 血")
        }
        if skill.b(skill.reviveOnce) {
            p.reviveOnce = true
            lines.append("本局首次死亡满血复活一次")
        }
        if skill.b(skill.removeBuff) {
            let others = players.filter { $0.alive && $0.index != p.index && $0.bonusDmg > 0 }
            if let t = others.first {
                t.bonusDmg -= 1
                lines.append("消除了\(t.name)一个增益")
            }
        }
        if let n = skill.muscleDmg, n > 0 {
            p.bonusDmg += n
            p.muscleArmed = true
            lines.append("永久伤害 +\(n)")
        }
        if let n = skill.hateTurns, n > 0 {
            let opts = foes(p)
            if let t = opts.first(where: { $0.index == aimTarget && $0.alive }) ?? opts.randomElement() {
                globalHateTarget = t.index
                globalHateTurns = n
                lines.append("所有人 \(n) 回合内强制集火 \(t.name)")
            }
        }
        if skill.b(skill.choiceHealDmg) {
            p.hp = min(p.maxHp, p.hp + 3)
            lines.append("回 3 血")
        }
        if skill.b(skill.drawStar3) {
            self.draw(p, 1)
            lines.append("摸一张（档案袋：三星以上）")
        }
        if skill.b(skill.cdDrive) {
            self.draw(p, 1)
            lines.append("摸了 1 张")
        }
        if skill.b(skill.clearOneNeg) {
            if p.virus > 0 { p.virus = 0; lines.append("清掉了新冠感染") }
            else if p.controlled { p.controlled = false; lines.append("清掉了被控") }
            else if p.dot > 0 { p.dot = 0; lines.append("清掉了红笔") }
        }
        if let n = skill.snowman, n > 0 {
            lines.append("雪人效果 \(n) 回合")
        }
        if let n = skill.delayedGas, n > 0 {
            pendingGas = n
            lines.append("下回合全体受 \(n) 点魔法伤害")
        }
        if skill.b(skill.bag) {
            lines.append("把对方装进麻袋")
        }
        if skill.b(skill.disguise) {
            lines.append("种下一张伪装牌")
        }

        if skill.i(skill.copySkill) > 0 {
            var cap = skill.copySkill ?? 1
            if mode == .cold && card.id == "bijibendiannao" {
                cap = 1
                lines.append("极寒里【笔记本电脑】冻得只剩一格电，最多复制 1 个技能")
            }
            let key = "\(p.index)|\(card.id)"
            let prior = copyLeft[key]
            let left = prior ?? cap
            if copyFix && left <= 0 {
                lines.append("这张【\(card.name)】复制次数用完了")
                for l in lines { self.log("\(p.name)：\(l)") }
                self.bump()
                completion()
                return
            }
            copyLeft[key] = copyFix ? max(0, left - 1) : cap
            log("\(p.name)这张【\(card.name)】还剩 \(max(0, left - 1)) 次可复制")
            let others = players.filter { $0.alive && $0.index != p.index && !$0.hand.isEmpty }
            if let t = others.randomElement(), let c = t.hand.randomElement(),
               let s = c.skillList.filter({ $0.kind != "def" }).randomElement() {
                log("\(p.name)复制了\(t.name)的【\(c.name)】：\(s.text ?? "")")
                if s.kind == "attack" {
                    if let target = foes(p).randomElement() {
                        let d = baseDamage(attacker: p, defender: target, skill: s)
                        _ = applyDamage(target: target, source: p, rawDmg: d, ele: s.ele ?? "phys", isAOE: false)
                    }
                } else if s.kind == "control" {
                    if let target = foes(p).randomElement() {
                        applyControl(attacker: p, target: target, turns: max(1, s.ctrlTurns ?? 1))
                    }
                } else {
                    resolveFunc(p, card: c, skill: s) { }
                }
                SoundPlayer.shared.play("drive_play")
                lines.append("复制生效")
            } else {
                SoundPlayer.shared.play("drive_fail")
                lines.append("没找到能复制的牌")
            }
        }

        if lines.isEmpty {
            lines.append(skill.text ?? "没有额外效果")
        }
        for l in lines { self.log("\(p.name)：\(l)") }
        self.bump()
        completion()
    }

    private let skill_skip = 0

    // MARK: AI

    func resumeAITurn(_ p: Player) { aiTurn(p) }

    // 读残局后把当前这回合接上
    func resumeTurn() {
        guard !gameOver, let p = currentPlayer() else { return }
        bump()
        if p.controlled { schedule(after: 0.6) { self.nextTurn() }; return }
        if p.isAI {
            schedule(after: 0.9) { self.aiTurn(p) }
        } else {
            myTurn = true
            busy = false
        }
    }

    private func aiTurn(_ p: Player) {
        if mode == .chaos && chaosCrazy {
            guard !gameOver, p.alive else { return }
        } else {
            guard !gameOver, p.alive, currentPlayer() === p else { return }
        }
        if p.controlled {
            self.nextTurn()
            return
        }
        let enemies = foes(p)
        if enemies.isEmpty { self.checkWin(); return }

        // 仇恨对象优先，其次血最少的
        let tauntTarget = enemies.first { $0.index == p.tauntBy }
        let weakest = tauntTarget ?? enemies.min(by: { $0.hp < $1.hp })!

        var bestIdx = -1
        var bestSkill = -1
        var bestScore = -1.0
        let lv = packRef?.aiLevel ?? (UserDefaults.standard.object(forKey: "wz_ai_level") as? Int ?? 1)

        for (i, c) in p.hand.enumerated() {
            if mode == .cold && DeckBuilder.coldDead.contains(c.id) { continue }
            let coldTea = mode == .cold && (DeckBuilder.frozenTea.contains(c.id) || c.id == "baisuishan")
            for (si, s) in c.skillList.enumerated() where s.kind != "def" {
                let baseEff = coldTea ? frozenTeaSkill(c) : s
                // 狂轰乱炸简单/普通、未疯狂：桌凳按 3 物理攻击牌评分（对齐安卓 AI 选牌）
                let aiDesk = c.id == "zhuozishangdengzi" && mode == .chaos && !chaosCrazy && lv != 2
                let eff = aiDesk ? chaosAttackSkill(c.id) : baseEff
                var score = 0.0
                switch eff.kind {
                case "attack":
                    var dmg = Double(eff.i(eff.val) + p.bonusDmg)
                    if eff.b(eff.half) { score = 50 }
                    if eff.b(eff.trueDmg) { score += 4 }
                    if dmg >= Double(weakest.hp) { score += 6 }
                    if eff.b(eff.allOthers) { dmg *= Double(max(1, enemies.count)) }
                    score += dmg
                case "control":
                    score = 7
                case "equip":
                    score = p.equips.count < 2 ? 5 : 1
                default:
                    if let heal = eff.heal, heal > 0 {
                        score = p.hp <= 6 ? 9 : -1
                    } else if eff.i(eff.draw) > 0 {
                        score = 4
                    } else {
                        score = 3
                    }
                }
                if lv == 0 {
                    // 简单档：乱出，不太看伤害
                    score = Double.random(in: 0...11)
                } else if lv == 2 {
                    // 困难档：优先高伤害/击杀，其次控制与装备
                    if eff.kind == "attack" { score += 3 }
                    if eff.kind == "control" { score += 1.5 }
                }
                if score > bestScore {
                    bestScore = score
                    bestIdx = i
                    bestSkill = si
                }
            }
        }

        guard bestIdx >= 0, bestScore > 0 else {
            self.log("\(p.name)没有能出的牌")
            self.nextTurn()
            return
        }

        let card = p.hand[bestIdx]
        let skill = card.skillList[bestSkill]
        p.hand.remove(at: bestIdx)
        p.lastPlayed2 = p.lastPlayed
        p.lastPlayed = card
        battleCard = card
        battleDefenseCard = nil
        switch card.id {
        case "chanchehong": SoundPlayer.shared.play("chanche_red_sfx")
        case "dianwaimai": SoundPlayer.shared.play("dianwaimai_ok")
        case "heitao": SoundPlayer.shared.play("spade_sfx")
        case "haitun": SoundPlayer.shared.play("dolphin_sfx")
        default: break
        }
        self.log("\(p.name)打出【\(card.name)】：\(skill.text ?? "")")
        self.bump()

        // ===== 极寒模式的特殊判定 =====
        if mode == .cold {
            if DeckBuilder.coldDead.contains(card.id) {
                coldDeadPlay(p, card)
                return
            }
            if card.id == "chanche" {
                self.log("\(p.name)的铲车在冰面上直接滑飞，没有造成伤害")
                finishPlay(p)
                return
            }
            if card.id == "chanchehong" {
                slipCrash(p)
                finishPlay(p)
                return
            }
            if DeckBuilder.frozenTea.contains(card.id) || card.id == "baisuishan" {
                self.log("【\(card.name)】在极寒里冻硬了，只能当 2 物理攻击牌打，喝不了")
                let t = (tauntTarget ?? enemies.min(by: { $0.hp < $1.hp }))
                if let t = t {
                    self.dealAttack(attacker: p, defender: t, card: card, skill: frozenTeaSkill(card)) {
                        self.finishPlay(p)
                    }
                } else {
                    self.finishPlay(p)
                }
                return
            }
        }

        let aiDeskAtk = card.id == "zhuozishangdengzi" && mode == .chaos && !chaosCrazy && lv != 2
        let useSkill = aiDeskAtk ? chaosAttackSkill(card.id) : skill
        switch useSkill.kind {
        case "attack":
            let target = (tauntTarget ?? enemies.min(by: { $0.hp < $1.hp }))!
            self.dealAttack(attacker: p, defender: target, card: card, skill: useSkill) {
                self.finishPlay(p)
            }
        case "control":
            let target = enemies.min(by: { $0.hp < $1.hp })!
            self.resolveControl(attacker: p, target: target, card: card, skill: skill) {
                self.finishPlay(p)
            }
        case "equip":
            self.applyEquip(p, card: card, skill: skill)
            self.schedule(after: 0.6) { self.finishPlay(p) }
        default:
            self.resolveFunc(p, card: card, skill: skill) {
                self.finishPlay(p)
            }
        }
    }
}

private extension Player {
    func busyReset() { }
}

private extension Skill {
    func blockOrNil() -> Int? {
        if let b = dmg, b > 0 { return b }
        return nil
    }
}
