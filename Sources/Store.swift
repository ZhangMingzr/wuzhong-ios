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

    // 价格：按星级定，红星不卖也不买
    func price(_ card: Card) -> Int {
        switch card.starCount {
        case 1: return 60
        case 2: return 150
        case 3: return 320
        case 4: return 700
        default: return 1500
        }
    }

    func sellPrice(_ card: Card) -> Int { max(10, price(card) / 2) }

    var isSellable: (Card) -> Bool {
        { c in c.redStar != true }
    }
}

// MARK: - 市场 / 仓库

struct BagItem: Identifiable {
    var card: Card
    var count: Int
    var id: String { card.id }
}

struct MarketView: View {
    @ObservedObject var store = CardStore.shared
    @ObservedObject var account = AccountStore.shared

    @State private var tab = 0
    @State private var keyword = ""
    @State private var filter = "全部"
    @State private var toast = ""

    private let filters = ["全部", "1星", "2星", "3星", "4星", "5星", "未拥有", "≤20", "21-40", "40+"]
    private let columns = [GridItem(.adaptive(minimum: 96), spacing: 10)]

    private var marketList: [Card] {
        var arr = CardDB.all.filter { $0.redStar != true && $0.virtual != true }
        if filter == "未拥有" {
            arr = arr.filter { store.count(of: $0.id) == 0 }
        } else if filter.hasSuffix("星"), let n = Int(filter.prefix(1)) {
            arr = arr.filter { $0.starCount == n }
        } else if filter == "≤20" {
            arr = arr.filter { store.price($0) <= 20 }
        } else if filter == "21-40" {
            arr = arr.filter { store.price($0) > 20 && store.price($0) <= 40 }
        } else if filter == "40+" {
            arr = arr.filter { store.price($0) > 40 }
        }
        let k = keyword.trimmingCharacters(in: .whitespaces)
        if !k.isEmpty { arr = arr.filter { $0.searchKey.contains(k.lowercased()) } }
        return arr
    }

    private var bagList: [BagItem] {
        store.owned.compactMap { o in
            if let c = CardDB.card(o.id) { return BagItem(card: c, count: o.count) }
            return nil
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                tabButton("市场", 0)
                tabButton("仓库", 1)
                Spacer()
                Text("五中币 \(account.current.coins)")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Ink.gold)
            }
            .padding(.horizontal, 16)

            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundColor(Ink.dim)
                    TextField("搜牌名", text: $keyword)
                        .textFieldStyle(PlainTextFieldStyle())
                        .foregroundColor(Ink.paper)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2))
                .frame(width: 220)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(filters, id: \.self) { f in
                            if tab == 0 || f == "全部" || f.hasSuffix("星") || f == "≤20" || f == "21-40" || f == "40+" {
                                Button {
                                    filter = f
                                } label: {
                                    Text(f)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(filter == f ? Ink.bg : Ink.paper)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Capsule().fill(filter == f ? Ink.gold : Color.white.opacity(0.07)))
                                }
                            }
                        }
                    }
                }
                Spacer()
                if !toast.isEmpty {
                    Text(toast).font(.system(size: 11)).foregroundColor(Ink.green)
                }
            }
            .padding(.horizontal, 16)

            ScrollView {
                LazyVGrid(columns: columns, spacing: 10) {
                    if tab == 0 {
                        ForEach(marketList) { c in
                            marketCell(c)
                        }
                    } else {
                        ForEach(bagList) { item in
                            bagCell(item.card, item.count)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
        }
        .padding(.top, 8)
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle(tab == 0 ? "市场" : "仓库")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { store.reload() }
    }

    private func tabButton(_ t: String, _ i: Int) -> some View {
        Button { tab = i } label: {
            Text(t)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(tab == i ? Ink.bg : Ink.paper)
                .padding(.horizontal, 16)
                .padding(.vertical, 7)
                .background(Capsule().fill(tab == i ? Ink.gold : Color.white.opacity(0.06)))
        }
    }

    private func marketCell(_ c: Card) -> some View {
        let price = store.price(c)
        let owns = store.count(of: c.id)
        let canBuy = account.current.coins >= price
        return VStack(spacing: 3) {
            CardFace(card: c, width: 86)
            Text(c.name).font(.system(size: 11, weight: .semibold)).foregroundColor(Ink.paper).lineLimit(1)
            HStack(spacing: 4) {
                Text("\(price)").font(.system(size: 11, weight: .bold)).foregroundColor(Ink.gold)
                if owns > 0 {
                    Text("已\(owns)").font(.system(size: 9)).foregroundColor(Ink.dim)
                }
            }
            Button {
                buy(c, price)
            } label: {
                Text(canBuy ? "买入" : "币不够")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(canBuy ? Ink.bg : Ink.dim)
                    .frame(maxWidth: .infinity)
                    .frame(height: 24)
                    .background(RoundedRectangle(cornerRadius: 5).fill(canBuy ? Ink.gold : Color.white.opacity(0.07)))
            }
            .disabled(!canBuy)
        }
        .padding(5)
        .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2.opacity(0.7)))
    }

    private func bagCell(_ c: Card, _ n: Int) -> some View {
        let price = store.sellPrice(c)
        return VStack(spacing: 3) {
            CardFace(card: c, width: 86)
            Text(c.name).font(.system(size: 11, weight: .semibold)).foregroundColor(Ink.paper).lineLimit(1)
            Text("持有 \(n)").font(.system(size: 10)).foregroundColor(Ink.dim)
            Button {
                sell(c, price)
            } label: {
                Text("卖出 \(price)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(Ink.bg)
                    .frame(maxWidth: .infinity)
                    .frame(height: 24)
                    .background(RoundedRectangle(cornerRadius: 5).fill(Ink.green))
            }
        }
        .padding(5)
        .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2.opacity(0.7)))
    }

    private func buy(_ c: Card, _ price: Int) {
        guard account.current.coins >= price else { return }
        account.addCoins(-price)
        store.add(c.id, 1)
        toast = "买入【\(c.name)】"
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { toast = "" }
    }

    private func sell(_ c: Card, _ price: Int) {
        guard c.redStar != true else { toast = "红星牌不能卖"; return }
        if store.remove(c.id, 1) {
            account.addCoins(price)
            toast = "卖出【\(c.name)】"
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { toast = "" }
        }
    }
}
