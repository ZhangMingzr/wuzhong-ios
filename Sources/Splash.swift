import SwiftUI

// MARK: - 启动画面（照安卓 SplashActivity：黑底校徽，淡入 520ms → 停 620ms → 淡出 300ms，点一下可跳过）

struct SplashView: View {
    var onDone: () -> Void

    @State private var alpha: Double = 0
    @State private var scale: CGFloat = 0.93
    @State private var leaving = false

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.edgesIgnoringSafeArea(.all)
                badge
                    .frame(width: max(180, geo.size.height * 0.26),
                           height: max(180, geo.size.height * 0.26))
                    .opacity(alpha)
                    .scaleEffect(scale)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { go() }
        .onAppear {
            withAnimation(.easeOut(duration: 0.52)) {
                alpha = 1
                scale = 1
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.52 + 0.62) { go() }
        }
    }

    private var badge: some View {
        Group {
            if let ui = Art.ui("wz_badge") {
                Image(uiImage: ui).resizable().scaledToFit()
            } else {
                RoundedRectangle(cornerRadius: 24).fill(Ink.bg2)
                    .overlay(Text("五中").font(.system(size: 40, weight: .heavy)).foregroundColor(Ink.gold))
            }
        }
    }

    private func go() {
        guard !leaving else { return }
        leaving = true
        withAnimation(.easeIn(duration: 0.30)) {
            alpha = 0
            scale = 1.03
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.31) { onDone() }
    }
}

// MARK: - 账号引导（照安卓 WelcomeActivity：左说明 + 右 注册/登录 两张卡 + 导入条）

struct WelcomeView: View {
    var onDone: () -> Void

    @ObservedObject var account = AccountStore.shared
    @State private var showRegister = false
    @State private var showLogin = false
    @State private var showImport = false
    @State private var nickname = ""

    var body: some View {
        GeometryReader { geo in
            let portrait = geo.size.width < 620
            ZStack {
                Color(red: 0.043, green: 0.051, blue: 0.067).edgesIgnoringSafeArea(.all)
                if portrait { portraitBody } else { landscapeBody }
            }
        }
        .sheet(isPresented: $showRegister) { registerSheet }
        .sheet(isPresented: $showLogin) { loginSheet }
        .sheet(isPresented: $showImport) { AccountBackupView() }
    }

