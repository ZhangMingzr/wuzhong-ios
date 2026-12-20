import Foundation

// 一条技能描述。牌库里有 274 张牌，字段全部按可选处理，缺字段不会让整库解不出来。
struct Skill: Codable, Identifiable {
    var type: String?
    var val: Int?
    var ele: String?
    var text: String?
    var defMode: String?
    var multiHit: Int?
    var sweepCount: Int?
    var stealCount: Int?

    var id: String { (type ?? "") + "|" + (text ?? "") }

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
}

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

    var tags: [String] {
        var t: [String] = []
        if qinOnly == true { t.append("大秦") }
        if sgOnly == true { t.append("三国") }
        if redStar == true { t.append("红星") }
        if ranged == true { t.append("远程") }
        return t
    }

    var searchKey: String {
        (name + " " + id).lowercased()
    }
}

enum CardDB {
    static let all: [Card] = CardDB.load()

    private static func load() -> [Card] {
        guard let url = Bundle.main.url(forResource: "cards", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        if let list = try? JSONDecoder().decode([Card].self, from: data) { return list }
        return []
    }

    // 安卓资源名与牌 id 不一致的两张，单独映射
    static let aliases: [String: String] = [
        "502jiaoshui": "n502jiaoshui",
        "naichabing": "mixuebingbingnaicha"
    ]

    static func assetName(_ id: String) -> String {
        aliases[id] ?? id
    }

    static var count: Int { all.count }
}
