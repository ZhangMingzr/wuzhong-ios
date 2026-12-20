import SwiftUI
import UIKit
import CryptoKit

// MARK: - 抽卡（照安卓：每打完一局攒 1 次，训练场不算，抽到的牌进仓库）

final class DrawStore: ObservableObject {
    static let shared = DrawStore()

    @Published var tickets: Int = 0 { didSet { UserDefaults.standard.set(tickets, forKey: key) } }

    private var key: String { "wz_draw_\(AccountStore.shared.current.id)" }

    init() { tickets = UserDefaults.standard.integer(forKey: key) }

    func reload() { tickets = UserDefaults.standard.integer(forKey: key) }

    func earn(_ n: Int = 1) { tickets += n }

    /// 照安卓 Store.randomDrawCard：每张牌按权重抽（红星 1、4★以上 3、其它 16）
    func drawOne() -> Card? {
        let pool = CardDB.pool.filter { $0.qinOnly != true && $0.sgOnly != true }
        var weights: [(Card, Int)] = []
        var total = 0
        for d in pool {
            let w = d.redStar == true ? 1 : (d.starCount >= 4 ? 3 : 16)
            weights.append((d, w))
            total += w
        }
        guard total > 0 else { return nil }
        var r = Int.random(in: 0..<total)
        for (c, w) in weights {
            r -= w
            if r < 0 { return c }
        }
        return pool.last
    }

    /// 抽一次（单抽），进仓库、写记录
    func draw() -> Card? {
        guard tickets > 0, let c = drawOne() else { return nil }
        tickets -= 1
        commit([c])
        return c
    }

    /// 十连：要 10 次，一次抽 10 张
    func drawTen() -> [Card] {
        guard tickets >= 10 else { return [] }
        var got: [Card] = []
        for _ in 0..<10 { if let c = drawOne() { got.append(c) } }
        guard !got.isEmpty else { return [] }
        tickets -= got.count
        commit(got)
        return got
    }

    private func commit(_ cards: [Card]) {
        for c in cards { CardStore.shared.add(c.id, 1) }
        recent = (cards.map { "\($0.name)\($0.starCount)★" } + recent).prefix(5).map { $0 }
        SoundPlayer.shared.play(cards.contains { $0.starCount >= 4 } ? "spade_sfx" : "dianwaimai_ok")
    }

    @Published var recent: [String] = []
}

struct DrawView: View {
    @ObservedObject var store = DrawStore.shared
    @State private var result: Card? = nil
    @State private var msg = ""
    @State private var flip: CGFloat = 0
    @State private var shine: Double = 0