    // 横屏：左边说明 + 右边两张卡
    private var landscapeBody: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [Color(red: 0.18, green: 0.34, blue: 0.53).opacity(0.35), .clear],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 110)
                .edgesIgnoringSafeArea(.top)
            header
            HStack(alignment: .top, spacing: 18) {
                leftPane.frame(width: 250, alignment: .leading)
                rightPane
            }
            .padding(.top, 14)
            Spacer(minLength: 6)
            footerLine.padding(.bottom, 10)
        }
        .padding(.horizontal, 20)
    }

    // 竖屏：单列滚动，卡片上下排，文字不再被裁
    private var portraitBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                leftPane
                registerCard
                loginCard
                importCard
                footerLine
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 20)
        }
    }

    private var footerLine: some View {
        Text("账号数据只保存在本机 · 不上传服务器 · 换手机用导出的压缩包搬过去")
            .font(.system(size: 10))
            .foregroundColor(Color(red: 0.43, green: 0.48, blue: 0.56))
            .fixedSize(horizontal: false, vertical: true)
    }

    private var header: some View {
        HStack(spacing: 12) {
            if let ui = Art.ui("wz_badge") {
                Image(uiImage: ui).resizable().scaledToFit().frame(width: 44, height: 44)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("五中装备牌").font(.system(size: 21, weight: .heavy)).foregroundColor(Color(red: 0.95, green: 0.96, blue: 0.98))
                Text("W U Z H O N G   E Q U I P M E N T   C A R D S")
                    .font(.system(size: 7)).kerning(1.2)
                    .foregroundColor(Color(red: 0.44, green: 0.51, blue: 0.58))
                Text("讷河五中 · 卡牌对战")
                    .font(.system(size: 10))
                    .foregroundColor(Color(red: 0.55, green: 0.63, blue: 0.71))
            }
            Spacer()
            Text("v1.0")
                .font(.system(size: 9))
                .foregroundColor(Color(red: 0.43, green: 0.48, blue: 0.56))
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Capsule().fill(Color.white.opacity(0.08)))
                .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))
        }
        .padding(.top, 8)
    }

    private var leftPane: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("第一次进来，").font(.system(size: 15)).foregroundColor(Color(red: 0.55, green: 0.63, blue: 0.71))
            Text("先选一个账号").font(.system(size: 25, weight: .heavy)).foregroundColor(Color(red: 0.95, green: 0.96, blue: 0.98))
            Text("账号数据只保存在这台手机里，\n不联网、不上传服务器。换手机时，\n用导出的压缩包把数据搬过去。")
                .font(.system(size: 11.5))
                .lineSpacing(3)
                .foregroundColor(Color(red: 0.62, green: 0.67, blue: 0.71))
                .padding(.top, 8)
                .fixedSize(horizontal: false, vertical: true)
            Text("账号ID 形如 WZ-C413E6，注册后自动生成")
                .font(.system(size: 9.5))
                .foregroundColor(Color(red: 0.59, green: 0.71, blue: 0.82))
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.08)))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.white.opacity(0.12), lineWidth: 1))
                .padding(.top, 10)
            VStack(alignment: .leading, spacing: 3) {
                Text("① 注册：取个昵称，30 秒开打")
                Text("② 登录：选本机账号接着玩")
                Text("③ 换机：导入压缩包恢复数据")
            }
            .font(.system(size: 10.5))
            .foregroundColor(Color(red: 0.55, green: 0.6, blue: 0.65))
            .padding(.top, 12)
        }
    }

    private var registerCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                Circle().fill(Color.white.opacity(0.95)).frame(width: 40, height: 40)
                Text("＋").font(.system(size: 22, weight: .bold)).foregroundColor(Color(red: 0.12, green: 0.37, blue: 0.63))
            }
            Text("注册新账号").font(.system(size: 20, weight: .heavy)).foregroundColor(.white)
            Text("第一次玩？取个昵称就能开打。")
                .font(.system(size: 11)).foregroundColor(.white.opacity(0.9)).lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            Text("推荐新玩家")
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(Color(red: 0.12, green: 0.37, blue: 0.63))
                .padding(.horizontal, 9).padding(.vertical, 3)
                .background(Capsule().fill(Color.white.opacity(0.92)))
            Button { showRegister = true } label: {
                Text("创建账号  →")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundColor(Color(red: 0.05, green: 0.18, blue: 0.33))
                    .frame(maxWidth: .infinity).frame(height: 40)
                    .background(Capsule().fill(Color.white.opacity(0.96)))
            }
            .padding(.top, 4)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(LinearGradient(colors: [Color(red: 0.18, green: 0.48, blue: 0.77),
                                              Color(red: 0.13, green: 0.37, blue: 0.59)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color(red: 0.66, green: 0.83, blue: 0.94).opacity(0.6), lineWidth: 1))
    }

    private var loginCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                Circle().fill(Color.white.opacity(0.07)).frame(width: 40, height: 40)
                Text("→").font(.system(size: 18, weight: .bold)).foregroundColor(Color(red: 0.77, green: 0.85, blue: 0.94))
            }
            Text("登录已有账号").font(.system(size: 20, weight: .heavy)).foregroundColor(Color(red: 0.95, green: 0.96, blue: 0.98))
            Text("选一个本机账号，接着玩。")
                .font(.system(size: 11)).foregroundColor(Color(red: 0.69, green: 0.74, blue: 0.78)).lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            Text("本机 \(account.accounts.count) 个账号")
                .font(.system(size: 9)).foregroundColor(Color(red: 0.5, green: 0.55, blue: 0.62))
            Button { showLogin = true } label: {
                Text("选择账号登录  →")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity).frame(height: 40)
                    .background(Capsule().fill(Color(red: 0.18, green: 0.48, blue: 0.77)))
            }
            .padding(.top, 4)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color(red: 0.067, green: 0.078, blue: 0.102)))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.16), lineWidth: 1))
    }

    private var importCard: some View {
        Button { showImport = true } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("换手机了？").font(.system(size: 13, weight: .bold)).foregroundColor(Color(red: 0.73, green: 0.83, blue: 0.93))
                    Text("用之前导出的压缩包恢复数据")
                        .font(.system(size: 11)).foregroundColor(Color(red: 0.8, green: 0.85, blue: 0.91))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Text("导入账号数据  →").font(.system(size: 12.5, weight: .bold)).foregroundColor(Color(red: 0.62, green: 0.82, blue: 0.94))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 13).fill(Color(red: 0.078, green: 0.094, blue: 0.122)))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color(red: 0.36, green: 0.68, blue: 0.89).opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
    }

    private var rightPane: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                registerCard
                loginCard
            }
            importCard
        }
    }

    private var registerSheet: some View {
        VStack(spacing: 14) {
            Text("注册新账号").font(.system(size: 20, weight: .heavy)).foregroundColor(Ink.paper)
            TextField("取个昵称", text: $nickname)
                .textFieldStyle(PlainTextFieldStyle())
                .foregroundColor(Ink.paper)
                .padding(.horizontal, 12).frame(width: 260, height: 40)
                .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2))
            Button {
                let name = nickname.trimmingCharacters(in: .whitespaces)
                account.createAccount(name: name.isEmpty ? "玩家" : name)
                account.currentIndex = account.accounts.count - 1
                showRegister = false
                onDone()
            } label: {
                Text("创建并进入")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 260, height: 42)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(red: 0.18, green: 0.48, blue: 0.77)))
            }
            Button { showRegister = false } label: {
                Text("取消").font(.system(size: 13)).foregroundColor(Ink.dim)
            }
        }
        .padding(24)
        .background(Ink.bg.edgesIgnoringSafeArea(.all))
    }

    private var loginSheet: some View {
        ScrollView {
            VStack(spacing: 8) {
                Text("选择账号").font(.system(size: 18, weight: .heavy)).foregroundColor(Ink.paper)
                    .padding(.top, 10)
                ForEach(Array(account.accounts.enumerated()), id: \.offset) { i, a in
                    Button {
                        account.currentIndex = i
                        showLogin = false
                        onDone()
                    } label: {
                        HStack(spacing: 10) {
                            Circle().fill(Ink.gold.opacity(0.85)).frame(width: 30, height: 30)
                                .overlay(Text(String(a.name.prefix(1))).font(.system(size: 13, weight: .bold)).foregroundColor(Ink.bg))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(a.name).font(.system(size: 14, weight: .semibold)).foregroundColor(Ink.paper)
                                Text("五中币 \(a.coins)").font(.system(size: 10)).foregroundColor(Ink.dim)
                            }
                            Spacer()
                            Text(i == account.currentIndex ? "当前" : "进入")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(i == account.currentIndex ? Ink.dim : Ink.green)
                        }
                        .padding(10)
                        .frame(width: 320)
                        .background(RoundedRectangle(cornerRadius: 9).fill(Ink.bg2))
                    }
                }
                Button { showLogin = false } label: {
                    Text("取消").font(.system(size: 13)).foregroundColor(Ink.dim).padding(.top, 6)
                }
            }
            .padding(16)
        }
        .background(Ink.bg.edgesIgnoringSafeArea(.all))
    }
}
