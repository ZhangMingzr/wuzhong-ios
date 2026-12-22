import SwiftUI
import UIKit

// 对局界面：照安卓 GameActivity 的竖屏结构——顶部对手横排、中间战场与日志、底部自己面板与手牌
struct BattleView: View {
    @ObservedObject var engine: GameEngine
    // 由外层（主菜单 overlay）注入退出回调；未注入时回退到系统 dismiss（NavigationLink/sheet 场景）
    var onExit: (() -> Void)? = nil
    @Environment(\.presentationMode) var presentation

    @State private var skillPickCard: Card? = nil
    @State private var skillPickIndex: Int = -1
    @State private var targetPickCard: Card? = nil
    @State private var targetSkillIndex: Int = -1
    @State private var showQuitConfirm = false
    @State private var showPause = false
    @State private var showWarehouse = false
    @State private var snowTick = 0
    @State private var showTraining = false
    @State private var showUpdateNote = false
    @State private var debugPlayer: Player? = nil
    @State private var didSettle = false
    @State private var settleLines: [String] = []
    @State private var settleOpen = true
    @State private var fromBag: [String] = []
    @AppStorage("strong_fx") private var strongFx: Bool = false
    @AppStorage("card_anim") private var cardAnim: Bool = false
    @AppStorage("fx_master") private var fxMaster: Bool = true
    @AppStorage("kb_mode") private var kbMode: Bool = false
    @AppStorage("wz_copy_fix") private var copyFixOn: Bool = true
    @State private var keyTick: Int = 0
    @State private var shakeX: CGFloat = 0
    @State private var flash: Double = 0
    @State private var cardSlide: CGFloat = 0
    @State private var popValue: Int = 0
    @State private var popOpacity: Double = 0
    @State private var popScale: CGFloat = 1
    @State private var slashW: CGFloat = 0
    @State private var slashOpacity: Double = 0
    @State private var flyY: CGFloat = 150
    @State private var flyOpacity: Double = 0
    // 进对局入场：淡入 + 轻微放大（对齐安卓 280ms Decelerate）
    @State private var appearDone = false