    var body: some View {
        HStack(alignment: .top, spacing: 26) {
            VStack(alignment: .leading, spacing: 10) {
                Text("抽卡").font(.system(size: 22, weight: .heavy)).foregroundColor(Ink.paper)
                Text("打完一局（训练场不算）攒 1 次，次数可以叠加，攒几次抽几次。抽到的牌直接进仓库。")
                    .font(.system(size: 11.5))
                    .foregroundColor(Ink.dim)
                    .frame(width: 250, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text("当前次数 \(store.tickets)")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Ink.gold)
                Button {
                    if let c = store.draw() {
                        result = c
                        msg = "抽到【\(c.name)】，已放进仓库"
                        CardStore.shared.add(c.id, 1)
                        SoundPlayer.shared.play("dianwaimai_ok")
                    } else {
                        msg = "没有抽卡次数了，先去打一局"
                    }
                } label: {
                    Text("抽一次").font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 220, height: 42)
                        .background(RoundedRectangle(cornerRadius: 10).fill(LinearGradient(colors: [Color(red: 0.95, green: 0.6, blue: 0.18),
                                                                                                 Color(red: 0.9, green: 0.35, blue: 0.05)],
                                                                             startPoint: .top, endPoint: .bottom)))
                }
                Button {
                    let got = store.drawTen()
                    if got.isEmpty {
                        msg = "十连抽要 10 次，现在只有 \(store.tickets) 次（每打一局攒 1 次）"
                    } else {
                        result = got.last
                        msg = "十连：" + got.map { "\($0.name)\($0.starCount)★" }.joined(separator: "、") + "，全部进仓库"
                    }
                } label: {
                    Text("十连抽（要 10 次）").font(.system(size: 14, weight: .bold))
                        .foregroundColor(Ink.paper)
                        .frame(width: 220, height: 38)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.1)))
                }
                if !msg.isEmpty {
                    Text(msg).font(.system(size: 12)).foregroundColor(Ink.dim)
                        .frame(width: 260, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !store.recent.isEmpty {
                    Text("最近抽到：" + store.recent.joined(separator: "、"))
                        .font(.system(size: 10)).foregroundColor(Ink.dim)
                        .frame(width: 260, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            }
            .frame(width: 260, alignment: .leading)

            VStack(spacing: 8) {
                if let c = result {
                    CardFace(card: c, width: 140)
                        .rotation3DEffect(.degrees(Double(flip)), axis: (x: 0, y: 1, z: 0))
                        .overlay(
                            LinearGradient(colors: [.clear, Color.white.opacity(0.55 * shine), .clear],
                                           startPoint: .topLeading, endPoint: .bottomTrailing)
                                .blendMode(.screen)
                                .mask(CardFace(card: c, width: 140))
                        )
                        .scaleEffect(flip == 0 ? 0.92 : 1)
                } else {
                    RoundedRectangle(cornerRadius: 10).fill(Ink.bg2)
                        .frame(width: 140, height: 250)
                        .overlay(Text("?").font(.system(size: 44, weight: .heavy)).foregroundColor(Ink.dim))
                }
                Text(c(result.map { "\($0.starCount) 星" } ?? ""))
                    .font(.system(size: 11, weight: .bold)).foregroundColor(Ink.gold)
                Text("抽到的牌会进仓库，可在局内「仓库(Q)」取出来打").font(.system(size: 10)).foregroundColor(Ink.dim)
            }
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle("抽卡")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: result?.id) { _ in
            flip = 90
            shine = 0
            withAnimation(.easeOut(duration: 0.26)) { flip = 0 }
            withAnimation(.easeInOut(duration: 0.7).delay(0.1)) { shine = 1 }
        }
    }

    private func c(_ t: String) -> String { result == nil ? "" : t }
}

// MARK: - 交易行（照安卓市场：挂单 / 求购 / 行情 / 我的）

struct TradeListing: Codable, Identifiable {
    var id: String
    var cardId: String
    var price: Int
    var mine: Bool
    var createdAt: Double
    var seller: String
}

final class TradeStore: ObservableObject {
    static let shared = TradeStore()

    @Published var listings: [TradeListing] = [] { didSet { save() } }
    @Published var wants: [TradeListing] = [] { didSet { save() } }
    @Published var notice: String = ""

    private var key: String { "wz_trade_\(AccountStore.shared.current.id)" }

    init() { load() }

    func load() {
        if let d = UserDefaults.standard.data(forKey: key),
           let p = try? JSONDecoder().decode([String: [TradeListing]].self, from: d) {
            listings = p["listings"] ?? []
            wants = p["wants"] ?? []
        }
        seed()
    }

    private func save() {
        let p = ["listings": listings, "wants": wants]
        if let d = try? JSONEncoder().encode(p) {
            UserDefaults.standard.set(d, forKey: key)
        }
    }

    /// 行情里先摆一批 AI 卖单，空市场没东西可买
    private func seed() {
        guard listings.filter({ !$0.mine }).count < 6 else { return }
        let pool = CardDB.pool.filter { $0.qinOnly != true }
        let names = ["王同学", "李老师", "隔壁班", "五中老张", "高一学长", "食堂阿姨"]
        var added = 0
        while added < 8, let c = pool.randomElement() {
            let price = Int(Double(CardStore.shared.price(c)) * Double.random(in: 0.9...1.6))
            listings.append(TradeListing(id: UUID().uuidString, cardId: c.id, price: price,
                                         mine: false, createdAt: Date().timeIntervalSince1970,
                                         seller: names.randomElement() ?? "同学"))
            added += 1
        }
    }

