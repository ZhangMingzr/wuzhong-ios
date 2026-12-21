import SwiftUI

// 训练场调试窗口（照安卓 GameActivity.openTraining）
// 只改本局，不动仓库；改完立即生效，AI 照常行动。
struct TrainingPanel: View {
    @ObservedObject var engine: GameEngine
    var onClose: () -> Void

    @State private var tagTarget: Int? = nil
    @State private var pickTarget: Int? = nil
    @State private var renameTarget: Int? = nil
    @State private var renameText = ""
    @State private var hpText: [Int: String] = [:]
    @State private var mxText: [Int: String] = [:]
    @State private var note = ""

    private var panelW: CGFloat { min(760, UIScreen.main.bounds.width * 0.92) }
    private var panelH: CGFloat { UIScreen.main.bounds.height * 0.9 }

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 0) {
                header
                Text("点按钮立即生效；关闭后回到对局，AI 仍按普通逻辑行动。")
                    .font(.system(size: 10.5))
                    .foregroundColor(Ink.dim)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20).padding(.bottom, 8)
                Divider().background(Color.white.opacity(0.12))

                // 卡片区：独立可滚、硬裁剪，绝不让卡片顶到下面的按钮
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 10) {
                        ForEach(engine.players) { p in
                            playerCard(p)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 14)
                }
                .frame(maxHeight: .infinity)
                .clipped()
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [Color(red: 0.102, green: 0.102, blue: 0.133).opacity(0),
                                            Color(red: 0.102, green: 0.102, blue: 0.133).opacity(0.95)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: 14)
                        .allowsHitTesting(false)
                }

                Rectangle().fill(Color.white.opacity(0.10)).frame(height: 1)

                Button {
                    onClose()
                } label: {
                    Text("关闭并回到对局")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity).frame(height: 46)
                        .background(RoundedRectangle(cornerRadius: 9)
                            .fill(LinearGradient(colors: [Color(red: 0.91, green: 0.42, blue: 0.11),
                                                          Color(red: 0.76, green: 0.28, blue: 0.05)],
                                                 startPoint: .top, endPoint: .bottom)))
                }
                .buttonStyle(PlainButtonStyle())
                .padding(.horizontal, 18).padding(.vertical, 10)
            }
            .frame(width: panelW, height: panelH)
            .background(Color(red: 0.102, green: 0.102, blue: 0.133).opacity(0.98))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.12), lineWidth: 1))

            if let i = tagTarget, i < engine.players.count {
                TagPanel(player: engine.players[i], onChanged: { refresh() },
                         onClose: { tagTarget = nil; refresh() })
            }
            if let i = pickTarget, i < engine.players.count {
                PickPanel(player: engine.players[i], onPick: { c in
                    engine.players[i].hand.append(c)
                    engine.log("训练场：给 \(engine.players[i].name) 加了「\(c.name)」")
                    refresh()
                }, onClose: { pickTarget = nil; refresh() })
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 10) {
            RoundedRectangle(cornerRadius: 2)
                .fill(Color(red: 0.91, green: 0.42, blue: 0.11))
                .frame(width: 4, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text("训练场").font(.system(size: 18, weight: .heavy)).foregroundColor(Ink.paper)
                Text("调试模式 · 只改本局，不动仓库").font(.system(size: 10)).foregroundColor(Ink.dim)
            }
            Spacer()
            if !note.isEmpty {
                Text(note).font(.system(size: 10)).foregroundColor(Ink.gold)
            }
            Button { onClose() } label: {
                Text("✕").font(.system(size: 15, weight: .bold)).foregroundColor(Ink.dim)
                    .frame(width: 30, height: 30)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 6)
    }

    private func playerCard(_ p: Player) -> some View {
        let idx = p.index
        return VStack(alignment: .leading, spacing: 0) {
            // 标题行：色条 + 名字 + 血量手牌
            HStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(p.isAI ? Color(red: 0.88, green: 0.25, blue: 0.27) : Color(red: 0.16, green: 0.50, blue: 0.73))
                    .frame(width: 4, height: 24)
                VStack(alignment: .leading, spacing: 1) {
                    Text((p.isAI ? "[AI] " : "[你] ") + p.name)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Ink.paper)
                    Text("HP \(p.hp)/\(p.maxHp)   手牌 \(p.hand.count)")
                        .font(.system(size: 10))
                        .foregroundColor(Ink.dim)
                }
                .padding(.leading, 9)
                Spacer()
                if !p.alive {
                    chip("已死亡", Color(red: 0.88, green: 0.25, blue: 0.27))
                } else if p.controlled {
                    chip("被控" + (p.ctrlTurns > 0 ? "\(p.ctrlTurns)回合" : ""), Color(red: 0.5, green: 0.36, blue: 0.72))
                }
            }

            // 状态行
            Text(stateLine(p))
                .font(.system(size: 10))
                .foregroundColor(stateLine(p).hasSuffix("正常") ? Ink.dim.opacity(0.7) : Color(red: 0.722, green: 0.784, blue: 0.863))
                .padding(.horizontal, 7).padding(.vertical, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.10)))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white.opacity(0.13), lineWidth: 1))
                .padding(.top, 8)

            // 血量 / 上限
            HStack(spacing: 6) {
                Text("血量").font(.system(size: 11)).foregroundColor(Ink.dim).frame(width: 26, alignment: .leading)
                field(idx: idx, text: hpBinding(idx, fallback: p.hp), w: 52)
                act("设定", Color(red: 0.17, green: 0.44, blue: 0.66), w: 52) {
                    if let v = Int(hpText[idx] ?? "") {
                        engine.players[idx].hp = max(0, min(engine.players[idx].maxHp, v))
                        engine.players[idx].dead = engine.players[idx].hp <= 0
                        note = engine.players[idx].dead ? "\(p.name) 血量 0，仍是死亡状态" : "\(p.name) 血量改成 \(engine.players[idx].hp)，已复活"
                    } else { note = "血量要填数字" }
                    refresh()
                }
                Text("上限").font(.system(size: 11)).foregroundColor(Ink.dim).frame(width: 26, alignment: .leading)
                field(idx: idx, text: mxBinding(idx, fallback: p.maxHp), w: 52)
                act("设定", Color(red: 0.17, green: 0.44, blue: 0.66), w: 52) {
                    if let v = Int(mxText[idx] ?? ""), v >= 1 {
                        engine.players[idx].maxHp = v
                        if engine.players[idx].hp > v { engine.players[idx].hp = v }
                        note = "\(p.name) 血上限改成 \(v)"
                    } else { note = "上限至少 1" }
                    refresh()
                }
            }
            .padding(.top, 9)

            // 动作按钮：3 列铺满
            VStack(spacing: 4) {
                HStack(spacing: 6) {
                    act("标签", Color(red: 0.42, green: 0.31, blue: 0.66)) { tagTarget = idx }
                    act("改名", Color(red: 0.29, green: 0.35, blue: 0.54)) {
                        renameTarget = idx; renameText = p.name
                    }
                    act("加牌", Color(red: 0.17, green: 0.44, blue: 0.66)) { pickTarget = idx }
                }
                HStack(spacing: 6) {
                    act("杀死", Color(red: 0.62, green: 0.19, blue: 0.19)) {
                        engine.players[idx].dead = true
                        engine.players[idx].hp = 0
                        note = "\(p.name) 被杀死"
                        refresh()
                    }
                    act("删牌", Color(red: 0.22, green: 0.27, blue: 0.34)) {
                        if let c = engine.players[idx].hand.popLast() {
                            engine.discard.append(c)
                            note = "删掉一张「\(c.name)」"
                        } else { note = "\(p.name) 手上没牌" }
                        refresh()
                    }
                    Spacer().frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 8)

            if renameTarget == idx {
                HStack(spacing: 6) {
                    TextField("新名字", text: $renameText)
                        .textFieldStyle(PlainTextFieldStyle())
                        .font(.system(size: 13))
                        .foregroundColor(Ink.paper)
                        .padding(.horizontal, 8).frame(height: 36)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.45)))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white.opacity(0.15), lineWidth: 1))
                    act("改", Color(red: 0.17, green: 0.44, blue: 0.66), w: 60) {
                        let n = renameText.trimmingCharacters(in: .whitespaces)
                        if n.isEmpty { note = "名字不能空着" }
                        else {
                            engine.players[idx].name = String(n.prefix(12))
                            note = "改好了：\(engine.players[idx].name)"
                            renameTarget = nil
                        }
                        refresh()
                    }
                }
                .padding(.top, 6)
            }
        }
        .padding(.horizontal, 13).padding(.vertical, 11)
        .background(RoundedRectangle(cornerRadius: 13)
            .fill(LinearGradient(colors: [Color(red: 0.071, green: 0.110, blue: 0.161),
                                          Color(red: 0.047, green: 0.075, blue: 0.114)],
                                 startPoint: .top, endPoint: .bottom)))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color(red: 0.663, green: 0.776, blue: 0.910).opacity(0.20), lineWidth: 1))
    }

    // MARK: 小组件

    private func chip(_ t: String, _ c: Color) -> some View {
        Text(t)
            .font(.system(size: 9, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(RoundedRectangle(cornerRadius: 4).fill(c.opacity(0.55)))
    }

    private func field(idx: Int, text: Binding<String>, w: CGFloat) -> some View {
        TextField("", text: text)
            .keyboardType(.numberPad)
            .textFieldStyle(PlainTextFieldStyle())
            .font(.system(size: 13))
            .multilineTextAlignment(.center)
            .foregroundColor(Ink.paper)
            .frame(width: w, height: 32)
            .background(RoundedRectangle(cornerRadius: 5).fill(Color.black.opacity(0.42)))
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.white.opacity(0.14), lineWidth: 1))
    }

    private func act(_ t: String, _ c: Color, w: CGFloat? = nil, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(t)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .frame(maxWidth: w == nil ? .infinity : nil)
                .frame(width: w, height: 34)
                .background(RoundedRectangle(cornerRadius: 7).fill(c))
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func hpBinding(_ idx: Int, fallback: Int) -> Binding<String> {
        Binding(get: { hpText[idx] ?? "\(fallback)" },
                set: { hpText[idx] = $0 })
    }
    private func mxBinding(_ idx: Int, fallback: Int) -> Binding<String> {
        Binding(get: { mxText[idx] ?? "\(fallback)" },
                set: { mxText[idx] = $0 })
    }

    private func refresh() {
        engine.pushState(force: true)
    }

    private func stateLine(_ p: Player) -> String {
        var t: [String] = []
        if p.virus > 0 { t.append("新冠") }
        if p.dot > 0 { t.append("红笔\(p.dotVal)") }
        if p.sleep { t.append("睡眠") }
        if p.immunoMagic > 0 { t.append("魔免\(p.immunoMagic)") }
        if p.maskMagic > 0 { t.append("口罩防魔") }
        if p.roundInvincible { t.append("无敌") }
        if p.controlled { t.append("被控") }
        if p.immuneControl { t.append("免控") }
        if p.dmgMul > 1 { t.append("伤害×2") }
        if p.permPhysBlock > 0 { t.append("永久防御+\(p.permPhysBlock)") }
        if p.bonusDmg > 0 { t.append("伤害+\(p.bonusDmg)") }
        if p.reflectAllMagic > 0 { t.append("屁\(p.reflectAllMagic)") }
        if p.curseSlideLeft > 0 { t.append("滑飞\(p.curseSlideLeft)") }
        if p.dodgeCount > 0 { t.append("闪避\(p.dodgeCount)") }
        if p.spyLeft > 0 { t.append("伪装\(p.spyLeft)") }
        if p.snowmanLeft > 0 { t.append("雪人\(p.snowmanLeft)") }
        if p.keepWarm > 0 { t.append("保暖\(p.keepWarm)") }
        if p.slipLeft > 0 { t.append("滑倒\(p.slipLeft)") }
        if p.physBlock > 0 { t.append("防御+\(p.physBlock)") }
        if !p.hate.isEmpty { t.append("集火") }
        if p.xiangyu { t.append("项羽") }
        return t.isEmpty ? "状态 · 正常" : "状态 · " + t.joined(separator: "  ")
    }
}

