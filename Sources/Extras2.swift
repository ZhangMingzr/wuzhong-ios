import SwiftUI
import UIKit

// MARK: - 好友（本地通讯录，照安卓 Friends 的本地名单）

struct FriendItem: Codable, Identifiable {
    var id: String
    var name: String
    var note: String
    var addedAt: Double
}

final class FriendsStore: ObservableObject {
    static let shared = FriendsStore()

    @Published var list: [FriendItem] = [] { didSet { save() } }

    private var key: String { "wz_friends_\(AccountStore.shared.current.id)" }

    init() { load() }

    func load() {
        if let d = UserDefaults.standard.data(forKey: key),
           let l = try? JSONDecoder().decode([FriendItem].self, from: d) {
            list = l
        }
    }

    private func save() {
        if let d = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(d, forKey: key)
        }
    }

    func add(name: String, note: String) -> Bool {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return false }
        guard !list.contains(where: { $0.name == n }) else { return false }
        list.append(FriendItem(id: UUID().uuidString, name: n, note: note, addedAt: Date().timeIntervalSince1970))
        return true
    }

    func remove(_ id: String) { list.removeAll { $0.id == id } }
}

struct FriendsView: View {
    @ObservedObject var friends = FriendsStore.shared
    @State private var name = ""
    @State private var note = ""
    @State private var tip = ""

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 10) {
                Text("加好友").font(.system(size: 15, weight: .bold)).foregroundColor(Ink.paper)
                field("名字", $name)
                field("备注", $note)
                Button {
                    if friends.add(name: name, note: note) {
                        tip = "已加上"
                        name = ""; note = ""
                    } else {
                        tip = "名字为空或已经有了"
                    }
                } label: {
                    Text("添加")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Ink.bg)
                        .frame(width: 220, height: 34)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Ink.gold))
                }
                if !tip.isEmpty {
                    Text(tip).font(.system(size: 12)).foregroundColor(Ink.dim)
                }
                Text("iOS 这边没有服务器账号体系，好友是本地名单；要一起打就进「联机对战」，同一个 Wi-Fi 下建房。")
                    .font(.system(size: 11))
                    .foregroundColor(Ink.dim)
                    .frame(width: 240, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
            }
            .frame(width: 260)

            ScrollView {
                VStack(spacing: 8) {
                    ForEach(friends.list) { f in
                        HStack(spacing: 10) {
                            Circle().fill(Ink.gold.opacity(0.8))
                                .frame(width: 30, height: 30)
                                .overlay(Text(String(f.name.prefix(1)))
                                            .font(.system(size: 13, weight: .bold)).foregroundColor(Ink.bg))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(f.name).font(.system(size: 13, weight: .semibold)).foregroundColor(Ink.paper)
                                if !f.note.isEmpty {
                                    Text(f.note).font(.system(size: 10)).foregroundColor(Ink.dim)
                                }
                            }
                            Spacer()
                            NavigationLink(destination: NetMenuView()) {
                                Text("邀请")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(Ink.bg)
                                    .padding(.horizontal, 10).frame(height: 24)
                                    .background(RoundedRectangle(cornerRadius: 5).fill(Ink.green))
                            }
                            Button { friends.remove(f.id) } label: {
                                Text("删").font(.system(size: 11)).foregroundColor(Ink.red)
                            }
                        }
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2.opacity(0.7)))
                    }
                    if friends.list.isEmpty {
                        Text("还没有好友").font(.system(size: 12)).foregroundColor(Ink.dim).padding(.top, 20)
                    }
                }
                .padding(4)
            }
        }
        .padding(16)
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle("好友")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func field(_ t: String, _ b: Binding<String>) -> some View {
        HStack(spacing: 6) {
            Text(t).font(.system(size: 12)).foregroundColor(Ink.dim).frame(width: 40, alignment: .leading)
            TextField("", text: b)
                .textFieldStyle(PlainTextFieldStyle())
                .foregroundColor(Ink.paper)
                .padding(.horizontal, 8).frame(height: 26)
                .background(RoundedRectangle(cornerRadius: 6).fill(Ink.bg2))
        }
        .frame(width: 240)
    }
}

// MARK: - 账号数据导出 / 导入（本地存档整体备份，带校验）

struct AccountBackupView: View {
    @State private var text = ""
    @State private var msg = ""
    @State private var ok = false
    @State private var password = ""

