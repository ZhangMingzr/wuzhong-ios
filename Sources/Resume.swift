import Foundation

// MARK: - 残局存档（照安卓 ResumeStore：退出前把整局状态存下来，回来接着打）

struct SavedPlayer: Codable {
    var name: String
    var isAI: Bool
    var hp: Int
    var maxHp: Int
    var hand: [Card]
    var equips: [Card]
    var bonusDmg: Int
    var dmgMul: Int
    var permPhysBlock: Int
    var ammo: Int
    var extraPlays: Int
    var extraPlaysNext: Int?
    var controlled: Bool
    var ctrlTurns: Int
    var virus: Int
    var dot: Int
    var dotVal: Int
    var deathsave: Bool
    var ondraw: Bool
    var sleep: Bool
    var immuneControl: Bool
    var immuneCtrlTurns: Int
    var roundInvincible: Bool
    var reviveOnce: Bool
    var reflectOnce: Bool
    var immunoMagic: Int
    var headphoneMagic: Int
    var maskMagic: Int
    var reflectAllMagic: Int
    var dead: Bool
    var colorIndex: Int
    var team: String?
    var handReset: Bool
    var periodicLeft: Int
    var periodicTurns: Int
    var periodicCards: Int
    var tauntBy: Int?
}

struct GameSave: Codable {
    var mode: Int
    var turnIdx: Int
    var round: Int
    var turnName: String
    var pendingGas: Int
    var deck: [Card]
    var discard: [Card]
    var players: [SavedPlayer]
    var log: [String]
    var savedAt: Double
}

extension GameEngine {
    static let saveKey = "wz_resume_v1"

    static var savedGame: GameSave? {
        guard let d = UserDefaults.standard.data(forKey: saveKey) else { return nil }
        return try? JSONDecoder().decode(GameSave.self, from: d)
    }

    static var hasSave: Bool { savedGame != nil }

    static func clearSave() {
        UserDefaults.standard.removeObject(forKey: saveKey)
    }

    func autoSave() {
        // 训练场、联机对局不存残局（对齐安卓 persistResume）；已结算的局清掉旧档
        if gameOver || training || !remoteSeats.isEmpty {
            GameEngine.clearSave()
            return
        }
        let s = makeSave()
        if let d = try? JSONEncoder().encode(s) {
            UserDefaults.standard.set(d, forKey: GameEngine.saveKey)
        }
    }

    func makeSave() -> GameSave {
        var ps: [SavedPlayer] = []
        for p in players {
            ps.append(SavedPlayer(name: p.name, isAI: p.isAI, hp: p.hp, maxHp: p.maxHp,
                                  hand: p.hand, equips: p.equips, bonusDmg: p.bonusDmg,
                                  dmgMul: p.dmgMul, permPhysBlock: p.permPhysBlock, ammo: p.ammo,
                                  extraPlays: p.extraPlays, extraPlaysNext: p.extraPlaysNext, controlled: p.controlled, ctrlTurns: p.ctrlTurns,
                                  virus: p.virus, dot: p.dot, dotVal: p.dotVal, deathsave: p.deathsave,
                                  ondraw: p.ondraw, sleep: p.sleep, immuneControl: p.immuneControl, immuneCtrlTurns: p.immuneCtrlTurns,
                                  roundInvincible: p.roundInvincible, reviveOnce: p.reviveOnce,
                                  reflectOnce: p.reflectOnce, immunoMagic: p.immunoMagic,
                                  headphoneMagic: p.headphoneMagic, maskMagic: p.maskMagic,
                                  reflectAllMagic: p.reflectAllMagic, dead: p.dead,
                                  colorIndex: p.colorIndex, team: p.team, handReset: p.handReset,
                                  periodicLeft: p.periodicLeft, periodicTurns: p.periodicTurns,
                                  periodicCards: p.periodicCards, tauntBy: p.tauntBy))
        }
        return GameSave(mode: mode.rawValue, turnIdx: turnIdx, round: roundNo, turnName: turnPlayerName,
                        pendingGas: pendingGas, deck: deck, discard: discard, players: ps,
                        log: logLines, savedAt: Date().timeIntervalSince1970)
    }

    func applySave(_ s: GameSave) {
        deck = s.deck
        discard = s.discard
        turnIdx = min(max(0, s.turnIdx), max(0, s.players.count - 1))
        roundNo = s.round
        turnPlayerName = s.turnName
        pendingGas = s.pendingGas
        logLines = s.log
        gameOver = false
        winnerName = nil
        for (i, sp) in s.players.enumerated() where i < players.count {
            let p = players[i]
            p.name = sp.name
            p.hp = sp.hp
            p.maxHp = sp.maxHp
            p.hand = sp.hand
            p.equips = sp.equips
            p.bonusDmg = sp.bonusDmg
            p.dmgMul = sp.dmgMul
            p.permPhysBlock = sp.permPhysBlock
            p.ammo = sp.ammo
            p.extraPlays = sp.extraPlays
            p.extraPlaysNext = sp.extraPlaysNext ?? 0
            p.controlled = sp.controlled
            p.ctrlTurns = sp.ctrlTurns
            p.virus = sp.virus
            p.dot = sp.dot
            p.dotVal = sp.dotVal
            p.deathsave = sp.deathsave
            p.ondraw = sp.ondraw
            p.sleep = sp.sleep
            p.immuneCtrlTurns = sp.immuneCtrlTurns
            p.roundInvincible = sp.roundInvincible
            p.reviveOnce = sp.reviveOnce
            p.reflectOnce = sp.reflectOnce
            p.immunoMagic = sp.immunoMagic
            p.headphoneMagic = sp.headphoneMagic
            p.maskMagic = sp.maskMagic
            p.reflectAllMagic = sp.reflectAllMagic
            p.dead = sp.dead
            p.colorIndex = sp.colorIndex
            p.team = sp.team
            p.immuneControl = sp.immuneControl
            p.handReset = sp.handReset
            p.periodicLeft = sp.periodicLeft
            p.periodicTurns = sp.periodicTurns
            p.periodicCards = sp.periodicCards
            p.tauntBy = sp.tauntBy
        }
        log("上次的残局接上了（第 \(roundNo) 轮）")
        resumeTurn()
    }
}
