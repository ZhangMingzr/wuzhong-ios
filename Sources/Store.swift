import SwiftUI

// MARK: - 牌库库存（照安卓市场 / 仓库：五中币买牌，买到的牌进仓库）

struct OwnedCard: Codable, Identifiable {
    var id: String
    var count: Int
}

final class CardStore: ObservableObject {
    static let shared = CardStore()

    @Published var owned: [OwnedCard] = [] { didSet { save() } }
    @Published var qinOwned: [OwnedCard] = [] { didSet { saveQin() } }

    private var accountId: String = ""
    private var key: String { "wz_bag_\(accountId)" }
    private var qinKey: String { "wz_bag_qin_\(accountId)" }

    init() { reload() }

    func reload() {
        accountId = AccountStore.shared.current.id
        if let data = UserDefaults.standard.data(forKey: key),
           let list = try? JSONDecoder().decode([OwnedCard].self, from: data) {
            owned = list
        } else {
            owned = []
        }
        if let data = UserDefaults.standard.data(forKey: qinKey),
           let list = try? JSONDecoder().decode([OwnedCard].self, from: data) {
            qinOwned = list
        } else {
            qinOwned = []
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(owned) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func saveQin() {
        if let data = try? JSONEncoder().encode(qinOwned) {
            UserDefaults.standard.set(data, forKey: qinKey)
        }
    }

    // 大秦专属仓库（照安卓：大秦赢的牌单独存，普通仓库取不了）
    func qinCount(of id: String) -> Int { qinOwned.first { $0.id == id }?.count ?? 0 }

    func addQin(_ id: String, _ n: Int = 1) {
        if let i = qinOwned.firstIndex(where: { $0.id == id }) {
            qinOwned[i].count += n
        } else {
            qinOwned.append(OwnedCard(id: id, count: n))
        }
    }

    @discardableResult
    func removeQin(_ id: String, _ n: Int = 1) -> Bool {
        guard let i = qinOwned.firstIndex(where: { $0.id == id }), qinOwned[i].count >= n else { return false }
        qinOwned[i].count -= n
        if qinOwned[i].count <= 0 { qinOwned.remove(at: i) }
        return true
    }

    func count(of id: String) -> Int {
        owned.first { $0.id == id }?.count ?? 0
    }

    func add(_ id: String, _ n: Int = 1) {
        if let i = owned.firstIndex(where: { $0.id == id }) {
            owned[i].count += n
        } else {
            owned.append(OwnedCard(id: id, count: n))
        }
    }

    @discardableResult
    func remove(_ id: String, _ n: Int = 1) -> Bool {
        guard let i = owned.firstIndex(where: { $0.id == id }), owned[i].count >= n else { return false }
        owned[i].count -= n
        if owned[i].count <= 0 { owned.remove(at: i) }
        return true
    }

    // 市场价：照安卓 Store.marketPrice —— 自定义牌 星级×10；红星一颗星 150；其余 星级×10
    func price(_ card: Card) -> Int {
        if card.custom == true { return max(0, card.stars ?? 0) * 10 }
        if card.redStar == true { return max(1, card.stars ?? 1) * 150 }
        return max(0, card.stars ?? 1) * 10
    }

    // 出售价：照安卓 Store.sellPrice —— 自定义牌按定价一半；技能固定售价优先；红星折 5；其余 星级×10-5（0 星为 0）
    func sellPrice(_ card: Card) -> Int {
        if card.custom == true { return max(0, (max(0, card.stars ?? 0) * 10) / 2) }
        if let fixed = card.skillList.first(where: { $0.sell != nil && $0.sell! > 0 })?.sell {
            return fixed
        }
        if card.redStar == true { return max(1, (card.stars ?? 1) * 150 - 5) }
        if (card.stars ?? 1) <= 0 { return 0 }
        return max(1, (card.stars ?? 1) * 10 - 5)
    }

    // 只能拿团刊换、五中币买不到的牌（超级棉手套）：换一张要几个团刊，不是这类返回 0
    func tradeInNeed(_ card: Card) -> Int {
        card.id == "chaojimianshoutao" ? 1 : 0
    }

    // 仓库里现有的兑换物（团刊）张数
    func tradeInHave(_ card: Card) -> Int {
        tradeInNeed(card) > 0 ? count(of: "tuankan") : 0
    }

    var isSellable: (Card) -> Bool {
        { c in c.redStar != true }
    }
}

// MARK: - 市场 / 仓库（照安卓 MarketActivity：三栏交易行，配色 0xFF0A0D14 / 0xFF121822 / 0xFF1A2130 / 0xFFF07A18 / 0xFFF5C065）

enum MarketCat {
    static let hidden = ["xueqiu", "xuekuai", "bingliuzi", "jiangzhuang", "tuankan"]
    static let prevIds = ["xieshuazi", "mabu", "shiyiyangdemabu", "shuipen", "matong", "yizi"]
    static let newIds = [
        "qingtongjue", "quqibaobaolong2", "xianka", "xueshenghui", "simujieding",
        "guangbokongzhiqi", "shiyiyangdeshanzi", "mingzigaizhang", "shubao", "xiaojingyushuaipao",
        "luntai", "xiaochao", "zhuangxuedemiantao", "diaogouchi", "zhengguan", "bandeng",
        "miehuoqi", "qixiaoxiaoqi", "shiyiyangdecilei", "jingyinerjipro", "xianglongzhapian",
        "paizhuozi", "sibangxiechoushui", "men", "jiaodai", "shanzipro", "liuzhongzhanqi",
        "shengqidejingboyu", "tieshixinqiu", "tianruidemaozi", "xiangpao", "chengnanlaohu",
        "huangjinzhujieshe", "chaojizhifeiji", "zhifeiji", "fenkeng", "mixuebingbingnaicha",
        "tangzhi", "luzhang", "zuhefangbaodun", "shiyiyangdepaocaoyinyue", "chaojimianshoutao",
        "cileipro", "shouji", "fangzhajinyuapp", "wawayu", "meidianzhongbiao", "wawayu2",
        "tuolaji", "qiche", "chaojixiaosuda", "diansanlun", "sanzhuangxiaosuda"
    ]
    static let cats = ["全部", "攻击", "防御", "功能", "新上架", "MOD"]
    static let stars = ["全", "1★", "2★", "3★", "4★", "5★"]
    static let bands = ["不限价", "≤20", "21-40", "40+"]
    static let sorts = ["综合", "价格↑", "价格↓", "星级"]

    static func isNew(_ id: String) -> Bool { newIds.contains(id) || prevIds.contains(id) }
    static func marketVisible(_ c: Card) -> Bool {
        c.virtual != true && c.qinOnly != true && c.sgOnly != true && !hidden.contains(c.id)
    }
}

struct MColor {
    static let bg = Color(red: 0.039, green: 0.051, blue: 0.078)
    static let panel = Color(red: 0.071, green: 0.094, blue: 0.133)
    static let panel2 = Color(red: 0.102, green: 0.129, blue: 0.188)
    static let stroke = Color.white.opacity(0.15)
    static let orange = Color(red: 0.941, green: 0.478, blue: 0.094)
    static let gold = Color(red: 0.961, green: 0.753, blue: 0.396)
    static let text = Color(red: 0.918, green: 0.941, blue: 0.980)
    static let dim = Color(red: 0.541, green: 0.576, blue: 0.651)
    static let green = Color(red: 0.482, green: 0.847, blue: 0.561)
    static let sellBtn = Color(red: 0.184, green: 0.639, blue: 0.353)
    static let redBadge = Color(red: 0.914, green: 0.271, blue: 0.376)
}

struct MarketView: View {
    @ObservedObject var store = CardStore.shared
    @ObservedObject var account = AccountStore.shared
    @Environment(\.presentationMode) var presentation

    @State private var tab = 0            // 0 买牌 / 1 卖牌 / 2 仓库
    @State private var cat = 0
    @State private var starFilter = 0
    @State private var band = 0
    @State private var sortMode = 0
    @State private var kw = ""
    @State private var selId: String? = nil
    @State private var qinWare = false
    @State private var qty = 1
    @State private var toastText = ""
    @State private var showBatch = false
    @State private var batchSel: Set<String> = []
    @AppStorage("wz_daily_date") private var dailyDate = ""

    private var shopAll: [Card] {
        let vis = CardDB.all.filter { MarketCat.marketVisible($0) }
        var out: [Card] = []
        for id in MarketCat.newIds { if let c = CardDB.card(id), MarketCat.marketVisible(c) { out.append(c) } }
        for id in MarketCat.prevIds { if let c = CardDB.card(id), MarketCat.marketVisible(c) { out.append(c) } }
        for c in vis where !MarketCat.isNew(c.id) { out.append(c) }
        for c in CardDB.custom where MarketCat.marketVisible(c) { out.append(c) }
        return out
    }

    private var whCounts: [String: Int] {
        let src = qinWare ? store.qinOwned : store.owned
        var m: [String: Int] = [:]
        for o in src { m[o.id] = o.count }
        return m
    }

    private var baseList: [Card] {
        if tab == 0 { return shopAll }
        let src = qinWare ? store.qinOwned : store.owned
        return src.compactMap { CardDB.card($0.id) }
    }

    private func inCat(_ c: Card, _ idx: Int) -> Bool {
        switch idx {
        case 1: return c.hasAttack
        case 2: return c.isDefOnly
        case 3: return !c.hasAttack && !c.isDefOnly
        case 4: return MarketCat.isNew(c.id)
        case 5: return c.custom == true
        default: return true
        }
    }

    private func priceOf(_ c: Card) -> Int { tab == 0 ? store.price(c) : store.sellPrice(c) }

    private var viewList: [Card] {
        var arr = baseList.filter { inCat($0, cat) }
        if starFilter != 0 { arr = arr.filter { ($0.stars ?? 1) == starFilter } }
        if band == 1 { arr = arr.filter { priceOf($0) <= 20 } }
        else if band == 2 { arr = arr.filter { priceOf($0) > 20 && priceOf($0) <= 40 } }
        else if band == 3 { arr = arr.filter { priceOf($0) > 40 } }
        let k = kw.trimmingCharacters(in: .whitespaces).lowercased()
        if !k.isEmpty { arr = arr.filter { $0.name.lowercased().contains(k) } }
        switch sortMode {
        case 3: arr.sort { ($0.stars ?? 1) > ($1.stars ?? 1) }
        case 1: arr.sort { priceOf($0) < priceOf($1) }
        case 2: arr.sort { priceOf($0) > priceOf($1) }
        default: break
        }
        return arr
    }

    private var selected: Card? { selId.flatMap { CardDB.card($0) } }

    private func catCount(_ idx: Int) -> Int { baseList.filter { inCat($0, idx) }.count }

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                topBar
                HStack(spacing: 8) {
                    leftRail
                    centerPanel
                    rightPanel
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
            }
            if showBatch { batchSheet }
            if !toastText.isEmpty {
                Text(toastText).font(.system(size: 11, weight: .semibold)).foregroundColor(.white)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.82)))
                    .padding(.bottom, 18)
            }
        }
        .background(MColor.bg.edgesIgnoringSafeArea(.all))
        .navigationBarHidden(true)
        .onAppear { store.reload() }
    }

    // MARK: 顶栏

    private var topBar: some View {
        HStack(spacing: 10) {
            Button { presentation.wrappedValue.dismiss() } label: {
                Text("‹").font(.system(size: 24, weight: .bold)).foregroundColor(MColor.text)
                    .frame(width: 30, height: 34)
            }
            .buttonStyle(PlainButtonStyle())

            VStack(alignment: .leading, spacing: 1) {
                Text("市场").font(.system(size: 17, weight: .heavy)).foregroundColor(MColor.text)
                Text("交易行 · 挂单买牌").font(.system(size: 8)).foregroundColor(MColor.dim)
            }

            Spacer()

            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { i in
                    let t = ["买牌", "卖牌", "仓库"][i]
                    Button { tab = i; selId = nil; qty = 1 } label: {
                        Text(t).font(.system(size: 11, weight: .bold)).foregroundColor(tab == i ? Color(red: 0.141, green: 0.063, blue: 0) : MColor.text)
                            .frame(width: 50, height: 27)
                            .background(RoundedRectangle(cornerRadius: 7)
                                .fill(tab == i ? MColor.orange : MColor.panel2)
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(tab == i ? Color(red: 1, green: 0.769, blue: 0.541) : MColor.stroke, lineWidth: 1)))
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }

            Spacer()

            Button { claimDaily() } label: {
                Text(dailyClaimed ? "已领取" : "每日礼包")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(dailyClaimed ? MColor.dim : Color(red: 0.749, green: 0.937, blue: 0.824))
                    .frame(width: 62, height: 27)
                    .background(RoundedRectangle(cornerRadius: 7)
                        .fill(dailyClaimed ? MColor.panel2 : Color(red: 0.216, green: 0.769, blue: 0.420).opacity(0.10)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(dailyClaimed ? MColor.stroke : Color(red: 0.216, green: 0.769, blue: 0.420).opacity(0.4), lineWidth: 1))
            }
            .buttonStyle(PlainButtonStyle())
            .disabled(dailyClaimed)

            HStack(spacing: 6) {
                Text("◈").font(.system(size: 11, weight: .bold)).foregroundColor(MColor.gold)
                Text("五中币 \(account.current.coins)").font(.system(size: 11, weight: .bold)).foregroundColor(MColor.gold)
            }
            .padding(.horizontal, 9).padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color(red: 0.102, green: 0.129, blue: 0.188).opacity(0.9)))
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
    }

    // MARK: 左栏（仓库 / 分类 / 星级 / 价格）

    private var leftRail: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 2) {
                if tab != 0 {
                    railHeader("仓库")
                    HStack(spacing: 4) {
                        ForEach([("普通", false), ("大秦", true)], id: \.1) { item in
                            chip(item.0, on: qinWare == item.1) { qinWare = item.1; selId = nil; qty = 1 }
                        }
                    }
                }
                railHeader("分类")
                ForEach(0..<MarketCat.cats.count, id: \.self) { i in
                    railRow(MarketCat.cats[i], count: catCount(i), on: cat == i) { cat = i; selId = nil }
                }
                railHeader("星级")
                HStack(spacing: 3) {
                    ForEach(0..<MarketCat.stars.count, id: \.self) { i in
                        chip(MarketCat.stars[i], on: starFilter == i) { starFilter = i; selId = nil }
                    }
                }
                railHeader("价格")
                HStack(spacing: 4) {
                    ForEach(0..<MarketCat.bands.count, id: \.self) { i in
                        chip(MarketCat.bands[i], on: band == i) { band = i; selId = nil }
                    }
                }
                if tab == 1 {
                    Button { openBatch() } label: {
                        Text("批量转卖").font(.system(size: 10, weight: .bold)).foregroundColor(Color(red: 0.80, green: 0.93, blue: 0.85))
                            .frame(maxWidth: .infinity, minHeight: 28, maxHeight: 28)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color(red: 0.184, green: 0.639, blue: 0.353).opacity(0.18))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(red: 0.184, green: 0.639, blue: 0.353).opacity(0.5), lineWidth: 1)))
                    }
                    .buttonStyle(PlainButtonStyle())
                    .padding(.top, 10)
                }
            }
            .padding(8)
        }
        .frame(width: 126)
        .background(RoundedRectangle(cornerRadius: 10).fill(MColor.panel).overlay(RoundedRectangle(cornerRadius: 10).stroke(MColor.stroke, lineWidth: 1)))
    }

    private func railHeader(_ t: String) -> some View {
        Text(t).font(.system(size: 9)).foregroundColor(MColor.dim)
            .padding(.horizontal, 2).padding(.top, 8).padding(.bottom, 3)
    }

    private func railRow(_ label: String, count: Int, on: Bool, _ click: @escaping () -> Void) -> some View {
        Button(action: click) {
            HStack(spacing: 4) {
                Text(label).font(.system(size: 11)).foregroundColor(on ? Color(red: 1, green: 0.941, blue: 0.718) : MColor.text)
                Spacer()
                Text("\(count)").font(.system(size: 9)).foregroundColor(on ? MColor.gold : MColor.dim)
            }
            .padding(.horizontal, 7).frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 6).fill(on ? MColor.orange.opacity(0.20) : Color.clear)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(on ? MColor.orange : Color.clear, lineWidth: 1)))
        }
        .buttonStyle(PlainButtonStyle())
        .padding(.bottom, 3)
    }

    private func chip(_ label: String, on: Bool, _ click: @escaping () -> Void) -> some View {
        Button(action: click) {
            Text(label).font(.system(size: 9, weight: on ? .bold : .regular)).foregroundColor(on ? Color(red: 0.141, green: 0.063, blue: 0) : MColor.text)
                .frame(maxWidth: .infinity, minHeight: 24, maxHeight: 24)
                .background(RoundedRectangle(cornerRadius: 5)
                    .fill(on ? MColor.orange : MColor.panel2)
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(on ? Color(red: 1, green: 0.769, blue: 0.541) : MColor.stroke, lineWidth: 1)))
        }
        .buttonStyle(PlainButtonStyle())
    }

    // MARK: 中栏（排序 + 搜索 + 网格）

    private var centerPanel: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(0..<MarketCat.sorts.count, id: \.self) { i in
                    Button { sortMode = i } label: {
                        Text(MarketCat.sorts[i]).font(.system(size: 9, weight: sortMode == i ? .bold : .regular))
                            .foregroundColor(sortMode == i ? MColor.gold : MColor.text)
                            .padding(.horizontal, 6).padding(.vertical, 3)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").font(.system(size: 10)).foregroundColor(MColor.dim)
                    TextField("搜索牌名", text: $kw)
                        .textFieldStyle(PlainTextFieldStyle())
                        .font(.system(size: 10)).foregroundColor(MColor.text)
                }
                .padding(.horizontal, 8).frame(height: 26)
                .background(RoundedRectangle(cornerRadius: 6).fill(MColor.panel2).overlay(RoundedRectangle(cornerRadius: 6).stroke(MColor.stroke, lineWidth: 1)))
            }
            ScrollView(.vertical, showsIndicators: false) {
                FlowGrid13(cells: viewList.map { c in
                    AnyView(Button { selId = c.id; qty = 1 } label: { marketCell(c) }
                        .buttonStyle(PlainButtonStyle()))
                }, cols: 4, spacing: 8)
                .padding(.horizontal, 2).padding(.top, 6)
            }
            Text("共 \(viewList.count) 张 · 点牌看右侧详情")
                .font(.system(size: 8.5)).foregroundColor(MColor.dim)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 10).fill(MColor.panel).overlay(RoundedRectangle(cornerRadius: 10).stroke(MColor.stroke, lineWidth: 1)))
    }

    private func marketCell(_ c: Card) -> some View {
        let on = selId == c.id
        let cnt = whCounts[c.id] ?? 0
        let soldOut = tab != 0 && cnt == 0
        let need = store.tradeInNeed(c)
        let prText: String = soldOut ? "已卖空"
            : need > 0 ? "团刊×\(need)"
            : "\(priceOf(c)) 币"
        let prColor: Color = soldOut ? Color(red: 0.424, green: 0.463, blue: 0.525)
            : tab == 0 ? (need > 0 ? Color(red: 0.624, green: 0.816, blue: 0.941) : MColor.gold) : MColor.green
        return VStack(spacing: 3) {
            ZStack(alignment: .topTrailing) {
                CardFace(card: c, width: 52)
                if tab == 0 && MarketCat.isNew(c.id) {
                    Text("新").font(.system(size: 8, weight: .bold)).foregroundColor(.white)
                        .padding(.horizontal, 3).padding(.vertical, 0)
                        .background(MColor.redBadge)
                }
            }
            ZStack(alignment: .bottomTrailing) {
                Text(c.name).font(.system(size: 9)).foregroundColor(MColor.text).lineLimit(1)
                if tab != 0 && cnt > 1 {
                    Text("×\(cnt)").font(.system(size: 8, weight: .bold)).foregroundColor(.white)
                        .padding(.horizontal, 3).padding(.vertical, 0)
                        .background(Color.black.opacity(0.8))
                }
            }
            Text(prText).font(.system(size: 9, weight: .bold)).foregroundColor(prColor)
        }
        .padding(2)
        .frame(height: 104)
        .opacity(soldOut ? 0.38 : 1)
        .background(RoundedRectangle(cornerRadius: 7)
            .fill(on ? MColor.orange.opacity(0.20) : Color.white.opacity(0.08))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(on ? MColor.orange : Color.white.opacity(0.10), lineWidth: on ? 1.5 : 1)))
    }

    // MARK: 右栏（详情 / 数量 / 买卖）

    private var rightPanel: some View {
        ScrollView(.vertical, showsIndicators: false) {
            if let c = selected { detail(c) } else {
                Text(tab == 2 ? (qinWare ? "大秦仓库里还没有牌\n大秦模式胜利后带回的牌会存在这里"
                                        : "普通仓库里还没有牌\n打完对局或买牌后会出现")
                              : "点中间的牌\n查看价格和效果")
                    .font(.system(size: 11)).foregroundColor(MColor.dim)
                    .multilineTextAlignment(.center)
                    .padding(.top, 60)
            }
        }
        .frame(width: 196)
        .padding(9)
        .background(RoundedRectangle(cornerRadius: 10).fill(MColor.panel).overlay(RoundedRectangle(cornerRadius: 10).stroke(MColor.stroke, lineWidth: 1)))
    }

    private func detail(_ c: Card) -> some View {
        let unit = tab == 0 ? store.price(c) : store.sellPrice(c)
        let need = store.tradeInNeed(c)
        let have = whCounts[c.id] ?? 0
        let sumText = need > 0 && tab == 0 ? "\(need * qty) 张团刊" : "\(unit * qty) 五中币"
        return VStack(alignment: .leading, spacing: 0) {
            ZStack {
                CardFace(card: c, width: 96)
            }
            .frame(height: 150)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color(red: 0.039, green: 0.055, blue: 0.082)).overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.12), lineWidth: 1)))

            Text(c.name).font(.system(size: 14, weight: .heavy)).foregroundColor(MColor.text).padding(.top, 8)
            Text(String(repeating: "★", count: max(0, c.stars ?? 1))).font(.system(size: 10)).foregroundColor(MColor.gold)

            HStack(spacing: 5) {
                tagChip(c.typeName, bg: Color(red: 0.941, green: 0.478, blue: 0.094).opacity(0.20), stroke: Color(red: 1, green: 0.769, blue: 0.541), fg: Color(red: 1, green: 0.851, blue: 0.682))
                if MarketCat.isNew(c.id) {
                    tagChip("新上架", bg: Color(red: 0.914, green: 0.271, blue: 0.376).opacity(0.20), stroke: Color(red: 0.914, green: 0.271, blue: 0.376).opacity(0.6), fg: Color(red: 1, green: 0.624, blue: 0.682))
                }
            }
            .padding(.top, 5)

            if !c.effectText.isEmpty {
                Text(c.effectText).font(.system(size: 10)).foregroundColor(Color(red: 0.682, green: 0.714, blue: 0.776))
                    .lineSpacing(3).padding(.top, 8)
            }

            Rectangle().fill(Color.white.opacity(0.10)).frame(height: 1).padding(.top, 8)

            qtyRow(unit: unit, tradeIn: need > 0 && tab == 0, verb: tab == 0 ? "购买" : "出售", sumText: sumText)

            if tab == 0 {
                if need > 0 {
                    let tkHave = store.tradeInHave(c)
                    kv("单价", "五中币买不到", MColor.dim)
                    kv("兑换价", "\(need) 张团刊", Color(red: 0.624, green: 0.816, blue: 0.941))
                    kv("已拥有", "\(have) 张", MColor.dim)
                    kv("仓库团刊", "\(tkHave) 张", tkHave >= need ? MColor.text : Color(red: 0.914, green: 0.522, blue: 0.478))
                    kvRow("合计", sumText, Color(red: 0.624, green: 0.816, blue: 0.941))
                } else {
                    kv("单价", "\(unit) 五中币", MColor.gold)
                    kv("在售", "充足", MColor.text)
                    kv("已拥有", "\(have) 张", MColor.dim)
                    kvRow("合计", sumText, MColor.gold)
                }
            } else if tab == 1 {
                kv("出售单价", "\(unit) 五中币", MColor.green)
                kv("仓库持有", "\(have) 张", MColor.text)
                kvRow("合计", sumText, MColor.green)
            } else {
                Text("仓库模式仅查看，切到「卖牌」可以出手").font(.system(size: 9)).foregroundColor(MColor.dim).padding(.top, 10)
            }

            actionButton(c, unit: unit, tradeIn: need > 0 && tab == 0)
        }
    }

    private func tagChip(_ t: String, bg: Color, stroke: Color, fg: Color) -> some View {
        Text(t).font(.system(size: 9, weight: .bold)).foregroundColor(fg)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 5).fill(bg).overlay(RoundedRectangle(cornerRadius: 5).stroke(stroke, lineWidth: 1)))
    }

    private func kv(_ k: String, _ v: String, _ vColor: Color) -> some View {
        HStack {
            Text(k).font(.system(size: 9.5)).foregroundColor(MColor.dim)
            Spacer()
            Text(v).font(.system(size: 9.5, weight: .semibold)).foregroundColor(vColor)
        }
        .padding(.top, 4)
    }

    private func kvRow(_ k: String, _ v: String, _ vColor: Color) -> some View {
        HStack {
            Text(k).font(.system(size: 9.5)).foregroundColor(MColor.dim)
            Spacer()
            Text(v).font(.system(size: 10, weight: .bold)).foregroundColor(vColor)
        }
        .padding(.top, 4)
    }

    private func qtyRow(unit: Int, tradeIn: Bool, verb: String, sumText: String) -> some View {
        HStack(spacing: 4) {
            Text("数量").font(.system(size: 9)).foregroundColor(MColor.dim)
            Spacer()
            Button { setQty(qty - 1) } label: {
                Text("-").font(.system(size: 12, weight: .bold)).foregroundColor(MColor.text)
                    .frame(width: 24, height: 24)
                    .background(RoundedRectangle(cornerRadius: 5).fill(MColor.panel2).overlay(RoundedRectangle(cornerRadius: 5).stroke(MColor.stroke, lineWidth: 1)))
            }
            .buttonStyle(PlainButtonStyle())
            Text("\(qty)").font(.system(size: 11)).foregroundColor(MColor.text)
                .frame(width: 44, height: 24)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color(red: 0.039, green: 0.055, blue: 0.082)).overlay(RoundedRectangle(cornerRadius: 5).stroke(MColor.stroke, lineWidth: 1)))
            Button { setQty(qty + 1) } label: {
                Text("+").font(.system(size: 12, weight: .bold)).foregroundColor(MColor.text)
                    .frame(width: 24, height: 24)
                    .background(RoundedRectangle(cornerRadius: 5).fill(MColor.panel2).overlay(RoundedRectangle(cornerRadius: 5).stroke(MColor.stroke, lineWidth: 1)))
            }
            .buttonStyle(PlainButtonStyle())
            Button { setQty(maxQty(unit: unit)) } label: {
                Text("最大").font(.system(size: 9.5, weight: .bold)).foregroundColor(Color(red: 1, green: 0.851, blue: 0.682))
                    .frame(width: 34, height: 24)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color(red: 0.941, green: 0.478, blue: 0.094).opacity(0.20)).overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(red: 1, green: 0.769, blue: 0.541), lineWidth: 1)))
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.top, 8)
    }

    private func maxQty(unit: Int) -> Int {
        var cap: Int
        if tab == 0 { cap = max(1, account.current.coins / max(1, unit)) }
        else { cap = max(1, whCounts[selected?.id ?? ""] ?? 1) }
        return min(999, cap)
    }

    private func setQty(_ q: Int) {
        guard let c = selected else { return }
        let m = maxQty(unit: tab == 0 ? store.price(c) : store.sellPrice(c))
        qty = min(max(1, q), m)
    }

    private func actionButton(_ c: Card, unit: Int, tradeIn: Bool) -> some View {
        let haveIn = store.tradeInHave(c)
        let disabled: Bool
        let label: String
        if tab == 0 {
            if tradeIn {
                disabled = haveIn < needQty(c)
                label = haveIn >= needQty(c) ? "兑换 · \(needQty(c)) 团刊" : "仓库里没有团刊"
            } else {
                disabled = account.current.coins < unit * qty
                label = "购买 · \(unit * qty) 币"
            }
        } else if tab == 1 {
            disabled = (whCounts[c.id] ?? 0) < 1
            label = "出售 · \(unit * qty) 币"
        } else {
            disabled = true
            label = "仅查看"
        }
        let buttonBg: Color
        let buttonFg: Color
        if tab == 1 {
            buttonBg = disabled ? MColor.panel2 : MColor.sellBtn
            buttonFg = .white
        } else if tradeIn {
            buttonBg = disabled ? Color(red: 0.102, green: 0.129, blue: 0.188) : Color(red: 0.184, green: 0.435, blue: 0.639)
            buttonFg = .white
        } else {
            buttonBg = disabled ? MColor.panel2 : MColor.orange
            buttonFg = Color(red: 0.133, green: 0.063, blue: 0)
        }
        return Button {
            if tab == 0 { buy(c) } else if tab == 1 { sell(c) }
        } label: {
            Text(label).font(.system(size: 12, weight: .heavy)).foregroundColor(buttonFg)
                .frame(maxWidth: .infinity).frame(height: 38)
                .background(RoundedRectangle(cornerRadius: 8).fill(buttonBg))
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(disabled)
        .padding(.top, 9)
    }

    // MARK: 交易动作

    private func buy(_ c: Card) {
        let need = store.tradeInNeed(c)
        if need > 0 {
            let needN = need * qty
            if store.tradeInHave(c) < needN { flash("仓库里没有团刊"); return }
            for _ in 0..<qty { _ = store.remove("tuankan", 1) }
            for _ in 0..<qty { store.add(c.id, 1) }
            flash("兑换 \(c.name) ×\(qty)，消耗团刊 ×\(needN)，已放入仓库")
        } else {
            let total = store.price(c) * qty
            if account.current.coins < total { flash("五中币不够，还差 \(total - account.current.coins)"); return }
            account.addCoins(-total)
            for _ in 0..<qty { store.add(c.id, 1) }
            flash("买入 \(c.name) ×\(qty)，已放入仓库")
        }
        qty = 1; selId = c.id
        showToast()
    }

    private func sell(_ c: Card) {
        let have = whCounts[c.id] ?? 0
        if have < 1 { flash("仓库里没有这张了"); return }
        let n = min(qty, have)
        let earned = store.sellPrice(c) * n
        for _ in 0..<n { _ = qinWare ? store.removeQin(c.id, 1) : store.remove(c.id, 1) }
        account.addCoins(earned)
        flash("卖掉 \(n) 张 \(c.name)，+\(earned) 五中币")
        qty = 1
        showToast()
    }

    private func needQty(_ c: Card) -> Int { store.tradeInNeed(c) * qty }

    // MARK: 批量转卖

    private var batchItems: [(id: String, name: String, n: Int, unit: Int)] {
        let src = qinWare ? store.qinOwned : store.owned
        return src.compactMap { o in
            guard let d = CardDB.card(o.id) else { return nil }
            return (o.id, d.name, o.count, store.sellPrice(d))
        }
    }

    private func openBatch() {
        let items = batchItems
        if items.isEmpty { flash("仓库是空的，没有可卖的牌"); return }
        batchSel = Set(items.map { $0.id })
        showBatch = true
    }

    private func batchToggle(_ id: String) {
        if batchSel.contains(id) { batchSel.remove(id) } else { batchSel.insert(id) }
    }

    private func batchAllToggle() {
        let allOn = batchSel.count == batchItems.count
        batchSel = allOn ? [] : Set(batchItems.map { $0.id })
    }

    private func confirmBatch() {
        var remain: [OwnedCard] = []
        var sold = 0, earned = 0
        for item in batchItems {
            if batchSel.contains(item.id) {
                sold += item.n
                earned += item.unit * item.n
            } else {
                remain.append(OwnedCard(id: item.id, count: item.n))
            }
        }
        if sold == 0 { flash("没有选中任何牌"); return }
        if qinWare { store.qinOwned = remain } else { store.owned = remain }
        account.addCoins(earned)
        flash("转卖 \(sold) 张，+\(earned) 五中币")
        showBatch = false
        selId = nil
        showToast()
    }

    private var batchSheet: some View {
        ZStack {
            Color.black.opacity(0.62).edgesIgnoringSafeArea(.all)
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("选择要转卖的牌").font(.system(size: 15, weight: .heavy)).foregroundColor(MColor.text)
                        Text("取消勾选的留在仓库").font(.system(size: 9)).foregroundColor(MColor.dim)
                    }
                    Spacer()
                    Button { showBatch = false } label: {
                        Text("✕").font(.system(size: 14, weight: .bold)).foregroundColor(MColor.dim)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                .padding(14)
                Rectangle().fill(Color.white.opacity(0.10)).frame(height: 1)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 6) {
                        ForEach(batchItems, id: \.id) { item in
                            Button { batchToggle(item.id) } label: {
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(item.name).font(.system(size: 11.5, weight: .semibold)).foregroundColor(MColor.text)
                                        Text("×\(item.n)　单价 \(item.unit) 币").font(.system(size: 9)).foregroundColor(MColor.dim)
                                    }
                                    Spacer()
                                    Text(batchSel.contains(item.id) ? "✓" : "")
                                        .font(.system(size: 13, weight: .bold)).foregroundColor(Color(red: 0.063, green: 0.094, blue: 0.125))
                                        .frame(width: 26, height: 26)
                                        .background(RoundedRectangle(cornerRadius: 7).fill(batchSel.contains(item.id) ? MColor.sellBtn : MColor.panel2)
                                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.white.opacity(0.4), lineWidth: 1)))
                                }
                                .padding(.horizontal, 13).padding(.vertical, 10)
                                .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.06)))
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    .padding(12)
                }

                HStack(spacing: 8) {
                    Button { batchAllToggle() } label: {
                        Text(batchSel.count == batchItems.count ? "全不选" : "全选")
                            .font(.system(size: 11, weight: .bold)).foregroundColor(MColor.text)
                            .frame(maxWidth: .infinity, minHeight: 40, maxHeight: 40)
                            .background(RoundedRectangle(cornerRadius: 8).fill(MColor.panel2))
                    }
                    .buttonStyle(PlainButtonStyle())
                    Button { showBatch = false } label: {
                        Text("取消").font(.system(size: 11, weight: .bold)).foregroundColor(MColor.text)
                            .frame(maxWidth: .infinity, minHeight: 40, maxHeight: 40)
                            .background(RoundedRectangle(cornerRadius: 8).fill(MColor.panel2))
                    }
                    .buttonStyle(PlainButtonStyle())
                    Button { confirmBatch() } label: {
                        Text("转卖选中").font(.system(size: 11, weight: .heavy)).foregroundColor(.white)
                            .frame(maxWidth: .infinity, minHeight: 40, maxHeight: 40)
                            .background(RoundedRectangle(cornerRadius: 8).fill(MColor.sellBtn))
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                .padding(12)
            }
            .frame(width: 460, height: 430)
            .background(RoundedRectangle(cornerRadius: 14).fill(MColor.panel))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(MColor.stroke, lineWidth: 1))
        }
    }

    private var dailyClaimed: Bool {
        dailyDate == Self.today
    }

    private static var today: String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: Date())
    }

    private func claimDaily() {
        if dailyClaimed { flash("今天已经领过啦，明天再来"); return }
        guard let c = shopAll.randomElement() else { flash("今天的礼包暂时没有可领的牌"); return }
        store.add(c.id, 1)
        dailyDate = Self.today
        flash("每日礼包：抽到「\(c.name)」，已放入仓库")
        showToast()
    }

    private func flash(_ s: String) { toastText = s; showToast() }

    private func showToast() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { toastText = "" }
    }
}