    var body: some View {
        ZStack {
            background
            if engine.mode == .cold { snowLayer }
            VStack(spacing: 2) {
                opponentRow
                battleZone
                    .frame(maxHeight: .infinity)
                bottomBar
                handRow
            }
            .padding(.horizontal, 8)
            .padding(.top, 4)
            .padding(.bottom, 2)
            .opacity(appearDone ? 1 : 0)
            .scaleEffect(appearDone ? 1 : 0.985)
            .offset(x: shakeX)

            Color(red: 0.85, green: 0.2, blue: 0.15).opacity(flash).edgesIgnoringSafeArea(.all).allowsHitTesting(false)

            // 伤害飘字
            Text("-\(popValue)")
                .font(.system(size: 36, weight: .heavy, design: .rounded))
                .foregroundColor(Color(red: 1, green: 0.3, blue: 0.25))
                .shadow(color: .black.opacity(0.8), radius: 3, y: 2)
                .scaleEffect(popScale)
                .opacity(popOpacity)
                .offset(y: -30)
                .allowsHitTesting(false)

            // 挥砍白光
            Capsule()
                .fill(LinearGradient(colors: [.white.opacity(0), .white, .white.opacity(0)],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(width: slashW, height: 5)
                .rotationEffect(.degrees(-16))
                .opacity(slashOpacity)
                .allowsHitTesting(false)

            // 攻击牌飞向目标
            if flyOpacity > 0, let c = engine.battleCard {
                CardFace(card: c, width: 58)
                    .rotationEffect(.degrees(-8))
                    .offset(y: flyY)
                    .opacity(flyOpacity)
                    .allowsHitTesting(false)
            }

            if engine.gameOver { gameOverLayer }
        }
        .onChange13(of: engine.attackTick) { _ in
            slashW = 40
            slashOpacity = 0.9
            withAnimation(.easeOut(duration: 0.26)) { slashW = 320; slashOpacity = 0 }
            flyY = 150
            flyOpacity = 1
            withAnimation(.easeIn(duration: 0.3)) { flyY = -110; flyOpacity = 0 }
        }
        .onChange13(of: engine.hitFlash) { dmg in
            popValue = dmg
            popOpacity = 1
            popScale = 1.35
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { popScale = 1 }
            withAnimation(.easeOut(duration: 0.75)) { popOpacity = 0 }
            guard strongFx, fxMaster else { return }
            flash = min(0.38, 0.12 + Double(dmg) * 0.05)
            withAnimation(.linear(duration: 0.05)) { shakeX = dmg >= 3 ? 10 : 6 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                withAnimation(.linear(duration: 0.05)) { shakeX = dmg >= 3 ? -8 : -5 }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                withAnimation(.linear(duration: 0.06)) { shakeX = 0 }
                withAnimation(.easeOut(duration: 0.28)) { flash = 0 }
            }
        }
        .onChange13(of: engine.battleCard?.id) { _ in
            if let c = engine.battleCard { playCardSound(c) }
            guard cardAnim, fxMaster else { return }
            cardSlide = 70
            withAnimation(.spring(response: 0.34, dampingFraction: 0.72)) { cardSlide = 0 }
        }
        .navigationBarHidden(true)
        .overlay13 { promptLayer }
        .overlay13 { debugLayer }
        .overlay13 { if showPause { pauseWindow } }
        .overlay13 {
            if showTraining {
                TrainingPanel(engine: engine, onClose: { showTraining = false })
            }
        }
        .onAppear {
            // 安卓：从主菜单进训练场，落地就直接开调试面板
            if engine.training { showTraining = true }
            // 进对局入场：淡入 + 轻微放大
            withAnimation(.easeOut(duration: 0.28)) { appearDone = true }
        }
        .overlay13 { if showWarehouse { warehouseWindow } }
        .overlay13 { if let info = engine.enemyHand { enemyHandWindow(info) } }
        .sheet(isPresented: $showUpdateNote) { UpdateNoticeView().frame(maxWidth: .infinity, maxHeight: .infinity).background(Ink.bg.edgesIgnoringSafeArea(.all)) }
    }

    // 选技能 / 选目标 / 防御：改成战场内浮层，位置跟安卓一样在牌区上方，不弹系统页
    private var promptLayer: some View {
        Group {
            if let card = skillPickCard {
                panel { skillSheet(card: card) }
            } else if let card = targetPickCard {
                panel { targetSheet(card: card) }
            } else if let req = engine.defenseRequest {
                panel { defenseSheet(req: req) }
            }
        }
    }

    private func panel<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ZStack {
            Color.black.opacity(0.5).edgesIgnoringSafeArea(.all)
            content()
                .frame(width: 520)
                .frame(maxHeight: 330)
                .background(Ink.bg.opacity(0.97))
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.14), lineWidth: 1))
        }
    }

    // 路灯照亮 / 显卡偷看：摊开对方一手牌（牌面贴图横向滚动，标题按出牌名区分）
    private func enemyHandWindow(_ info: EnemyHandInfo) -> some View {
        ZStack {
            Color.black.opacity(0.8).edgesIgnoringSafeArea(.all)
                .onTapGesture { engine.enemyHand = nil }
            VStack(alignment: .leading, spacing: 10) {
                Text(info.title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Color(red: 1.0, green: 0.77, blue: 0.42))
                if info.cards.isEmpty {
                    Text("对方手上没牌").foregroundColor(Ink.paper).padding(.vertical, 20)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(info.cards) { c in
                                if let ui = Art.ui(CardDB.assetName(c.id)) {
                                    Image(uiImage: ui)
                                        .resizable().scaledToFit()
                                        .frame(width: 72, height: 104)
                                        .cornerRadius(6)
                                } else {
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(Ink.bg2).frame(width: 72, height: 104)
                                }
                            }
                        }
                    }
                }
                HStack {
                    Spacer()
                    Button { engine.enemyHand = nil } label: {
                        Text("关闭").font(.system(size: 14)).foregroundColor(Ink.paper)
                            .padding(.horizontal, 16).padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.08)))
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: 560)
            .background(LinearGradient(colors: [Color(red: 0.07, green: 0.20, blue: 0.30),
                                                Color(red: 0.04, green: 0.09, blue: 0.15)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing))
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color(red: 0.36, green: 0.68, blue: 0.89), lineWidth: 1))
        }
    }

    private var debugLayer: some View {
        Group {
            if let p = debugPlayer {
                ZStack {
                    Color.black.opacity(0.5).edgesIgnoringSafeArea(.all).onTapGesture { debugPlayer = nil }
                    UnitDebugView(engine: engine, player: p)
                        .background(Ink.bg)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
            }
        }
    }

    // MARK: 背景

    private var background: some View {
        ZStack {
            Color(red: 0.059, green: 0.059, blue: 0.102).edgesIgnoringSafeArea(.all)
            if bgAsset == "snowfield" {
                SnowFieldBg()
            } else if !bgAsset.isEmpty, let ui = Art.ui(bgAsset) {
                Image(uiImage: ui).resizable().scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            }
            LinearGradient(colors: [Color.black.opacity(0.78), .clear],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 130)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            LinearGradient(colors: [Color.black.opacity(0.88), .clear],
                           startPoint: .bottom, endPoint: .top)
                .frame(height: 180)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .edgesIgnoringSafeArea(.all)
    }

    // 战场底图：照安卓 GameActivity，各模式用各自战场贴图（跟主菜单底图完全分开）
    private var bgAsset: String {
        if let b = engine.packRef?.bgAsset, !b.isEmpty { return b }
        switch engine.mode {
        case .cold: return "snowfield"          // 极寒：代码画的雪地
        case .field: return "grass_bg"
        case .volley: return "volley_bg"
        case .chaos: return "warehouse_bg"
        case .qin: return "qin_bg"
        case .sanguo: return "sanguo_bg"
        case .meeting: return "meeting_bg"
        case .river: return "river_field"
        default: return ""
        }
    }

    // MARK: 对手

    // 顶部头像条：照安卓 renderPlayers（自己排第一、46×46 头像框、轮到谁给金框、56×10 血条、hp/max 文字、状态标签）
    private func exitBattle() {
        // 退出前落盘残局：训练场/联机/已结算的局不存（对齐安卓 persistResume）
        engine.enemyHand = nil
        if !engine.training && engine.remoteSeats.isEmpty && !engine.gameOver {
            engine.autoSave()
        }
        if let onExit = onExit { onExit() }
        else { presentation.wrappedValue.dismiss() }
    }

    private var opponentRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                ForEach(engine.players) { p in
                    playerCell(p)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .frame(maxHeight: 150)
    }

    private func hpColor(_ p: Player) -> Color {
        let me = engine.players[0]
        if p.index == 0 { return Color(red: 0.204, green: 0.596, blue: 0.859) }        // #3498DB
        if engine.mode == .qin {
            let qinAlive = engine.players.contains { $0.team == "qin" && $0.alive && $0.index == 2 }
            if let t = p.team, t == me.team, qinAlive { return Color(red: 0.153, green: 0.682, blue: 0.376) }  // #27AE60
            return Color(red: 0.914, green: 0.271, blue: 0.376)                        // #E94560
        }
        if engine.mode == .sanguo {
            let allied = (p.team == "shu" && me.team == "wu") || (p.team == "wu" && me.team == "shu")
            if allied { return Color(red: 0.153, green: 0.682, blue: 0.376) }
            return Color(red: 0.914, green: 0.271, blue: 0.376)
        }
        return Color(red: 0.914, green: 0.271, blue: 0.376)
    }

    private func playerCell(_ p: Player) -> some View {
        let isTurn = !engine.gameOver && engine.turnIdx == p.index
        let equipTags = p.equips.filter { eq in
            if eq.id == "qishui" || eq.id == "wuzhongqiqi" { return false }
            if eq.skillList.contains { $0.eq == "physBlock1" || $0.eq == "physBlock2" } { return false }
            return true
        }
        return VStack(spacing: 0.5) {
            // 头像：46×46 框，轮到谁出牌就套金圈（安卓 turnRing 0xFFFFB038）
            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(isTurn ? Color(red: 1, green: 0.69, blue: 0.22).opacity(0.13) : Color.clear)
                avatarBit(p, size: p.isAI ? 32 : 34)
            }
            .frame(width: 46, height: 46)
            .overlay(RoundedRectangle(cornerRadius: 6)
                .strokeBorder(isTurn ? Color(red: 1, green: 0.69, blue: 0.22) : Color.clear, lineWidth: 1.5))

            Text(p.name)
                .font(.system(size: 12))
                .foregroundColor(.white)
                .lineLimit(1)
                .frame(maxWidth: 110)
                .opacity(p.alive ? 1 : 0.5)

            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 0).fill(Color(red: 0.2, green: 0.2, blue: 0.2))
                RoundedRectangle(cornerRadius: 0).fill(hpColor(p))
                    .frame(width: CGFloat(56) * p.hpRatio)
            }
            .frame(width: 56, height: 10)

            Text("\(max(0, p.hp))/\(p.maxHp)")
                .font(.system(size: 10))
                .foregroundColor(hpColor(p))

            // 三国阵营标签：晋 / 诸侯 / 蜀魏吴
            if engine.mode == .sanguo {
                if p.jin { tag("晋", Color(red: 0.945, green: 0.769, blue: 0.059)) }
                else if p.zhuhou { tag("诸侯", Color(red: 0.557, green: 0.266, blue: 0.678)) }
                else if let t = p.team {
                    switch t {
                    case "shu": tag("蜀", Color(red: 0.153, green: 0.682, blue: 0.376))
                    case "wei": tag("魏", Color(red: 0.161, green: 0.502, blue: 0.757))
                    case "wu": tag("吴", Color(red: 0.753, green: 0.224, blue: 0.173))
                    default: tag(t, Color.gray)
                    }
                }
            }
            if p.controlled {
                tag((p.coldControl ? "冻手" : "被控") + (p.ctrlTurns > 0 ? "\(p.ctrlTurns)回合" : ""), Color(red: 0.914, green: 0.271, blue: 0.376))
            }
            if p.curseSlideLeft > 0 { tag("滑飞\(p.curseSlideLeft)", Color(red: 0.557, green: 0.266, blue: 0.678)) }
            if p.deathsave || p.qinRevived { tag("复活", Color(red: 0.153, green: 0.682, blue: 0.376)) }
            if p.bonusDmg > 0 { tag("伤害+\(p.bonusDmg)", Color(red: 0.945, green: 0.769, blue: 0.059)) }
            if p.virus > 0 { tag("病毒", Color(red: 0.557, green: 0.266, blue: 0.678)) }
            if engine.isHated(p) { tag("集火\(engine.hateTurnsLeft())", Color(red: 1.0, green: 0.341, blue: 0.133)) }
            if p.dot > 0 { tag("红笔\(p.dotVal)", Color(red: 0.902, green: 0.494, blue: 0.133)) }
            if p.reflectAllMagic > 0 { tag("屁\(p.reflectAllMagic)", Color(red: 0.608, green: 0.349, blue: 0.714)) }
            if p.dodgeCount > 0 { tag("闪避", Color(red: 0.204, green: 0.596, blue: 0.859)) }
            if p.roundInvincible { tag("无敌", Color(red: 0.102, green: 0.737, blue: 0.612)) }
            if p.immunoMagic > 0 { tag("免魔\(p.immunoMagic)", Color(red: 0.180, green: 0.525, blue: 0.757)) }
            if p.headphoneMagic > 0 { tag("免魔\(p.headphoneMagic)", Color(red: 0.161, green: 0.502, blue: 0.757)) }
            if p.maskMagic > 0 { tag("口罩防魔", Color(red: 0.086, green: 0.627, blue: 0.522)) }
            if engine.mode == .cold, p.snowmanLeft > 0 { tag("雪人\(p.snowmanLeft)", Color(red: 0.365, green: 0.678, blue: 0.886)) }
            ForEach(equipTags) { eq in
                tag(eq.name, Color(red: 0.180, green: 0.800, blue: 0.443))
            }
            if p.physBlock > 0 { tag("防御+\(p.physBlock)", Color(red: 0.180, green: 0.800, blue: 0.443)) }
            if p.permPhysBlock > 0 { tag("永久防御+\(p.permPhysBlock)", Color(red: 0.086, green: 0.627, blue: 0.522)) }
            if p.dmgMul > 1 { tag("伤害×2", Color(red: 0.902, green: 0.494, blue: 0.133)) }
            if p.revivedKing { tag("复活", Color(red: 0.153, green: 0.682, blue: 0.376)) }
            if p.spyLeft > 0 { tag("伪装\(p.spyLeft)", Color(red: 0.608, green: 0.349, blue: 0.714)) }
            if p.slipLeft > 0 { tag("滑倒\(p.slipLeft)", Color(red: 0.902, green: 0.494, blue: 0.133)) }
            if p.muscleArmed { tag("练肌肉", Color(red: 0.945, green: 0.769, blue: 0.059)) }
            if let tb = p.tauntBy, let tgt = engine.players.first(where: { $0.index == tb }), tgt.alive {
                tag("恶心", Color(red: 1.0, green: 0.439, blue: 0.263))
            }
            if p.sleep { tag("睡觉", Color(red: 0.204, green: 0.596, blue: 0.859)) }
            if p.immuneControl { tag("免控", Color(red: 0.153, green: 0.682, blue: 0.376)) }
            if p.xiangyu { tag("项羽", Color(red: 0.902, green: 0.494, blue: 0.133)) }
            if !p.alive { tag("已死亡", Color(red: 0.914, green: 0.271, blue: 0.376)) }
        }
        .padding(.horizontal, 6).padding(.vertical, 4)
    }

    private func avatarBit(_ p: Player, size: CGFloat) -> some View {
        Group {
            if p.index == 0 {
                AvatarView(size: size)
            } else {
                aiAvatar(p, size: size)
            }
        }
    }

    // 极寒飘雪（逐帧重绘，跟安卓同一种感觉；iOS 13 没有 Canvas，用 CoreGraphics 层）
    private var snowLayer: some View {
        CGCanvas(tick: snowTick) { c, size in
            let t = Date().timeIntervalSince1970
            c.setFillColor(UIColor.white.withAlphaComponent(0.45).cgColor)
            for i in 0..<56 {
                let seed = Double(i)
                let x = (seed * 97).truncatingRemainder(dividingBy: max(1, Double(size.width)))
                let speed = 16 + (seed * 13).truncatingRemainder(dividingBy: 26)
                let y = ((t * speed) + seed * 57).truncatingRemainder(dividingBy: Double(size.height) + 40) - 20
                let r = 1.2 + (seed * 7).truncatingRemainder(dividingBy: 2.2)
                c.fillEllipse(in: CGRect(x: CGFloat(x), y: CGFloat(y), width: CGFloat(r * 2), height: CGFloat(r * 2)))
            }
        }
        .allowsHitTesting(false)
        .edgesIgnoringSafeArea(.all)
        .tickEvery(38) { snowTick &+= 1 }
    }

    private func statusTags(_ p: Player) -> some View {
        HStack(spacing: 3) {
            if p.controlled { tag("被控", Color(red: 0.62, green: 0.48, blue: 0.85)) }
            if p.virus > 0 { tag("病毒\(p.virus)", Color(red: 0.29, green: 0.78, blue: 0.45)) }
            if p.dot > 0 { tag("红笔\(p.dot)", Color(red: 0.85, green: 0.29, blue: 0.29)) }
            if p.bonusDmg > 0 { tag("+\(p.bonusDmg)攻", Color(red: 1, green: 0.77, blue: 0.42)) }
            if p.sleep { tag("睡眠", Color(red: 0.29, green: 0.85, blue: 0.85)) }
            if let t = p.team {
                tag(t == "min" ? "楚" : "秦", t == "min" ? Color(red: 0.29, green: 0.85, blue: 0.45) : Color(red: 0.85, green: 0.29, blue: 0.29))
            }
            if p.qinKing { tag("修长城", Color(red: 0.9, green: 0.7, blue: 0.3)) }
            if p.xiangyu { tag("项羽", Color(red: 0.95, green: 0.55, blue: 0.2)) }
            if p.skipWall { tag("免修墙", Color(red: 0.5, green: 0.7, blue: 0.95)) }
            if p.qinRevived { tag("已复活", Color(red: 0.6, green: 0.6, blue: 0.6)) }
        }
        .frame(height: 12)
    }

    private func tag(_ t: String, _ c: Color) -> some View {
        Text(t)
            .font(.system(size: 8, weight: .bold))
            .foregroundColor(c)
            .padding(.horizontal, 3)
            .padding(.vertical, 1)
            .background(RoundedRectangle(cornerRadius: 3).fill(c.opacity(0.18)))
    }

    // MARK: 战场

    private var battleZone: some View {
        VStack(spacing: 3) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    if let c = engine.battleCard {
                        CardFace(card: c, width: 79.7 * battleScale)          // 安卓战场牌基准高 120dp
                            .offset(y: cardSlide)
                        if let d = engine.battleDefenseCard {
                            CardFace(card: d, width: 62 * battleScale)
                        }
                    } else {
                        Text(engine.myTurn ? "轮到你了，点下面的牌出" : "等待 \(engine.turnPlayerName) 行动…")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.6))
                    }
                }
                .padding(.horizontal, 24)
                .frame(maxWidth: .infinity)
            }
            .frame(maxHeight: .infinity)

            Text("— 战场 —")
                .font(.system(size: 8))
                .foregroundColor(.white.opacity(0.35))
                .frame(maxWidth: .infinity)
                .frame(height: 12)

            logBox
                .frame(height: 40)
        }
    }


    private var logBox: some View {
        let lines = Array(engine.logLines.suffix(3))
        return VStack(alignment: .leading, spacing: 1) {
            Spacer(minLength: 0)
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.system(size: 10.5))
                    .foregroundColor(.white.opacity(0.82))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 40, alignment: .bottom)
        .clipped()
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(red: 0.063, green: 0.078, blue: 0.118).opacity(0.60))
        )
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.1), lineWidth: 1))
        .onChange13(of: engine.gameOver) { over in
            if over { settleRewards() }
        }
    }

    // MARK: 自己

    private var myPanel: some View {
        let p = engine.me
        return VStack(spacing: 4) {
            HStack(spacing: 6) {
                AvatarView(size: 26)
                Text(p.name)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Color(red: 0.918, green: 0.949, blue: 1))
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.12)).frame(width: 120, height: 10)
                    Capsule().fill(Color(red: 0.29, green: 0.62, blue: 1))
                        .frame(width: 120 * p.hpRatio, height: 10)
                    Text(p.hpText)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.leading, 6)
                }
                Spacer()
                statusTags(p)
            }
            if !p.equips.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(Array(p.equips.enumerated()), id: \.offset) { _, eq in
                            Text("装·" + eq.name)
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(Color(red: 1, green: 0.77, blue: 0.42))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(RoundedRectangle(cornerRadius: 4).fill(Color(red: 1, green: 0.77, blue: 0.42).opacity(0.14)))
                        }
                    }
                }
                .frame(height: 18)
            }
        }
    }

    // MARK: 手牌

    private var cardScale: CGFloat {
        let v = UserDefaults.standard.object(forKey: "wz_card_scale") as? Double ?? 1.0
        return CGFloat(min(1.3, max(0.7, v)))
    }

    private var battleScale: CGFloat {
        let v = UserDefaults.standard.object(forKey: "wz_battle_scale") as? Double ?? 1.0
        return CGFloat(min(1.3, max(0.7, v)))
    }

    private var handRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 5) {
                ForEach(Array(engine.me.hand.enumerated()), id: \.offset) { idx, card in
                    Button {
                        tapCard(index: idx, card: card)
                    } label: {
                        CardFace(card: card, width: 66 * cardScale)
                            .opacity(engine.myTurn ? 1 : 0.55)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
        }
        .frame(height: 66 * 241.0 / 160.0 * cardScale + 10)
    }

    // MARK: 底部按钮（照安卓：右下角一排小键 不出 / 仓库 / 暂停）

    private var bottomBar: some View {
        HStack(spacing: 6) {
            Spacer()
            smallButton("不出(ESC)") { engine.passTurn() }
                .disabled(!engine.myTurn)
                .opacity(engine.myTurn ? 1 : 0.5)
            if !engine.training && !engine.noWare {
                smallButton("仓库(Q)", tint: Color(red: 0.776, green: 0.565, blue: 0.165)) { showWarehouse = true }
            }
            if engine.training {
                smallButton("训练场(T)", tint: Color(red: 0.851, green: 0.420, blue: 0.118)) { showTraining = true }
            }
            smallButton("暂停(P)") { showPause = true }
        }
        .frame(height: 30)
    }

    private func smallButton(_ title: String, tint: Color = .white, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(tint)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(RoundedRectangle(cornerRadius: 7).fill(Color(red: 0.08, green: 0.1, blue: 0.14).opacity(0.85)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.white.opacity(0.16), lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
    }

    // 暂停：照安卓做成浮在对局上的窗口，背后战场保留，不整页盖掉
    private var pauseWindow: some View {
        ZStack {
            Color.black.opacity(0.55).edgesIgnoringSafeArea(.all)
                .onTapGesture { showPause = false }
            VStack(spacing: 12) {
                HStack {
                    Text("暂停").font(.system(size: 18, weight: .heavy)).foregroundColor(Ink.paper)
                    Spacer()
                    Button { showPause = false } label: {
                        Text("✕").font(.system(size: 14, weight: .bold)).foregroundColor(Ink.dim)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                Text("第 \(engine.roundNo) 轮 · \(engine.turnPlayerName)")
                    .font(.system(size: 11)).foregroundColor(Ink.dim)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button { showPause = false } label: {
                    Text("继续打").font(.system(size: 15, weight: .bold)).foregroundColor(.white)
                        .frame(maxWidth: .infinity).frame(height: 42)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(red: 0.94, green: 0.48, blue: 0.09)))
                }
                Button { showPause = false; exitBattle() } label: {
                    Text("退出这局").font(.system(size: 14, weight: .semibold)).foregroundColor(Ink.paper)
                        .frame(maxWidth: .infinity).frame(height: 40)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.1)))
                }
                Button { showPause = false; exitBattle() } label: {
                    Text("存档并退出").font(.system(size: 13)).foregroundColor(Ink.dim)
                }
            }
            .padding(18)
            .frame(width: 300)
            .background(Color(red: 0.102, green: 0.102, blue: 0.133).opacity(0.97))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.14), lineWidth: 1))
        }
    }

    private var warehouseWindow: some View {
        VStack(spacing: 8) {
            Text("仓库（取牌进手）").font(.system(size: 17, weight: .heavy)).foregroundColor(Ink.paper)
                .padding(.top, 8)
            ScrollView {
                FlowGrid13(cells: warehousePool.compactMap { o -> AnyView? in
                    guard let c = CardDB.card(o.id) else { return nil }
                    return AnyView(Button {
                        takeFromBag(c)
                    } label: {
                        VStack(spacing: 2) {
                            CardFace(card: c, width: 70, compact: true)
                            Text("×\(o.count)").font(.system(size: 9)).foregroundColor(Ink.dim)
                        }
                    }
                    .buttonStyle(PlainButtonStyle()))
                }, cols: 6, spacing: 8)
                .padding(10)
            }
            if warehousePool.isEmpty {
                Text("仓库里还没有牌，先去市场买牌或打完一局带牌回来。")
                    .font(.system(size: 11)).foregroundColor(Ink.dim)
            }
            Button { showWarehouse = false } label: {
                Text("关闭").font(.system(size: 13)).foregroundColor(Ink.dim).padding(.bottom, 10)
            }
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: 640, maxHeight: 420)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Ink.bg.opacity(0.98).edgesIgnoringSafeArea(.all))
    }

    private var warehousePool: [OwnedCard] {
        engine.mode == .qin ? CardStore.shared.qinOwned : CardStore.shared.owned
    }

    private func takeFromBag(_ c: Card) {
        guard !engine.noWare else { engine.log("本局禁用仓库"); return }
        let ok = engine.mode == .qin ? CardStore.shared.removeQin(c.id) : CardStore.shared.remove(c.id)
        guard ok else { return }
        engine.players[0].hand.append(c)
        fromBag.append(c.id)
        engine.log("从仓库取出【\(c.name)】")
    }

    // 打完一局：按安卓口径结算（赢才给币、赢才带牌回仓库、取出的牌不回、抽卡+1、段位结算）
    private func settleRewards() {
        guard !didSettle else { return }
        didSettle = true
        let me = engine.players[0]
        let win = engine.winnerName == me.name
        let n = engine.players.count
        var rankPos = 1
        for (i, line) in engine.rankList.enumerated() where line.hasPrefix(me.name) {
            rankPos = i + 1
            break
        }
        var lines: [String] = []
        if engine.training {
            settleLines = ["训练场：不发五中币、不带牌、不结算段位"]
            return
        }

        var coins = 0
        var granted = 0
        switch engine.mode {
        case .qin:
            coins = rankPos == 1 ? 200 : (rankPos == 2 ? 80 : (rankPos == 3 ? 40 : 30))
            AccountStore.shared.addCoins(coins)
            granted = coins
            lines.append("大秦名次：第 \(rankPos) 名，+\(coins) 五中币")
            if win {
                var skip = fromBag
                var got: [String] = []
                for c in me.hand {
                    if let i = skip.firstIndex(of: c.id) { skip.remove(at: i); continue }
                    CardStore.shared.addQin(c.id, 1)
                    got.append(c.name)
                }
                lines.append(got.isEmpty ? "大秦仓库没有新增牌" : "带回大秦仓库 \(got.count) 张牌：" + got.joined(separator: "、"))
            } else {
                lines.append("本局未获胜，手牌没带回")
            }
        case .sanguo:
            if win {
                coins = (n - 1) * 5 * 2
                AccountStore.shared.addCoins(coins)
                granted = coins
                lines.append("+\(coins) 五中币（三国统一，玩法模式双倍）")
                lines.append("三国用的牌池是大秦专属牌，本局手牌不带回仓库")
            } else {
                lines.append("本局没有获得五中币，手牌丢失")
            }
        default:
            if win {
                let base = (n - 1) * 5
                coins = engine.mode == .classic ? base : base * 2
                AccountStore.shared.addCoins(coins)
                granted = coins
                lines.append("+\(coins) 五中币" + (engine.mode == .classic ? "" : "（玩法模式双倍）"))
                var skip = fromBag
                var got: [String] = []
                for c in me.hand {
                    if let i = skip.firstIndex(of: c.id) { skip.remove(at: i); continue }
                    CardStore.shared.add(c.id, 1)
                    got.append(c.name)
                }
                lines.append(got.isEmpty ? "仓库没有新增牌" : "带回仓库 \(got.count) 张牌：" + got.joined(separator: "、"))
                if !fromBag.isEmpty { lines.append("取出的 \(fromBag.count) 张牌不回仓库") }
            } else {
                lines.append("本局没有获得五中币，手牌丢失")
            }
        }

        DrawStore.shared.earn(1)
        lines.append("对局奖励：+1 次抽卡（现有 \(DrawStore.shared.tickets) 次）")

        let before = RankStore.shared.points
        let delta = RankStore.shared.settle(win: win, rank: rankPos, players: n,
                                           mode: engine.mode.rawValue, aiLevel: 1)
        let after = RankStore.shared.points
        let tierBefore = min(RankStore.tiers.count - 1, before / RankStore.seg)
        let tierAfter = min(RankStore.tiers.count - 1, after / RankStore.seg)
        var rl = "段位 \(RankStore.tiers[tierAfter])  " + (delta > 0 ? "+" : "") + "\(delta) 分"
        if engine.mode != .classic { rl += "（玩法模式 ×2）" }
        if tierAfter > tierBefore { rl += "\n★ 升段！进入 \(RankStore.tiers[tierAfter])" }
        else if tierAfter < tierBefore { rl += "\n掉段，回到 \(RankStore.tiers[tierAfter])" }
        if delta == 0 { rl += "\n（新手期或掉段保护，本局不扣分）" }
        rl += "\n当前积分 \(after) · 距下一段还差 \(RankStore.seg - after % RankStore.seg) 分"
        lines.append(rl)
        lines.append("当前五中币 \(AccountStore.shared.current.coins)")

        StatsStore.shared.record(mode: engine.mode.title, rank: rankPos, players: n,
                                 win: win, coins: granted)

        settleLines = lines
        for l in lines { engine.log(l.replacingOccurrences(of: "\n", with: " ")) }
        SoundPlayer.shared.play(win ? "dianwaimai_ok" : "drive_fail")
    }


    private func handleKey(_ input: String) {
        if let d = Int(input), d >= 1, d <= 9 {
            let idx = d - 1
            if idx < engine.me.hand.count { tapCard(index: idx, card: engine.me.hand[idx]) }
            return
        }
        switch input {
        case " ", "\r":
            if engine.defenseRequest != nil, let first = engine.defenseRequest?.validIndexes.first {
                engine.defenseRequest = nil
                engine.humanDefend(handIndex: first)
            }
        case UIKeyCommand.inputEscape:
            if engine.defenseRequest != nil {
                engine.defenseRequest = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    engine.humanDefend(handIndex: nil)
                }
            } else {
                skillPickCard = nil
                targetPickCard = nil
            }
        case "q": if !engine.training && !engine.noWare { showWarehouse = true }
        case "p": showPause = true
        case "t": if engine.training { showTraining = true }
        case "r": engine.restartGame()
        default: break
        }
    }

    private func playCardSound(_ c: Card) {
        let n = c.name
        let key: String
        if n.contains("铲车") { key = "chanche_red_sfx" }
        else if n.contains("外卖") { key = "dianwaimai_ok" }
        else if n.contains("海豚") { key = "dolphin_sfx" }
        else if n.contains("硬盘") || n.contains("U盘") { key = "drive_play" }
        else if n.contains("疯狂") || n.contains("狂轰") { key = "crazy_sfx" }
        else if c.mainKind == "attack" { key = "spade_sfx" }
        else { return }
        SoundPlayer.shared.play(key)
    }

    private func tapCard(index: Int, card: Card) {
        guard engine.myTurn, !engine.gameOver else { return }
        let actives = card.activeSkillIndexes
        if actives.isEmpty {
            engine.log("【\(card.name)】只能防御，不能主动出")
            return
        }
        if actives.count == 1 {
            beginPlay(index: index, card: card, skillIndex: actives[0])
        } else {
            skillPickIndex = index
            skillPickCard = card
        }
    }

    private func beginPlay(index: Int, card: Card, skillIndex: Int) {
        let skill = card.skillList[skillIndex]
        if skill.kind == "attack" || skill.kind == "control" {
            targetSkillIndex = skillIndex
            targetPickCard = card
            pendingHandIndex = index
        } else {
            engine.humanPlay(handIndex: index, skillIndex: skillIndex, targetIndex: nil)
        }
    }

    @State private var pendingHandIndex: Int = -1

    private func skillSheet(card: Card) -> some View {
        VStack(spacing: 12) {
            Text(card.name).font(.system(size: 18, weight: .bold))
            Text("选择技能").font(.system(size: 12)).foregroundColor(.gray)
            ForEach(Array(card.skillList.enumerated()), id: \.offset) { si, s in
                if s.kind != "def" {
                    Button {
                        let idx = skillPickIndex
                        skillPickCard = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            beginPlay(index: idx, card: card, skillIndex: si)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.kindName).font(.system(size: 11, weight: .bold))
                                .foregroundColor(Color(red: 0.94, green: 0.48, blue: 0.09))
                            Text(s.text ?? "")
                                .font(.system(size: 13))
                                .foregroundColor(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.12)))
                    }
                }
            }
            Button("取消") { skillPickCard = nil }
                .foregroundColor(.gray)
            Spacer()
        }
        .padding(18)
    }

    private func targetSheet(card: Card) -> some View {
        let targets = engine.players.filter { $0.alive && $0.index != 0 }
        return VStack(spacing: 12) {
            Text(card.name).font(.system(size: 18, weight: .bold))
            Text("选一个目标").font(.system(size: 12)).foregroundColor(.gray)
            ForEach(targets) { t in
                Button {
                    let idx = pendingHandIndex
                    let si = targetSkillIndex
                    targetPickCard = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        engine.humanPlay(handIndex: idx, skillIndex: si, targetIndex: t.index)
                    }
                } label: {
                    HStack {
                        Circle().fill(colorFor(t.colorIndex)).frame(width: 26, height: 26)
                        Text(t.name).font(.system(size: 15, weight: .semibold))
                        Spacer()
                        Text(t.hpText).font(.system(size: 13, weight: .bold))
                            .foregroundColor(Color(red: 1, green: 0.42, blue: 0.42))
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.12)))
                }
                .buttonStyle(PlainButtonStyle())
            }
            Button("取消") { targetPickCard = nil }
                .foregroundColor(.gray)
            Spacer()
        }
        .padding(18)
    }

    private func defenseSheet(req: DefenseRequest) -> some View {
        VStack(spacing: 12) {
            Text("被攻击！").font(.system(size: 20, weight: .bold))
            Text("\(req.attackerName) 的【\(req.cardName)】\(req.killMagic ? "挡不住就听死" : (req.dmg > 0 ? "造成 \(req.dmg) 点伤害" : "要控你"))")
                .font(.system(size: 13))
                .foregroundColor(.gray)
            Text("选牌防御，或点不防").font(.system(size: 12)).foregroundColor(.gray)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(req.validIndexes, id: \.self) { i in
                        if i < engine.me.hand.count {
                            Button {
                                let handIdx = i
                                engine.defenseRequest = nil
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                    engine.humanDefend(handIndex: handIdx)
                                }
                            } label: {
                                CardFace(card: engine.me.hand[i], width: 92)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            .frame(height: 158)

            Button {
                engine.defenseRequest = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    engine.humanDefend(handIndex: nil)
                }
            } label: {
                Text("不防")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray))
            }
            Spacer()
        }
        .padding(18)
    }

    // MARK: 结算层

    private var gameOverLayer: some View {
        ZStack {
            Color.black.opacity(0.78).edgesIgnoringSafeArea(.all)
            VStack(spacing: 16) {
                Text(engine.winnerName == "你" ? "你赢了" : "\(engine.winnerName ?? "") 赢了")
                    .font(.system(size: 32, weight: .heavy))
                    .foregroundColor(engine.winnerName == "你" ? Color(red: 1, green: 0.77, blue: 0.42) : .white)
                Text("第 \(engine.roundNo) 轮结束")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.6))
                // 结算明细 + 名次放独立滚动区，短屏上按钮不被顶出去
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if !settleLines.isEmpty {
                            VStack(alignment: .leading, spacing: 2) {
                                ForEach(settleLines, id: \.self) { l in
                                    Text(l)
                                        .font(.system(size: 11))
                                        .foregroundColor(.white.opacity(0.85))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .padding(10)
                            .frame(maxWidth: 470, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.07)))
                        }
                        if !engine.rankList.isEmpty {
                            VStack(spacing: 3) {
                                Text("名次（按剩余血量）").font(.system(size: 11)).foregroundColor(.white.opacity(0.5))
                                ForEach(Array(engine.rankList.enumerated()), id: \.offset) { i, line in
                                    Text("\(i + 1). \(line)")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(i == 0 ? Color(red: 1, green: 0.77, blue: 0.42) : .white.opacity(0.85))
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 4)
                }
                HStack(spacing: 12) {
                    Button {
                        engine.restartGame()
                    } label: {
                        Text("再来一局").font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 130, height: 44)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color(red: 0.94, green: 0.48, blue: 0.09)))
                    }
                    Button {
                        exitBattle()
                    } label: {
                        Text("退出").font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 100, height: 44)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.14)))
                    }
                }
            }
        }
    }

    // 照安卓 aiAvatarRes：三个有名 AI 各有专属头像图，其余用默认小人
    @ViewBuilder
    private func aiAvatar(_ p: Player, size: CGFloat) -> some View {
        let asset: String = {
            if !p.isAI { return "" }
            switch p.name {
            case "烈焰鸟": return "av_lieyanniao"
            case "铁管生": return "av_tieguansheng"
            case "蓝精灵": return "av_lanjingling"
            default: return "enemy_avatar"
            }
        }()
        if !asset.isEmpty, let ui = Art.ui(asset) {
            Image(uiImage: ui)
                .resizable().scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 1))
        } else {
            ZStack {
                Circle().fill(colorFor(p.colorIndex)).frame(width: size, height: size)
                Text(String(p.name.prefix(1)))
                    .font(.system(size: size * 0.5, weight: .bold))
                    .foregroundColor(.white)
            }
        }
    }

    private func colorFor(_ i: Int) -> Color {
        let colors: [Color] = [
            Color(red: 0.29, green: 0.62, blue: 1),
            Color(red: 0.09, green: 0.63, blue: 0.52),
            Color(red: 0.16, green: 0.5, blue: 0.73),
            Color(red: 0.56, green: 0.27, blue: 0.68),
            Color(red: 0.8, green: 0.42, blue: 0.2),
            Color(red: 0.45, green: 0.55, blue: 0.6)
        ]
        return colors[i % colors.count]
    }
}

