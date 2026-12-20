import SwiftUI

// MARK: - 联机入口

struct NetMenuView: View {
    @ObservedObject var host = NetHost.shared
    @ObservedObject var client = NetClient.shared
    @ObservedObject var account = AccountStore.shared

    @State private var tab = 0
    @State private var mode: ModeKind = .classic
    @State private var count = 2
    @State private var engine: GameEngine? = nil
    @State private var hostGo = false
    @State private var clientGo = false
    @State private var noWare = false
    @State private var showInvite = false

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 0) {
                tabButton("加入房间", 0)
                tabButton("创建房间", 1)
            }
            .padding(.horizontal, 24)

            if tab == 0 {
                joinPane
            } else {
                createPane
            }
        }
        .padding(.top, 8)
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle("联机对战")
        .navigationBarTitleDisplayMode(.inline)
        .background(
            Group {
                if let e = engine {
                    NavigationLink(destination: BattleView(engine: e), isActive: $hostGo) { EmptyView() }
                }
                NavigationLink(destination: NetBattleView(), isActive: $clientGo) { EmptyView() }
            }
        )
        .onDisappear {
            client.stopBrowse()
        }
        .sheet(isPresented: $showInvite) {
            InviteSheet(roomName: "五中装备牌-\(account.current.name)")
        }
    }

    private func tabButton(_ t: String, _ i: Int) -> some View {
        Button {
            tab = i
        } label: {
            Text(t)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(tab == i ? Ink.bg : Ink.paper)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(tab == i ? Ink.gold : Color.white.opacity(0.06))
                )
        }
    }

    // 创建房间
    private var createPane: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("房间名：五中装备牌-\(account.current.name)")
                .font(.system(size: 13))
                .foregroundColor(Ink.paper.opacity(0.8))
            Text("模式")
                .font(.system(size: 12))
                .foregroundColor(Ink.dim)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(ModeKind.allCases, id: \.self) { m in
                        Button {
                            mode = m
                            count = max(count, m.minPlayers)
                        } label: {
                            Text(m.title)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(mode == m ? Ink.bg : Ink.paper)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(mode == m ? Ink.gold : Color.white.opacity(0.07)))
                        }
                    }
                }
            }
            Text("人数（自己 + 对方 + 电脑补位）")
                .font(.system(size: 12))
                .foregroundColor(Ink.dim)
            HStack(spacing: 6) {
                ForEach(Array(max(2, mode.minPlayers)...6), id: \.self) { n in
                    Button {
                        count = n
                    } label: {
                        Text("\(n)人")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(count == n ? Ink.bg : Ink.paper)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(count == n ? Ink.gold : Color.white.opacity(0.07)))
                    }
                }
            }

            HStack(spacing: 10) {
                Button {
                    noWare.toggle()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: noWare ? "checkmark.square.fill" : "square")
                        Text("本局禁用仓库").font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(noWare ? Ink.green : Ink.paper.opacity(0.8))
                    .padding(.horizontal, 10).frame(height: 30)
                    .background(Capsule().fill(Color.white.opacity(0.07)))
                }
                .buttonStyle(PlainButtonStyle())
                Text("房间满时第 7 个人会被挡在外面；房主掉线客机转 AI 打完")
                    .font(.system(size: 9.5)).foregroundColor(Ink.dim)
            }

            Text("房间状态：\(host.status) · 已连 \(host.guests) 个客机")
                .font(.system(size: 11)).foregroundColor(Ink.dim)

            // 成员表（照安卓 LobbyActivity：列座位、房主可踢人）
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("房间成员 \(1 + host.guests)/\(count)")
                        .font(.system(size: 12, weight: .bold)).foregroundColor(Ink.paper)
                    Spacer()
                    Button { showInvite = true } label: {
                        Text("邀请好友")
                            .font(.system(size: 11, weight: .bold)).foregroundColor(Ink.bg)
                            .padding(.horizontal, 10).frame(height: 24)
                            .background(Capsule().fill(Ink.green))
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                HStack(spacing: 6) {
                    Text("1 号 · \(account.current.name)（房主）")
                        .font(.system(size: 11)).foregroundColor(Ink.gold)
                }
                ForEach(host.seatNames.keys.sorted(), id: \.self) { seat in
                    let nm = host.seatNames[seat] ?? "玩家 \(seat)"
                    HStack {
                        Text("\(seat) 号 · " + nm)
                            .font(.system(size: 11)).foregroundColor(Ink.paper)
                        Spacer()
                        Button {
                            host.kick(seat: seat)
                        } label: {
                            Text("移出")
                                .font(.system(size: 10, weight: .bold)).foregroundColor(.white)
                                .padding(.horizontal, 8).frame(height: 20)
                                .background(Capsule().fill(Ink.red.opacity(0.85)))
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Ink.bg2))
                }
                if host.guests < count - 1 {
                    Text("还空 \(count - 1 - host.guests) 个位置，空位由电脑补")
                        .font(.system(size: 10)).foregroundColor(Ink.dim)
                }
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.05)))

            HStack(spacing: 12) {
                Button {
                    let e = GameEngine(mode: mode, playerCount: count)
                    e.remoteIndex = 1
                    e.noWare = noWare
                    engine = e
                    NetHost.shared.start(engine: e, roomName: "五中装备牌-\(account.current.name)")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { hostGo = true }
                } label: {
                    Text("开房并开局")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(Ink.bg)
                        .frame(width: 180, height: 44)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Ink.gold))
                }
                Text(host.status)
                    .font(.system(size: 12))
                    .foregroundColor(host.connected ? Ink.green : Ink.dim)
            }
            .padding(.top, 6)

            Text("对方用同一 Wi-Fi 打开「联机对战 → 加入房间」，房间会自动出现在列表里。")
                .font(.system(size: 11))
                .foregroundColor(Ink.dim)
            Spacer()
        }
        .padding(.horizontal, 24)
    }

    // 加入房间
    private var joinPane: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("附近房间").font(.system(size: 14, weight: .bold)).foregroundColor(Ink.paper)
                Spacer()
                Button {
                    client.browse()
                } label: {
                    Text("重新搜索").font(.system(size: 12, weight: .semibold)).foregroundColor(Ink.gold)
                }
            }
            Text(client.status)
                .font(.system(size: 12))
                .foregroundColor(Ink.dim)

            ScrollView {
                VStack(spacing: 8) {
                    ForEach(client.rooms, id: \.self) { r in
                        HStack {
                            Image(systemName: "wifi")
                                .foregroundColor(Ink.gold)
                            Text(r).font(.system(size: 14, weight: .semibold)).foregroundColor(Ink.paper)
                            Spacer()
                            Button {
                                client.join(r)
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { clientGo = true }
                            } label: {
                                Text("进入")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(Ink.bg)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 6)
                                    .background(RoundedRectangle(cornerRadius: 6).fill(Ink.gold))
                            }
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2))
                    }
                }
            }
            Spacer()
        }
        .padding(.horizontal, 24)
        .onAppear { client.browse() }
    }
}