    func buy(_ l: TradeListing) {
        guard accountCoins >= l.price else { notice = "五中币不够"; return }
        AccountStore.shared.addCoins(-l.price)
        CardStore.shared.add(l.cardId, 1)
        listings.removeAll { $0.id == l.id }
        notice = "买入成功"
        SoundPlayer.shared.play("dianwaimai_ok")
    }

    private var accountCoins: Int { AccountStore.shared.current.coins }

    func listCard(_ c: Card, price: Int) -> Bool {
        guard CardStore.shared.remove(c.id) else { notice = "仓库里没有这张"; return false }
        listings.append(TradeListing(id: UUID().uuidString, cardId: c.id, price: price, mine: true,
                                     createdAt: Date().timeIntervalSince1970, seller: "我"))
        notice = "已挂单：\(c.name) \(price) 币"
        return true
    }

    func cancel(_ l: TradeListing) {
        guard l.mine else { return }
        CardStore.shared.add(l.cardId, 1)
        listings.removeAll { $0.id == l.id }
        notice = "已撤单，牌回仓库"
    }

    func want(_ c: Card, price: Int) {
        wants.append(TradeListing(id: UUID().uuidString, cardId: c.id, price: price, mine: true,
                                  createdAt: Date().timeIntervalSince1970, seller: "我"))
        notice = "已发布求购：\(c.name) \(price) 币"
    }

    /// 撮合：价格越贴行情越快成交；挂太高就一直挂着，求购出价越高越快买到
    private func waitSeconds(price: Int, base: Int, buy: Bool) -> Double {
        let ratio = Double(price) / Double(max(1, base))
        if buy {
            // 求购：出价高于行情立刻有人卖，低于行情要慢慢等
            if ratio >= 1.3 { return 4 }
            if ratio >= 1.0 { return 10 }
            if ratio >= 0.8 { return 26 }
            if ratio >= 0.6 { return 50 }
            return 80
        }
        if ratio <= 0.8 { return 4 }
        if ratio <= 1.0 { return 10 }
        if ratio <= 1.3 { return 26 }
        if ratio <= 1.8 { return 50 }
        return 80
    }

    func settle() {
        let now = Date().timeIntervalSince1970
        var coinGain = 0
        var sold: [String] = []
        for l in listings where l.mine {
            guard let c = CardDB.card(l.cardId) else { continue }
            let base = CardStore.shared.price(c)
            if now - l.createdAt > waitSeconds(price: l.price, base: base, buy: false) {
                coinGain += l.price
                sold.append(c.name)
                listings.removeAll { $0.id == l.id }
            }
        }
        for w in wants {
            guard let c = CardDB.card(w.cardId) else { continue }
            let base = CardStore.shared.price(c)
            if now - w.createdAt > waitSeconds(price: w.price, base: base, buy: true) {
                if CardStore.shared.remove(w.cardId) {
                    coinGain += w.price
                    sold.append(c.name)
                    wants.removeAll { $0.id == w.id }
                }
            }
        }
        if coinGain > 0 {
            AccountStore.shared.addCoins(coinGain)
            let names = sold.prefix(3).joined(separator: "、")
            notice = "成交 \(sold.count) 笔（\(names)），五中币 +\(coinGain)"
            SoundPlayer.shared.play("dianwaimai_ok")
        }
    }
}

struct TradeView: View {
    @ObservedObject var trade = TradeStore.shared
    @ObservedObject var store = CardStore.shared
    @State private var tab = 0
    @State private var priceText = ""
    @State private var pick: Card? = nil