// 标签面板（照安卓 openTzTags：回合数 + 22 格 + 已激活可点改/× 删）
struct TagPanel: View {
    let player: Player
    var onChanged: () -> Void
    var onClose: () -> Void

    @State private var turns = "3"

    private let allTags = ["新冠", "红笔", "睡觉", "被控", "滑飞", "免魔",
                           "口罩防魔", "无敌", "闪避", "免控", "复活", "伪装",
                           "雪人", "保暖", "集火", "滑倒", "屁", "防御+",
                           "永久防御+", "伤害+", "伤害×2", "死亡"]

    var body: some View {
        ZStack {
            Color.black.opacity(0.5).ignoresSafeArea()
            VStack(spacing: 0) {
                HStack(alignment: .top, spacing: 10) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(red: 0.42, green: 0.31, blue: 0.66))
                        .frame(width: 4, height: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("给 \(player.name) 加/清标签").font(.system(size: 16, weight: .heavy)).foregroundColor(Ink.paper)
                        Text("点格子加上去（用上面的回合数）· 已激活点 × 删掉").font(.system(size: 10)).foregroundColor(Ink.dim)
                    }
                    Spacer()
                    Button { onClose() } label: {
                        Text("✕").font(.system(size: 14, weight: .bold)).foregroundColor(Ink.dim).frame(width: 28, height: 28)
                    }.buttonStyle(PlainButtonStyle())
                }
                .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 8)

