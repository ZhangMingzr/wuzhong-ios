import Foundation
import Network
import SwiftUI

// MARK: - 联机状态快照（主机 → 客机）

struct PlayerSnap: Codable {
    var name: String
    var hp: Int
    var maxHp: Int
    var handCount: Int
    var equips: [String]
    var dead: Bool
    var controlled: Bool
    var virus: Int
    var dot: Int
    var bonus: Int
    var sleep: Bool
    var colorIndex: Int
    var isMe: Bool
}

struct StateSnap: Codable {
    var players: [PlayerSnap]
    var hand: [Card]
    var log: [String]
    var battle: Card?
    var turnName: String
    var myTurn: Bool
    var gameOver: Bool
    var winner: String?
    var round: Int
    var modeTitle: String

    static let empty = StateSnap(players: [], hand: [], log: [], battle: nil, turnName: "",
                                 myTurn: false, gameOver: false, winner: nil, round: 1, modeTitle: "")
}

// MARK: - 主机

final class NetHost: ObservableObject {
    static let shared = NetHost()

    @Published var status: String = "未开房"
    @Published var connected: Bool = false
    @Published var guests: Int = 0
    @Published var seatNames: [Int: String] = [:]

    private var listener: NWListener?
    private var conns: [Int: NWConnection] = [:]
    private var buffers: [Int: Data] = [:]
    weak var engine: GameEngine?