    private let tabs = ["行情", "我的挂单", "求购", "我的仓库"]

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                ForEach(0..<tabs.count, id: \.self) { i in
                    Button { tab = i } label: {
                        Text(tabs[i])
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(tab == i ? Ink.bg : Ink.paper.opacity(0.7))
                            .padding(.horizontal, 12).frame(height: 30)
                            .background(Capsule().fill(tab == i ? Ink.gold : Color.white.opacity(0.07)))
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                Spacer()
                Text("五中币 \(AccountStore.shared.current.coins)")
                    .font(.system(size: 12, weight: .bold)).foregroundColor(Ink.gold)
            }
            .padding(.horizontal, 12).padding(.top, 6)

            if !trade.notice.isEmpty {
                Text(trade.notice).font(.system(size: 11)).foregroundColor(Ink.green)
            }

            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 108), spacing: 10)], spacing: 10) {
                    if tab == 0 {
                        ForEach(trade.listings.filter { !$0.mine }) { l in
                            listingCell(l, actionTitle: "买入 \(l.price)") { trade.buy(l) }
                        }
                    } else if tab == 1 {
                        ForEach(trade.listings.filter { $0.mine }) { l in
                            listingCell(l, actionTitle: "撤单") { trade.cancel(l) }
                        }
                        if trade.listings.filter({ $0.mine }).isEmpty {
                            Text("还没挂单。去「我的仓库」选一张牌挂牌。").font(.system(size: 11)).foregroundColor(Ink.dim)
                        }
                    } else if tab == 2 {
                        ForEach(trade.wants) { w in
                            listingCell(w, actionTitle: "求购 \(w.price)")
                        }
                    } else {
                        ForEach(store.owned) { o in
                            if let c = CardDB.card(o.id) {
                                VStack(spacing: 3) {
                                    CardFace(card: c, width: 88, compact: true)
                                    Text("×\(o.count)").font(.system(size: 9)).foregroundColor(Ink.dim)
                                    HStack(spacing: 4) {
                                        Button("挂单") { pick = c; priceText = "\(store.price(c))" }
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(Ink.bg)
                                            .padding(.horizontal, 7).frame(height: 20)
                                            .background(Capsule().fill(Ink.gold))
                                        Button("求购") { pick = c; priceText = "\(store.price(c))" }
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(Ink.paper)
                                            .padding(.horizontal, 7).frame(height: 20)
                                            .background(Capsule().fill(Color.white.opacity(0.12)))
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(12)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle("市场 · 交易行")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { trade.settle() }
        .sheet(item: $pick) { c in
            VStack(spacing: 12) {
                Text(c.name).font(.system(size: 18, weight: .heavy)).foregroundColor(Ink.paper)
                TextField("价格", text: $priceText)
                    .keyboardType(.numberPad)
                    .textFieldStyle(PlainTextFieldStyle())
                    .foregroundColor(Ink.paper)
                    .padding(.horizontal, 10).frame(width: 200, height: 36)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2))
                HStack(spacing: 10) {
                    Button("挂单") {
                        _ = trade.listCard(c, price: Int(priceText) ?? 100)
                        pick = nil
                    }
                    .font(.system(size: 14, weight: .bold)).foregroundColor(Ink.bg)
                    .frame(width: 96, height: 36)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Ink.gold))
                    Button("求购") {
                        trade.want(c, price: Int(priceText) ?? 100)
                        pick = nil
                    }
                    .font(.system(size: 14, weight: .bold)).foregroundColor(Ink.paper)
                    .frame(width: 96, height: 36)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.12)))
                }
            }
            .padding(22)
            .background(Ink.bg.ignoresSafeArea())
        }
    }

    private func listingCell(_ l: TradeListing, actionTitle: String, action: (() -> Void)? = nil) -> some View {
        VStack(spacing: 4) {
            if let c = CardDB.card(l.cardId) {
                CardFace(card: c, width: 88, compact: true)
                Text(c.name).font(.system(size: 10, weight: .semibold)).foregroundColor(Ink.paper).lineLimit(1)
            }
            Text("\(l.price) 币 · \(l.seller)").font(.system(size: 9)).foregroundColor(Ink.dim)
            if let a = action {
                Button(actionTitle, action: a)
                    .font(.system(size: 10, weight: .bold)).foregroundColor(Ink.bg)
                    .padding(.horizontal, 8).frame(height: 20)
                    .background(Capsule().fill(Ink.gold))
            } else {
                Text(actionTitle).font(.system(size: 9)).foregroundColor(Ink.dim)
            }
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 9).fill(Ink.bg2))
    }
}