                HStack(spacing: 8) {
                    Text("回合").font(.system(size: 11)).foregroundColor(Ink.dim)
                    TextField("3", text: $turns)
                        .keyboardType(.numberPad)
                        .textFieldStyle(PlainTextFieldStyle())
                        .font(.system(size: 13)).multilineTextAlignment(.center)
                        .foregroundColor(Ink.paper)
                        .frame(width: 56, height: 32)
                        .background(RoundedRectangle(cornerRadius: 5).fill(Color.black.opacity(0.42)))
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.white.opacity(0.14), lineWidth: 1))
                    Text("被控 / 红笔 / 免魔 / 集火 / 防御+ / 伤害+ 都按这个数")
                        .font(.system(size: 9.5)).foregroundColor(Ink.dim)
                    Spacer()
                }
                .padding(.horizontal, 18).padding(.bottom, 8)

                Divider().background(Color.white.opacity(0.12))

                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 6), spacing: 5) {
                        ForEach(allTags, id: \.self) { t in
                            Button { tap(t) } label: {
                                Text(t)
                                    .font(.system(size: 11.5, weight: isOn(t) ? .bold : .regular))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity).frame(height: 34)
                                    .background(RoundedRectangle(cornerRadius: 7)
                                        .fill(isOn(t) ? Color(red: 0.18, green: 0.48, blue: 0.77)
                                                      : Color(red: 0.22, green: 0.27, blue: 0.34)))
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    .padding(14)
                }

                Text("已激活 · 点 × 删掉这一个").font(.system(size: 10)).foregroundColor(Ink.dim.opacity(0.7))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 18).padding(.bottom, 4)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(allTags.filter { isOn($0) }, id: \.self) { t in
                            HStack(spacing: 4) {
                                Text(t).font(.system(size: 11.5)).foregroundColor(.white)
                                Button { tap(t) } label: {
                                    Text("×").font(.system(size: 13, weight: .bold)).foregroundColor(.white)
                                }.buttonStyle(PlainButtonStyle())
                            }
                            .padding(.horizontal, 9).frame(height: 30)
                            .background(RoundedRectangle(cornerRadius: 7).fill(Color(red: 0.18, green: 0.48, blue: 0.77)))
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 3)
                }
                .frame(height: 38)

                Button { onClose() } label: {
                    Text("完成")
                        .font(.system(size: 15, weight: .bold)).foregroundColor(.white)
                        .frame(maxWidth: .infinity).frame(height: 44)
                        .background(RoundedRectangle(cornerRadius: 9).fill(Color(red: 0.18, green: 0.48, blue: 0.77)))
                }
                .buttonStyle(PlainButtonStyle())
                .padding(.horizontal, 18).padding(.vertical, 10)
            }
            .frame(width: min(620, UIScreen.main.bounds.width * 0.84), height: UIScreen.main.bounds.height * 0.9)
            .background(Color(red: 0.102, green: 0.102, blue: 0.133).opacity(0.98))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.12), lineWidth: 1))
        }
    }

    private var n: Int { max(1, Int(turns) ?? 3) }

    private func isOn(_ t: String) -> Bool {
        switch t {
        case "新冠": return player.virus > 0
        case "红笔": return player.dot > 0
        case "睡觉": return player.sleep
        case "被控": return player.controlled
        case "免魔": return player.immunoMagic > 0
        case "口罩防魔": return player.maskMagic > 0
        case "无敌": return player.roundInvincible
        case "免控": return player.immuneControl
        case "复活": return player.deathsave || player.reviveOnce
        case "集火": return !player.hate.isEmpty
        case "屁": return player.reflectAllMagic > 0
        case "永久防御+": return player.permPhysBlock > 0
        case "伤害+": return player.bonusDmg > 0
        case "伤害×2": return player.dmgMul > 1
        case "滑飞": return player.curseSlideLeft > 0
        case "闪避": return player.dodgeCount > 0
        case "伪装": return player.spyLeft > 0
        case "雪人": return player.snowmanLeft > 0
        case "保暖": return player.keepWarm > 0
        case "滑倒": return player.slipLeft > 0
        case "防御+": return player.physBlock > 0
        case "死亡": return !player.alive
        default: return false
        }
    }

    private func tap(_ t: String) {
        switch t {
        case "新冠": player.virus = isOn(t) ? 0 : n
        case "红笔":
            player.dot = isOn(t) ? 0 : n
            player.dotVal = 1
        case "睡觉": player.sleep.toggle()
        case "被控":
            player.controlled.toggle()
            player.ctrlTurns = player.controlled ? n : 0
        case "免魔": player.immunoMagic = isOn(t) ? 0 : n
        case "口罩防魔": player.maskMagic = isOn(t) ? 0 : n
        case "无敌": player.roundInvincible.toggle()
        case "免控": player.immuneControl.toggle()
        case "复活":
            if isOn(t) { player.deathsave = false; player.reviveOnce = false }
            else { player.deathsave = true }
        case "集火":
            if isOn(t) { player.hate.removeAll() } else { for i in 0..<6 where i != player.index { player.hate[i] = n } }
        case "屁": player.reflectAllMagic = isOn(t) ? 0 : n
        case "永久防御+": player.permPhysBlock = isOn(t) ? 0 : n
        case "伤害+": player.bonusDmg = isOn(t) ? 0 : n
        case "伤害×2": player.dmgMul = isOn(t) ? 1 : 2
        case "滑飞": player.curseSlideLeft = isOn(t) ? 0 : n
        case "闪避": player.dodgeCount = isOn(t) ? 0 : n
        case "伪装": player.spyLeft = isOn(t) ? 0 : n
        case "雪人": player.snowmanLeft = isOn(t) ? 0 : n
        case "保暖": player.keepWarm = isOn(t) ? 0 : n
        case "滑倒": player.slipLeft = isOn(t) ? 0 : n
        case "防御+": player.physBlock = isOn(t) ? 0 : n
        case "死亡":
            if player.alive { player.dead = true; player.hp = 0 }
            else { player.dead = false; player.hp = player.maxHp }
        default: break
        }
        onChanged()
    }
}