    func start(engine: GameEngine, roomName: String) {
        stop()
        self.engine = engine
        engine.remoteSeats.removeAll()
        engine.remoteSinks.removeAll()
        engine.remotePromptSinks.removeAll()
        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            let l = try NWListener(using: params)
            l.service = NWListener.Service(name: roomName, type: "_wzcard._tcp")
            l.newConnectionHandler = { [weak self] c in
                self?.accept(c)
            }
            l.stateUpdateHandler = { [weak self] st in
                DispatchQueue.main.async {
                    switch st {
                    case .ready: self?.status = "房间已开，等对方连"
                    case .failed(let e): self?.status = "开房失败：\(e.localizedDescription)"
                    default: break
                    }
                }
            }
            l.start(queue: .main)
            listener = l
            status = "开房中…"
        } catch {
            status = "开房失败：\(error.localizedDescription)"
        }
    }

    /// 每个客人占一个座位（1 起步），最多到人数上限
    private func accept(_ c: NWConnection) {
        guard let engine = engine else { c.cancel(); return }
        var seat = 1
        while conns[seat] != nil { seat += 1 }
        guard seat < engine.players.count, conns.count < 5 else {
            c.cancel()
            status = "房间满了，拒绝了一个连接"
            return
        }
        conns[seat] = c
        buffers[seat] = Data()
        engine.remoteSeats.insert(seat)
        engine.remoteSinks[seat] = { [weak self] text in self?.sendLine(text, seat: seat) }
        engine.remotePromptSinks[seat] = { [weak self] text in self?.sendLine(text, seat: seat) }
        c.stateUpdateHandler = { [weak self] st in
            DispatchQueue.main.async {
                switch st {
                case .ready:
                    self?.connected = true
                    self?.guests = self?.conns.count ?? 1
                    self?.status = "已连 \(self?.conns.count ?? 1) 人"
                    if self?.seatNames[seat] == nil { self?.seatNames[seat] = "玩家 \(seat)" }
                    self?.engine?.log("第 \(seat) 号座位连进来了")
                    self?.engine?.pushState(force: true)
                case .failed, .cancelled:
                    self?.dropSeat(seat)
                default: break
                }
            }
        }
        c.start(queue: .main)
        receive(on: c, seat: seat)
    }

    /// 房主踢人：先通知对方，再断开这个座位
    func kick(seat: Int) {
        guard conns[seat] != nil else { return }
        sendLine("{\"t\":\"kick\"}", seat: seat)
        let label = seatNames[seat] ?? "第 \(seat) 号座位"
        engine?.log(label + " 被房主移出房间")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.conns[seat]?.cancel()
            self?.dropSeat(seat)
        }
    }

    private func dropSeat(_ seat: Int) {
        conns.removeValue(forKey: seat)
        seatNames.removeValue(forKey: seat)
        buffers.removeValue(forKey: seat)
        engine?.remoteSeats.remove(seat)
        engine?.remoteSinks.removeValue(forKey: seat)
        engine?.remotePromptSinks.removeValue(forKey: seat)
        guests = conns.count
        connected = !conns.isEmpty
        status = conns.isEmpty ? "对方断开了，房间还开着" : "已连 \(conns.count) 人"
        engine?.log("\(seat) 号座位断开了，位子上换电脑接手")
    }

    private func receive(on c: NWConnection, seat: Int) {
        c.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isDone, _ in
            guard let self = self else { return }
            if let d = data, !d.isEmpty {
                self.buffers[seat, default: Data()].append(d)
                self.drain(seat)
            }
            if isDone {
                self.dropSeat(seat)
                return
            }
            self.receive(on: c, seat: seat)
        }
    }

    private func drain(_ seat: Int) {
        guard var buf = buffers[seat] else { return }
        while let idx = buf.firstIndex(of: 0x0A) {
            let lineData = buf[..<idx]
            buf.removeSubrange(...idx)
            if let text = String(data: Data(lineData), encoding: .utf8) {
                handle(text, seat: seat)
            }
        }
        buffers[seat] = buf
    }

    private func handle(_ text: String, seat: Int) {
        guard let d = text.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let t = obj["t"] as? String else { return }
        guard let engine = engine else { return }
        switch t {
        case "hello":
            let n = (obj["name"] as? String) ?? "玩家 \(seat)"
            seatNames[seat] = n
            if seat < engine.players.count { engine.players[seat].name = n }
            engine.log("\(n) 进入房间（第 \(seat) 号座位）")
            engine.pushState(force: true)
        case "play":
            let i = obj["i"] as? Int ?? -1
            let s = obj["s"] as? Int ?? -1
            let to = obj["to"] as? Int
            engine.remotePlay(handIndex: i, skillIndex: s, targetIndex: to, seat: seat)
        case "pass":
            engine.remotePass(seat: seat)
        case "def":
            let i = obj["i"] as? Int ?? -1
            engine.remoteDefend(handIndex: i < 0 ? nil : i, seat: seat)
        case "bye":
            engine.log("\(seat) 号座位离开了房间")
        default:
            break
        }
    }

    func sendLine(_ text: String, seat: Int) {
        guard let c = conns[seat] else { return }
        var payload = text
        if !payload.hasSuffix("\n") { payload += "\n" }
        c.send(content: payload.data(using: .utf8), completion: .contentProcessed { _ in })
    }

    func stop() {
        for c in conns.values { c.cancel() }
        conns.removeAll()
        seatNames.removeAll()
        buffers.removeAll()
        listener?.cancel()
        listener = nil
        connected = false
        guests = 0
        status = "未开房"
        engine?.remoteSeats.removeAll()
        engine?.remoteSinks.removeAll()
        engine?.remotePromptSinks.removeAll()
        engine?.onStateText = nil
        engine?.onPromptText = nil
    }
}

// MARK: - 客机

final class NetClient: ObservableObject {
    static let shared = NetClient()

    @Published var rooms: [String] = []
    @Published var connected: Bool = false
    @Published var status: String = "未连接"
    @Published var snap: StateSnap = .empty
    @Published var prompt: DefenseRequest? = nil

    private var browser: NWBrowser?
    private var endpoints: [String: NWEndpoint] = [:]
    private var conn: NWConnection?
    private var buffer = Data()