// MARK: - 活动（礼盒福利，照安卓主菜单左上活动入口）

final class ActivityStore: ObservableObject {
    static let shared = ActivityStore()

    @Published var claimed: [String] = [] { didSet { UserDefaults.standard.set(claimed, forKey: key) } }

    private var key: String { "wz_act_\(AccountStore.shared.current.id)" }

    init() { claimed = UserDefaults.standard.stringArray(forKey: key) ?? [] }

    func reload() { claimed = UserDefaults.standard.stringArray(forKey: key) ?? [] }

    func claim(_ id: String) { if !claimed.contains(id) { claimed.append(id) } }
}

struct ActivityGiftView: View {
    @ObservedObject var act = ActivityStore.shared
    @ObservedObject var account = AccountStore.shared
    @State private var msg = ""

    private let gifts: [(String, String, Int)] = [
        ("new", "新号注册福利", 2000),
        ("daily", "今日签到", 300),
        ("week", "周末加练", 800)
    ]

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "gift.fill").foregroundColor(Color(red: 1, green: 0.6, blue: 0.24))
                Text("活动 · 福利").font(.system(size: 18, weight: .heavy)).foregroundColor(Ink.paper)
            }
            ForEach(gifts, id: \.0) { g in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(g.1).font(.system(size: 14, weight: .bold)).foregroundColor(Ink.paper)
                        Text("五中币 +\(g.2)").font(.system(size: 10)).foregroundColor(Ink.gold)
                    }
                    Spacer()
                    if act.claimed.contains(g.0) {
                        Text("已领取").font(.system(size: 11)).foregroundColor(Ink.dim)
                    } else {
                        Button("领取") {
                            account.addCoins(g.2)
                            act.claim(g.0)
                            msg = "已领取 \(g.1)：五中币 +\(g.2)"
                            SoundPlayer.shared.play("dianwaimai_ok")
                        }
                        .font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                        .padding(.horizontal, 14).frame(height: 28)
                        .background(Capsule().fill(LinearGradient(colors: [Color(red: 1, green: 0.6, blue: 0.24),
                                                                         Color(red: 0.91, green: 0.27, blue: 0.38)],
                                                                startPoint: .top, endPoint: .bottom)))
                    }
                }
                .padding(10)
                .frame(width: 330)
                .background(RoundedRectangle(cornerRadius: 10).fill(Ink.bg2))
            }
            if !msg.isEmpty { Text(msg).font(.system(size: 11)).foregroundColor(Ink.green) }
            Text("领取后直接进当前账号，不用再点确认。")
                .font(.system(size: 10)).foregroundColor(Ink.dim)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Ink.bg.ignoresSafeArea())
    }
}

// MARK: - 更新提示

enum UpdateInfo {
    static let version = "1.0"
    static let notes: [String] = [
        "主菜单按安卓重排：铺满底图、活动/实验室入口、右上玩家条、底部模式条、右下开始对战",
        "局内战场按模式铺满实拍底图，战报条在牌下方，按钮收到右下角",
        "牌面重绘：贴图 + 名条 + 星级 + 技能文本",
        "结算给五中币、手牌进仓库、攒抽卡次数；大秦牌进大秦专属仓库",
        "市场升级交易行：行情 / 挂单 / 求购 / 我的仓库",
        "备份支持密码加密（WZBK2），老备份照样能导入",
        "新增抽卡、活动礼盒、模式玩法说明、单位调试面板"
    ]
}

