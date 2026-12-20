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

    private var listener: NWListener?
    private var conn: NWConnection?
    private var buffer = Data()
    weak var engine: GameEngine?

    func start(engine: GameEngine, roomName: String) {
        stop()
        self.engine = engine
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
            engine.remoteIndex = 1
            engine.onStateText = { [weak self] text in self?.sendLine(text) }
            engine.onPromptText = { [weak self] text in self?.sendLine(text) }
            status = "开房中…"
        } catch {
            status = "开房失败：\(error.localizedDescription)"
        }
    }

    private func accept(_ c: NWConnection) {
        if conn != nil { c.cancel(); return }
        conn = c
        buffer.removeAll()
        c.stateUpdateHandler = { [weak self] st in
            DispatchQueue.main.async {
                switch st {
                case .ready:
                    self?.connected = true
                    self?.status = "对方已连接"
                    self?.engine?.log("对手连进来了，开局")
                    self?.engine?.pushState(force: true)
                case .failed, .cancelled:
                    self?.connected = false
                    self?.status = "对方断开了"
                    self?.conn = nil
                default: break
                }
            }
        }
        c.start(queue: .main)
        receive(on: c)
    }

    private func receive(on c: NWConnection) {
        c.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isDone, _ in
            guard let self = self else { return }
            if let d = data, !d.isEmpty {
                self.buffer.append(d)
                self.drainBuffer()
            }
            if isDone { return }
            self.receive(on: c)
        }
    }

    private func drainBuffer() {
        while let idx = buffer.firstIndex(of: 0x0A) {
            let lineData = buffer[..<idx]
            buffer.removeSubrange(...idx)
            if let text = String(data: Data(lineData), encoding: .utf8) {
                handle(text)
            }
        }
    }

    private func handle(_ text: String) {
        guard let d = text.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let t = obj["t"] as? String else { return }
        guard let engine = engine else { return }
        switch t {
        case "play":
            let i = obj["i"] as? Int ?? -1
            let s = obj["s"] as? Int ?? -1
            let to = obj["to"] as? Int
            engine.remotePlay(handIndex: i, skillIndex: s, targetIndex: to)
        case "pass":
            engine.remotePass()
        case "def":
            let i = obj["i"] as? Int ?? -1
            engine.remoteDefend(handIndex: i < 0 ? nil : i)
        case "bye":
            engine.log("对方离开了房间")
        default:
            break
        }
    }

    func sendLine(_ text: String) {
        guard let c = conn, connected else { return }
        var payload = text
        if !payload.hasSuffix("\n") { payload += "\n" }
        c.send(content: payload.data(using: .utf8), completion: .contentProcessed { _ in })
    }

    func stop() {
        conn?.cancel()
        conn = nil
        listener?.cancel()
        listener = nil
        connected = false
        status = "未开房"
        engine?.remoteIndex = nil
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

    func join(_ room: String) {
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
                case .failed(let e):
                    self?.connected = false
                    self?.status = "连接失败：\(e.localizedDescription)"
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
            if isDone { return }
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