    func browse() {
        stopBrowse()
        rooms.removeAll()
        endpoints.removeAll()
        let params = NWParameters.tcp
        let b = NWBrowser(for: .bonjour(type: "_wzcard._tcp", domain: nil), using: params)
        b.browseResultsChangedHandler = { [weak self] results, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.rooms.removeAll()
                self.endpoints.removeAll()
                for r in results {
                    if case let .service(name, _, _, _) = r.endpoint {
                        self.rooms.append(name)
                        self.endpoints[name] = r.endpoint
                    }
                }
                self.rooms.sort()
                if self.rooms.isEmpty { self.status = "没搜到房间，确认在同一 Wi-Fi" }
                else { self.status = "搜到 \(self.rooms.count) 个房间" }
            }
        }
        b.stateUpdateHandler = { [weak self] st in
            DispatchQueue.main.async {
                if case .failed(let e) = st { self?.status = "搜索失败：\(e.localizedDescription)" }
            }
        }
        b.start(queue: .main)
        browser = b
        status = "正在搜索房间…"
    }

    func stopBrowse() {
        browser?.cancel()
        browser = nil
    }

    private var joinedRoom: String?
    private var retries = 0
    private var intentionalStop = false

    func join(_ room: String) {
        joinedRoom = room
        retries = 0
        intentionalStop = false
        connect(room)
    }

    /// 客机断线自动重连：先试原端点，端点没了就重新搜一遍再连
    private func reconnectIfNeeded() {
        guard !intentionalStop, let room = joinedRoom, retries < 5 else {
            if retries >= 5 { status = "重连 5 次都失败，退出房间重进" }
            return
        }
        retries += 1
        status = "连接断了，第 \(retries) 次重连…"
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            guard let self = self, !self.intentionalStop else { return }
            if self.endpoints[room] == nil {
                self.browse()
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                    self.connect(room)
                }
            } else {
                self.connect(room)
            }
        }
    }

    private func connect(_ room: String) {
        guard let ep = endpoints[room] else { return }
        stopBrowse()
        let c = NWConnection(to: ep, using: .tcp)
        conn = c
        buffer.removeAll()
        c.stateUpdateHandler = { [weak self] st in
            DispatchQueue.main.async {
                switch st {
                case .ready:
                    self?.connected = true
                    self?.status = "已进入「\(room)」"
                    self?.send(["t": "hello", "name": AccountStore.shared.current.name])
                case .failed(let e):
                    self?.connected = false
                    self?.status = "连接失败：\(e.localizedDescription)"
                    self?.reconnectIfNeeded()
                case .cancelled:
                    self?.connected = false
                default: break
                }
            }
        }
        c.start(queue: .main)
        receive(on: c)
        status = "连接中…"
    }

    private func receive(on c: NWConnection) {
        c.receive(minimumIncompleteLength: 1, maximumLength: 131072) { [weak self] data, _, isDone, _ in
            guard let self = self else { return }
            if let d = data, !d.isEmpty {
                self.buffer.append(d)
                self.drain()
            }
            if isDone {
                self.connected = false
                self.reconnectIfNeeded()
                return
            }
            self.receive(on: c)
        }
    }

    private func drain() {
        while let idx = buffer.firstIndex(of: 0x0A) {
            let lineData = buffer[..<idx]
            buffer.removeSubrange(...idx)
            if let text = String(data: Data(lineData), encoding: .utf8) {
                handle(text)
            }
        }
    }

    private func handle(_ text: String) {
        guard let d = text.data(using: .utf8) else { return }
        if let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
           let t = obj["t"] as? String, t == "kick" || t == "full" {
            intentionalStop = true
            if t == "kick" { status = "被房主移出房间了" } else { status = "房间满了，进不去" }
            conn?.cancel()
            conn = nil
            connected = false
            snap = .empty
            prompt = nil
            return
        }
        let dec = JSONDecoder()
        if let snap = try? dec.decode(StateSnap.self, from: d) {
            self.snap = snap
            return
        }
        if let req = try? dec.decode(DefenseRequest.self, from: d) {
            self.prompt = req
            return
        }
    }

    func sendPlay(handIndex: Int, skillIndex: Int, target: Int?) {
        var obj: [String: Any] = ["t": "play", "i": handIndex, "s": skillIndex]
        if let t = target { obj["to"] = t }
        send(obj)
    }

    func sendPass() { send(["t": "pass"]) }

    func sendDefend(_ handIndex: Int?) { send(["t": "def", "i": handIndex ?? -1]) }

    private func send(_ obj: [String: Any]) {
        guard let c = conn, connected,
              let d = try? JSONSerialization.data(withJSONObject: obj) else { return }
        var payload = d
        payload.append(0x0A)
        c.send(content: payload, completion: .contentProcessed { _ in })
    }

    func leave() {
        send(["t": "bye"])
        conn?.cancel()
        conn = nil
        connected = false
        snap = .empty
        prompt = nil
    }
}