struct UpdateNoticeView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("更新内容 · v\(UpdateInfo.version)")
                .font(.system(size: 18, weight: .heavy)).foregroundColor(Ink.paper)
            ForEach(UpdateInfo.notes, id: \.self) { n in
                HStack(alignment: .top, spacing: 6) {
                    Text("·").foregroundColor(Ink.gold)
                    Text(n).font(.system(size: 11.5)).foregroundColor(Ink.paper.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(20)
        .frame(width: 460)
        .background(Ink.bg)
        .cornerRadius(12)
    }
}

// MARK: - 模式玩法说明

struct ModeHelpView: View {
    var mode: ModeKind

    private var lines: [String] {
        switch mode {
        case .classic:
            return ["轮流每人出一张牌，攻击牌打一个人，防御牌自己扛。", "血量归零出局，最后活着的赢。"]
        case .cold:
            return ["每回合开始掉寒冷，寒冷叠满会冻伤。", "雪球可以把人捏成雪人，水盆会结冰。"]
        case .field:
            return ["操场草坪：跑操音乐一响全员听死，谁动谁扣血。", "垫子、凳子、桌子这类操场道具会变成攻击牌。"]
        case .volley:
            return ["排球模式：牌在两人之间来回打，落地的一方挨打。", "被控的时候不能出牌也不能防御。"]
        case .chaos:
            return ["狂轰乱炸：疯狂阶段桌凳变 3 点物理攻击，垫子 2 点魔法，全员免防御。", "铁架子整局只有两张。"]
        case .qin:
            return ["六单位：钢金甲、火烈鸟、秦军、玩家、农民军、匈奴。", "匈奴血上限 5、无限复活，出场 3 回合撤退，再过 3 回合满血回来，只打秦军。", "秦军死前：钢金甲+火烈鸟一队，玩家+农民军一队；秦军死后各自成队。", "秦军死前玩家/农民军死一次满血复活：血上限×2、永久物防+1、伤害×2、免被抓修长城。", "秦军死后农民军变项羽（伤害+3、无防御、血<3 乌江自刎），玩家转防守（永久防+2、不加伤）。", "名次按剩余血量排；本局只开大秦专属仓库，牌带不回普通仓库。"]
        case .river:
            return ["河流战争：涨水会把场上的牌冲走，河鱼能咬人。", "抹布擦桌、水盆结冰这类清洁牌在这个模式里更狠。"]
        case .sanguo:
            return ["三国：固定六人单机，不进仓库，不用选人数。"]
        case .meeting:
            return ["四楼大会议室：桌椅板凳都能抄起来打人，投影仪和广播能控全场。"]
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(mode.title).font(.system(size: 20, weight: .heavy)).foregroundColor(Ink.paper)
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(lines, id: \.self) { l in
                        Text(l).font(.system(size: 12)).foregroundColor(Ink.paper.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .padding(20)
        .frame(width: 480)
        .frame(maxHeight: 330)
        .background(Ink.bg)
        .cornerRadius(12)
    }
}

// MARK: - 单位调试面板（长按头像：改血、加标签、改名、删人）

struct UnitDebugView: View {
    @ObservedObject var engine: GameEngine
    var player: Player
    @Environment(\.presentationMode) var presentation

    @State private var name: String = ""
    @State private var hpText: String = ""
    @State private var maxText: String = ""

    var body: some View {
        VStack(spacing: 10) {
            Text("调试 · \(player.name)").font(.system(size: 16, weight: .heavy)).foregroundColor(Ink.paper)
            HStack(spacing: 8) {
                field("名字", $name)
                Button("改名") {
                    if !name.isEmpty { player.name = name }
                }
                .font(.system(size: 12, weight: .bold)).foregroundColor(Ink.bg)
                .frame(width: 60, height: 32)
                .background(RoundedRectangle(cornerRadius: 7).fill(Ink.gold))
            }
            HStack(spacing: 8) {
                field("血", $hpText)
                Button("回满") { player.hp = player.maxHp }
                    .font(.system(size: 12, weight: .bold)).foregroundColor(Ink.paper)
                    .frame(width: 60, height: 32)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Color.white.opacity(0.12)))
            }
            HStack(spacing: 8) {
                field("血上限", $maxText)
                Button("设置") {
                    if let m = Int(maxText), m > 0 {
                        player.maxHp = m
                        player.hp = min(player.hp, m)
                    }
                }
                .font(.system(size: 12, weight: .bold)).foregroundColor(Ink.paper)
                .frame(width: 60, height: 32)
                .background(RoundedRectangle(cornerRadius: 7).fill(Color.white.opacity(0.12)))
            }
            HStack(spacing: 6) {
                tagBtn("被控") { player.controlled = true; player.ctrlTurns = 1 }
                tagBtn("病毒+1") { player.virus += 1 }
                tagBtn("红笔+1") { player.dot += 1 }
                tagBtn("睡眠") { player.sleep = true }
            }
            HStack(spacing: 6) {
                tagBtn("清负面") {
                    player.controlled = false; player.ctrlTurns = 0
                    player.virus = 0; player.dot = 0; player.sleep = false
                }
                tagBtn("打死") { player.hp = 0; player.dead = true }
                tagBtn("满血复活") {
                    player.dead = false
                    player.hp = player.maxHp
                }
            }
            Button("关闭") { presentation.wrappedValue.dismiss() }
                .font(.system(size: 12)).foregroundColor(Ink.dim).padding(.top, 4)
        }
        .padding(20)
        .frame(width: 420)
        .background(Ink.bg.ignoresSafeArea())
        .onAppear {
            name = player.name
            hpText = "\(player.hp)"
            maxText = "\(player.maxHp)"
        }
    }

    private func field(_ hint: String, _ text: Binding<String>) -> some View {
        TextField(hint, text: text)
            .keyboardType(.numberPad)
            .textFieldStyle(PlainTextFieldStyle())
            .foregroundColor(Ink.paper)
            .padding(.horizontal, 8)
            .frame(width: 110, height: 32)
            .background(RoundedRectangle(cornerRadius: 7).fill(Ink.bg2))
    }

    private func tagBtn(_ t: String, _ action: @escaping () -> Void) -> some View {
        Button(t, action: action)
            .font(.system(size: 11, weight: .semibold)).foregroundColor(Ink.paper)
            .padding(.horizontal, 8).frame(height: 26)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.1)))
    }
}