    var body: some View {
        VStack(spacing: 12) {
            Text("账号数据备份")
                .font(.system(size: 22, weight: .heavy))
                .foregroundColor(Ink.paper)
                .padding(.top, 16)
            Text("导出：把当前所有账号、五中币、仓库、排位、实验室牌、好友压成一段文本，复制走自己存着。\n导入：把这段文本贴回来，校验通过才覆盖。")
                .font(.system(size: 11))
                .foregroundColor(Ink.dim)
                .multilineTextAlignment(.center)
                .frame(width: 420)

            HStack(spacing: 10) {
                Button {
                    let s = Backup.export()
                    UIPasteboard.general.string = s
                    ok = true
                    msg = "已复制 \(s.count) 个字符到剪贴板"
                } label: {
                    Text("导出并复制")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Ink.bg)
                        .frame(width: 160, height: 38)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Ink.gold))
                }
                Button {
                    let r = Backup.restore(text)
                    ok = r
                    msg = r ? "导入完成，数据已覆盖" : "导入失败：内容不对或校验不过"
                } label: {
                    Text("从下面文本导入")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Ink.paper)
                        .frame(width: 160, height: 38)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.12)))
                }
            }

            // 加密备份：输密码导出 WZBK2，换机输同一密码恢复
            HStack(spacing: 8) {
                TextField("备份密码", text: $password)
                    .textFieldStyle(PlainTextFieldStyle())
                    .foregroundColor(Ink.paper)
                    .padding(.horizontal, 10)
                    .frame(width: 150, height: 34)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2))
                Button {
                    let s2 = Backup.exportEncrypted(password: password)
                    if s2.isEmpty { ok = false; msg = "密码不能为空" }
                    else {
                        UIPasteboard.general.string = s2
                        ok = true
                        msg = "已导出加密备份（WZBK2），复制到剪贴板，共 \(s2.count) 字符"
                    }
                } label: {
                    Text("加密导出")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Ink.bg)
                        .frame(width: 110, height: 34)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Ink.gold))
                }
                Button {
                    let s3 = text.isEmpty ? (UIPasteboard.general.string ?? "") : text
                    let r = Backup.restoreEncrypted(s3, password: password)
                    ok = r
                    msg = r ? "加密备份已恢复" : "恢复失败：密码不对或内容不是 WZBK2"
                } label: {
                    Text("解密并恢复")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Ink.paper)
                        .frame(width: 110, height: 34)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.12)))
                }
            }
            Text("密码不进备份文件，忘了密码这份备份就解不开；老的 WZBK1 明备份照样能导入。")
                .font(.system(size: 9.5)).foregroundColor(Ink.dim)

            HStack(spacing: 10) {
                Button {
                    let r = Backup.pushCloud()
                    ok = r
                    msg = r ? "已上传到 iCloud，换台 iPhone 用同一 Apple ID 能拉回来" : "iCloud 写入失败（这个签名没有 iCloud 权限）"
                } label: {
                    Text("上传到 iCloud")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Ink.bg)
                        .frame(width: 150, height: 34)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Ink.green))
                }
                Button {
                    if let s = Backup.pullCloud() {
                        let r = Backup.restore(s)
                        ok = r
                        msg = r ? "已从 iCloud 恢复" : "iCloud 里的数据校验不过"
                    } else {
                        ok = false
                        msg = "iCloud 里还没有备份"
                    }
                } label: {
                    Text("从 iCloud 恢复")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Ink.paper)
                        .frame(width: 150, height: 34)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.12)))
                }
            }

            TextEditor(text: $text)
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(Ink.paper)
                .frame(width: 520, height: 150)
                .padding(6)
                .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2))

            if !msg.isEmpty {
                Text(msg).font(.system(size: 12)).foregroundColor(ok ? Ink.green : Ink.red)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle("备份")
        .navigationBarTitleDisplayMode(.inline)
    }
}

enum Backup {
    /// 只导出 wz_ 开头的本地数据（账号、仓库、排位、实验室、好友、兑换记录、设置）
    static func export() -> String {
        var dict: [String: String] = [:]
        for (k, v) in UserDefaults.standard.dictionaryRepresentation() where k.hasPrefix("wz_") {
            if let d = v as? Data {
                dict[k] = "b64:" + d.base64EncodedString()
            } else if let a = v as? [String] {
                if let d = try? JSONEncoder().encode(a) {
                    dict[k] = "b64:" + d.base64EncodedString()
                }
            } else if let i = v as? Int {
                dict[k] = "int:\(i)"
            } else if let n = v as? [String: Int] {
                if let d = try? JSONEncoder().encode(n) {
                    dict[k] = "b64:" + d.base64EncodedString()
                }
            } else if let b = v as? Bool {
                dict[k] = "bool:\(b)"
            }
        }
        let payload: [String: Any] = ["v": 1, "data": dict]
        guard let d = try? JSONSerialization.data(withJSONObject: payload) else { return "" }
        let body = d.base64EncodedString()
        return "WZBK1:" + checksum(body) + ":" + body
    }

    @discardableResult
    static func restore(_ raw: String) -> Bool {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = s.components(separatedBy: ":")
        guard parts.count == 3, parts[0] == "WZBK1", parts[1] == checksum(parts[2]) else { return false }
        guard let d = Data(base64Encoded: parts[2]),
              let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let data = obj["data"] as? [String: String] else { return false }
        let ud = UserDefaults.standard
        for (k, v) in data {
            if v.hasPrefix("b64:") {
                if let dd = Data(base64Encoded: String(v.dropFirst(4))) { ud.set(dd, forKey: k) }
            } else if v.hasPrefix("int:") {
                ud.set(Int(v.dropFirst(4)) ?? 0, forKey: k)
            } else if v.hasPrefix("bool:") {
                ud.set(v == "bool:true", forKey: k)
            }
        }
        // 让内存里的各个 Store 重新读盘
        AccountStore.shared.load()
        CardStore.shared.reload()
        RankStore.shared.load()
        LabStore.shared.load()
        FriendsStore.shared.load()
        return true
    }

    // MARK: iCloud 云同步（NSUbiquitousKeyValueStore，同一 Apple ID 跨设备）
    static func pushCloud() -> Bool {
        let s = export()
        guard !s.isEmpty else { return false }
        let store = NSUbiquitousKeyValueStore.default
        store.set(s, forKey: "wz_cloud_backup")
        store.set(Date().timeIntervalSince1970, forKey: "wz_cloud_time")
        return store.synchronize()
    }

    static func pullCloud() -> String? {
        let store = NSUbiquitousKeyValueStore.default
        store.synchronize()
        guard let s = store.string(forKey: "wz_cloud_backup"), s.hasPrefix("WZBK1:") else { return nil }
        return s
    }

    private static func checksum(_ s: String) -> String {
        var h: UInt64 = 1469598103934665603
        for b in s.utf8 {
            h = (h ^ UInt64(b)) &* 1099511628211
        }
        return String(h, radix: 16)
    }
}