// MARK: - 客机对局界面

struct NetBattleView: View {
    @ObservedObject var client = NetClient.shared
    @Environment(\.presentationMode) var presentation

    @State private var skillCard: Card? = nil
    @State private var skillHandIndex: Int = -1
    @State private var targetCard: Card? = nil
    @State private var targetSkillIndex: Int = -1
    @State private var recorded = false

    private var snap: StateSnap { client.snap }

    var body: some View {
        ZStack {
            Color(red: 0.027, green: 0.043, blue: 0.071).ignoresSafeArea()
            VStack(spacing: 6) {
                opponents
                field
                myArea
                hand
                bar
            }
            .padding(.horizontal, 10)
            .padding(.top, 6)
            .padding(.bottom, 4)

            if snap.gameOver {
                ZStack {
                    Color.black.opacity(0.8).ignoresSafeArea()
                    VStack(spacing: 14) {
                        Text(snap.winner == nil ? "结束" : "\(snap.winner ?? "") 赢了")
                            .font(.system(size: 28, weight: .heavy))
                            .foregroundColor(Ink.gold)
                        Button("退出房间") {
                            client.leave()
                            presentation.wrappedValue.dismiss()
                        }
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 140, height: 44)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Ink.red))
                    }
                }
            }
        }
        .navigationBarHidden(true)
        .sheet(item: $skillCard) { card in skillSheet(card) }
        .sheet(item: $targetCard) { card in targetSheet(card) }
        .sheet(isPresented: Binding(get: { client.prompt != nil }, set: { if !$0 { client.prompt = nil } })) {
            defenseSheet
        }
        .onDisappear { client.leave() }
        .onChange(of: snap.gameOver) { over in
            guard over, !recorded else { return }
            recorded = true
            let win = (snap.winner ?? "") == AccountStore.shared.current.name
            StatsStore.shared.record(mode: "联机对战", rank: win ? 1 : 2,
                                     players: max(2, snap.players.count), win: win,
                                     coins: win ? 10 : 0)
        }
    }

    private var opponents: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(snap.players.enumerated()), id: \.offset) { _, p in
                    if !p.isMe {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 5) {
                                Circle().fill(avatarColors[p.colorIndex % avatarColors.count])
                                    .frame(width: 20, height: 20)
                                    .overlay(Text(String(p.name.prefix(1))).font(.system(size: 10, weight: .bold)).foregroundColor(.white))
                                Text(p.name).font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(p.dead ? .gray : Ink.paper)
                            }
                            HStack(spacing: 4) {
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.white.opacity(0.12)).frame(width: 54, height: 7)
                                    Capsule().fill(Ink.red).frame(width: 54 * CGFloat(p.maxHp > 0 ? Double(p.hp) / Double(p.maxHp) : 0), height: 7)
                                }
                                Text("\(p.hp)/\(p.maxHp)").font(.system(size: 9, weight: .bold)).foregroundColor(Ink.red)
                            }
                            HStack(spacing: 2) {
                                ForEach(0..<min(p.handCount, 10), id: \.self) { _ in
                                    RoundedRectangle(cornerRadius: 1).fill(Color.white.opacity(0.22)).frame(width: 4, height: 8)
                                }
                            }
                        }
                        .padding(6)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2))
                        .overlay(RoundedRectangle(cornerRadius: 8)
                                    .stroke(snap.turnName == p.name ? Ink.gold : Color.white.opacity(0.08), lineWidth: 1))
                    }
                }
            }
        }
        .frame(height: 70)
    }

    private var field: some View {
        VStack(spacing: 4) {
            HStack {
                Text("— 战场 —").font(.system(size: 11)).foregroundColor(.white.opacity(0.45))
                Spacer()
                Text("第 \(snap.round) 轮 · \(snap.turnName)")
                    .font(.system(size: 10)).foregroundColor(.white.opacity(0.4))
            }
            ZStack {
                RoundedRectangle(cornerRadius: 8).fill(Ink.bg2.opacity(0.9))
                RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.12), lineWidth: 1)
                if let c = snap.battle {
                    HStack(spacing: 10) {
                        CardFace(card: c, width: 64)
                        Text(c.skillList.first?.text ?? c.name)
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.8))
                        Spacer()
                    }
                    .padding(8)
                } else {
                    Text(snap.myTurn ? "轮到你了" : "等 \(snap.turnName) 出牌…")
                        .font(.system(size: 12)).foregroundColor(.white.opacity(0.55))
                }
            }
            .frame(height: 100)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(Array(snap.log.enumerated()), id: \.offset) { i, l in
                            Text(l).font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.8))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .id(i)
                        }
                    }
                    .padding(6)
                }
                .frame(height: 92)
                .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2.opacity(0.7)))
                .onChange(of: snap.log.count) { _ in
                    if let last = snap.log.indices.last {
                        withAnimation { proxy.scrollTo(last, anchor: .bottom) }
                    }
                }
            }
        }
    }

    private var myArea: some View {
        HStack(spacing: 8) {
            if let mine = snap.players.first(where: { $0.isMe }) {
                Circle().fill(avatarColors[mine.colorIndex % avatarColors.count])
                    .frame(width: 22, height: 22)
                    .overlay(Text(String(mine.name.prefix(1))).font(.system(size: 11, weight: .bold)).foregroundColor(.white))
                Text(mine.name).font(.system(size: 12, weight: .semibold)).foregroundColor(Ink.paper)
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.12)).frame(width: 110, height: 9)
                    Capsule().fill(Ink.blue)
                        .frame(width: 110 * CGFloat(mine.maxHp > 0 ? Double(mine.hp) / Double(mine.maxHp) : 0), height: 9)
                    Text("\(mine.hp)/\(mine.maxHp)")
                        .font(.system(size: 8, weight: .bold)).foregroundColor(.white)
                        .padding(.leading, 5)
                }
                if !mine.equips.isEmpty {
                    Text(mine.equips.joined(separator: "·"))
                        .font(.system(size: 9)).foregroundColor(Ink.gold)
                }
            }
            Spacer()
        }
    }

    private var hand: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Array(snap.hand.enumerated()), id: \.offset) { idx, card in
                    Button {
                        tap(idx, card)
                    } label: {
                        CardFace(card: card, width: 68)
                            .opacity(snap.myTurn ? 1 : 0.55)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.vertical, 3)
        }
        .frame(height: 118)
    }

    private var bar: some View {
        HStack(spacing: 10) {
            Button {
                client.leave()
                presentation.wrappedValue.dismiss()
            } label: {
                Text("离开").font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.75))
                    .frame(width: 64, height: 38)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.08)))
            }
            Button {
                client.sendPass()
            } label: {
                Text("不出").font(.system(size: 17, weight: .bold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).frame(height: 38)
                    .background(RoundedRectangle(cornerRadius: 8)
                        .fill(snap.myTurn ? Ink.gold : Color.gray.opacity(0.4)))
            }
            .disabled(!snap.myTurn)
            Text(client.connected ? "已连接" : "未连接")
                .font(.system(size: 11)).foregroundColor(client.connected ? Ink.green : Ink.red)
                .frame(width: 64)
        }
    }

    // MARK: 出牌

    private func tap(_ idx: Int, _ card: Card) {
        guard snap.myTurn else { return }
        let actives = card.activeSkillIndexes
        if actives.isEmpty { return }
        if actives.count == 1 {
            begin(idx, card, actives[0])
        } else {
            skillHandIndex = idx
            skillCard = card
        }
    }

    private func begin(_ idx: Int, _ card: Card, _ si: Int) {
        let skill = card.skillList[si]
        if skill.kind == "attack" || skill.kind == "control" {
            targetSkillIndex = si
            targetCard = card
            skillHandIndex = idx
        } else {
            client.sendPlay(handIndex: idx, skillIndex: si, target: nil)
        }
    }

    private func skillSheet(_ card: Card) -> some View {
        VStack(spacing: 10) {
            Text(card.name).font(.system(size: 17, weight: .bold))
            ForEach(Array(card.skillList.enumerated()), id: \.offset) { si, s in
                if s.kind != "def" {
                    Button {
                        let idx = skillHandIndex
                        skillCard = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { begin(idx, card, si) }
                    } label: {
                        Text("\(s.kindName)：\(s.text ?? "")")
                            .font(.system(size: 13))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.12)))
                    }
                }
            }
            Button("取消") { skillCard = nil }.foregroundColor(.gray)
            Spacer()
        }
        .padding(18)
    }

    private func targetSheet(_ card: Card) -> some View {
        VStack(spacing: 10) {
            Text("选目标").font(.system(size: 17, weight: .bold))
            ForEach(Array(snap.players.enumerated()), id: \.offset) { i, p in
                if !p.isMe && !p.dead {
                    Button {
                        let idx = skillHandIndex
                        let si = targetSkillIndex
                        targetCard = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            client.sendPlay(handIndex: idx, skillIndex: si, target: i)
                        }
                    } label: {
                        HStack {
                            Circle().fill(avatarColors[p.colorIndex % avatarColors.count])
                                .frame(width: 24, height: 24)
                                .overlay(Text(String(p.name.prefix(1))).font(.system(size: 11, weight: .bold)).foregroundColor(.white))
                            Text(p.name).font(.system(size: 14, weight: .semibold))
                            Spacer()
                            Text("\(p.hp)/\(p.maxHp)").foregroundColor(Ink.red).font(.system(size: 12, weight: .bold))
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.12)))
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            Button("取消") { targetCard = nil }.foregroundColor(.gray)
            Spacer()
        }
        .padding(18)
    }

    private var defenseSheet: some View {
        VStack(spacing: 10) {
            if let req = client.prompt {
                Text("被攻击！").font(.system(size: 19, weight: .bold))
                Text("\(req.attackerName) 的【\(req.cardName)】\(req.dmg > 0 ? "打你 \(req.dmg) 点" : "要控你")")
                    .font(.system(size: 13)).foregroundColor(.gray)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(req.validIndexes, id: \.self) { i in
                            if i < snap.hand.count {
                                Button {
                                    let hi = i
                                    client.sendDefend(hi)
                                    client.prompt = nil
                                } label: {
                                    CardFace(card: snap.hand[i], width: 88)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                    }
                }
                .frame(height: 150)
                Button {
                    client.sendDefend(nil)
                    client.prompt = nil
                } label: {
                    Text("不防").font(.system(size: 16, weight: .bold)).foregroundColor(.white)
                        .frame(maxWidth: .infinity).frame(height: 42)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray))
                }
            }
            Spacer()
        }
        .padding(18)
    }
}