// 自选加牌（照安卓 openTzPick：贴图网格，点一张进手牌）
struct PickPanel: View {
    let player: Player
    var onPick: (Card) -> Void
    var onClose: () -> Void
    @State private var q = ""

    private var list: [Card] {
        let pool = CardDB.pool.filter { !q.isEmpty ? $0.name.contains(q) : true }
        return pool
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.5).ignoresSafeArea()
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("给 \(player.name) 加牌").font(.system(size: 16, weight: .heavy)).foregroundColor(Ink.paper)
                        Text("点一张就进手牌，可以连点").font(.system(size: 10)).foregroundColor(Ink.dim)
                    }
                    Spacer()
                    Button { onClose() } label: {
                        Text("✕").font(.system(size: 14, weight: .bold)).foregroundColor(Ink.dim).frame(width: 28, height: 28)
                    }.buttonStyle(PlainButtonStyle())
                }
                .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 6)

                TextField("搜牌名", text: $q)
                    .textFieldStyle(PlainTextFieldStyle())
                    .font(.system(size: 13))
                    .foregroundColor(Ink.paper)
                    .padding(.horizontal, 10).frame(height: 34)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Color.black.opacity(0.42)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.white.opacity(0.14), lineWidth: 1))
                    .padding(.horizontal, 18).padding(.bottom, 8)

                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
                        ForEach(list) { c in
                            Button { onPick(c) } label: {
                                CardFace(card: c, width: 62)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    .padding(14)
                }

                Button { onClose() } label: {
                    Text("完成")
                        .font(.system(size: 15, weight: .bold)).foregroundColor(.white)
                        .frame(maxWidth: .infinity).frame(height: 44)
                        .background(RoundedRectangle(cornerRadius: 9).fill(Color(red: 0.18, green: 0.48, blue: 0.77)))
                }
                .buttonStyle(PlainButtonStyle())
                .padding(.horizontal, 18).padding(.vertical, 10)
            }
            .frame(width: min(680, UIScreen.main.bounds.width * 0.86), height: UIScreen.main.bounds.height * 0.78)
            .background(Color(red: 0.102, green: 0.102, blue: 0.133).opacity(0.98))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.12), lineWidth: 1))
        }
    }
}