// MARK: - 备份加密（WZBK2：密码 -> AES-GCM）

extension Backup {
    static func exportEncrypted(password: String) -> String {
        let plain = export()
        guard !plain.isEmpty, !password.isEmpty else { return "" }
        let salt = UUID().uuidString
        let key = SymmetricKey(data: SHA256.hash(data: Data((password + salt).utf8)))
        guard let sealed = try? AES.GCM.seal(Data(plain.utf8), using: key),
              let comb = sealed.combined else { return "" }
        return "WZBK2:" + Data(salt.utf8).base64EncodedString() + ":" + comb.base64EncodedString()
    }

    @discardableResult
    static func restoreEncrypted(_ raw: String, password: String) -> Bool {
        let parts = raw.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: ":")
        guard parts.count == 3, parts[0] == "WZBK2",
              let saltData = Data(base64Encoded: parts[1]),
              let salt = String(data: saltData, encoding: .utf8),
              let comb = Data(base64Encoded: parts[2]) else { return false }
        let key = SymmetricKey(data: SHA256.hash(data: Data((password + salt).utf8)))
        guard let box = try? AES.GCM.SealedBox(combined: comb),
              let opened = try? AES.GCM.open(box, using: key),
              let plain = String(data: opened, encoding: .utf8) else { return false }
        return restore(plain)
    }
}