// 牌面
struct CardFace: View {
    var card: Card
    var width: CGFloat
    var compact: Bool = false

    // 牌面贴图原始比例 160×241，整张牌就是贴图，下面不再挂名字/说明文字
    // 宽度硬性钳在 24–220，防任何一处传入异常尺寸把整屏撑爆；NaN/inf 回落 66
    private var cw: CGFloat {
        guard width.isFinite else { return 66 }
        return min(220, max(24, width))
    }
    private var artH: CGFloat { cw * 241.0 / 160.0 }

    var body: some View {
        ZStack {
            Color(red: 0.98, green: 0.973, blue: 0.949)
            if let ui = Art.ui(CardDB.assetName(card.id)) {
                Image(uiImage: ui)
                    .resizable()
                    .scaledToFit()
                    .frame(width: cw, height: artH)
            } else {
                Rectangle().fill(Color(red: 0.13, green: 0.16, blue: 0.2))
                Text(card.name)
                    .font(.system(size: max(7, cw * 0.13), weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .padding(2)
            }
        }
        .frame(width: cw, height: artH)
        .clipShape(RoundedRectangle(cornerRadius: max(3, cw * 0.05)))
        .overlay(
            RoundedRectangle(cornerRadius: max(3, cw * 0.05))
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
        )
    }
}


// MARK: - 外接键盘（照安卓键盘模式：数字键选牌出牌、空格确认、ESC 取消/不防、Q 仓库、P 暂停、R 重开）

final class KeyBridge {
    static let shared = KeyBridge()
    var onKey: ((String) -> Void)?
}

final class KeyUIView: UIView {
    var onKey: ((String) -> Void)?
    override var canBecomeFirstResponder: Bool { true }
    override var keyCommands: [UIKeyCommand]? {
        var arr: [UIKeyCommand] = []
        for d in 1...9 {
            arr.append(UIKeyCommand(input: "\(d)", modifierFlags: [], action: #selector(handle(_:))))
        }
        for s in [" ", "\r", UIKeyCommand.inputEscape, "w", "s", "a", "d", "q", "p", "r", "t"] {
            arr.append(UIKeyCommand(input: s, modifierFlags: [], action: #selector(handle(_:))))
        }
        return arr
    }
    @objc func handle(_ c: UIKeyCommand) { onKey?(c.input ?? "") }
}

struct KeyCatcher: UIViewRepresentable {
    func makeUIView(context: Context) -> KeyUIView {
        let v = KeyUIView()
        v.onKey = { KeyBridge.shared.onKey?($0) }
        DispatchQueue.main.async { v.becomeFirstResponder() }
        return v
    }
    func updateUIView(_ uiView: KeyUIView, context: Context) {
        if !uiView.isFirstResponder { uiView.becomeFirstResponder() }
    }
}


// 极寒战场底：照安卓 SnowBg（冷蓝天空 + 地平线 + 厚雪层 + 雪堆起伏）
struct SnowFieldBg: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack(alignment: .top) {
                LinearGradient(colors: [Color(red: 0.435, green: 0.659, blue: 0.808),
                                        Color(red: 0.655, green: 0.796, blue: 0.894),
                                        Color(red: 0.839, green: 0.910, blue: 0.961)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: h * 0.58)
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    LinearGradient(colors: [Color(red: 0.957, green: 0.980, blue: 1.0),
                                            Color(red: 0.890, green: 0.937, blue: 0.976),
                                            Color(red: 0.788, green: 0.871, blue: 0.933)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .frame(height: h * 0.5)
                .frame(maxHeight: .infinity, alignment: .bottom)
                Ellipse().fill(Color.white.opacity(0.80))
                    .frame(width: w * 0.70, height: h * 0.15)
                    .offset(x: -w * 0.20, y: h * 0.54)
                Ellipse().fill(Color.white.opacity(0.80))
                    .frame(width: w * 0.75, height: h * 0.14)
                    .offset(x: w * 0.18, y: h * 0.56)
                Ellipse().fill(Color(red: 0.863, green: 0.922, blue: 0.969).opacity(0.60))
                    .frame(width: w * 0.80, height: h * 0.16)
                    .offset(x: -w * 0.20, y: h * 0.64)
            }
            .frame(width: w, height: h)
            .clipped()
        }
        .edgesIgnoringSafeArea(.all)
    }
}
