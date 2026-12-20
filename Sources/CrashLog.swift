import Foundation
import SwiftUI
import UIKit

// MARK: - 崩溃日志（照安卓 wz_crash：异常时落一份日志，能在设置里看和复制）

enum CrashLog {
    static var fileURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("wz_crash.log")
    }

    static func install() {
        NSSetUncaughtExceptionHandler { ex in
            let info = "EXCEPTION \(ex.name.rawValue)\n\(ex.reason ?? "")\n\(ex.callStackSymbols.joined(separator: "\n"))"
            CrashLog.write(info)
        }
        for sig in [SIGABRT, SIGILL, SIGSEGV, SIGFPE, SIGBUS, SIGPIPE] {
            signal(sig) { s in
                let text = "SIGNAL \(s)\n\(Date())\n"
                if let d = text.data(using: .utf8) {
                    let path = CrashLog.fileURL.path
                    let fd = open(path, O_WRONLY | O_CREAT | O_APPEND, 0o644)
                    if fd >= 0 {
                        _ = d.withUnsafeBytes { (buf: UnsafeRawBufferPointer) -> Int in
                            guard let base = buf.baseAddress else { return 0 }
                            return Darwin.write(fd, base, d.count)
                        }
                        close(fd)
                    }
                }
                signal(s, SIG_DFL)
                raise(s)
            }
        }
    }

    static func write(_ text: String) {
        let stamp = "===== \(Date()) =====\n"
        let body = stamp + text + "\n"
        if let d = body.data(using: .utf8) {
            if FileManager.default.fileExists(atPath: fileURL.path),
               let h = try? FileHandle(forWritingTo: fileURL) {
                h.seekToEndOfFile()
                h.write(d)
                try? h.close()
            } else {
                try? d.write(to: fileURL, options: .atomic)
            }
        }
    }

    static func text() -> String {
        (try? String(contentsOf: fileURL, encoding: .utf8)) ?? ""
    }

    static func clear() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}

struct CrashLogView: View {
    @State private var text: String = ""
    @State private var tip = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Button("刷新") { text = CrashLog.text() }
                    .font(.system(size: 13, weight: .bold)).foregroundColor(Ink.bg)
                    .frame(width: 80, height: 32)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Ink.gold))
                Button("复制") {
                    UIPasteboard.general.string = text
                    tip = "已复制"
                }
                .font(.system(size: 13, weight: .bold)).foregroundColor(Ink.bg)
                .frame(width: 80, height: 32)
                .background(RoundedRectangle(cornerRadius: 7).fill(Ink.green))
                Button("清空") {
                    CrashLog.clear()
                    text = ""
                    tip = "已清空"
                }
                .font(.system(size: 13, weight: .bold)).foregroundColor(.white)
                .frame(width: 80, height: 32)
                .background(RoundedRectangle(cornerRadius: 7).fill(Ink.red.opacity(0.8)))
                if !tip.isEmpty {
                    Text(tip).font(.system(size: 12)).foregroundColor(Ink.gold)
                }
                Spacer()
            }
            .padding(.horizontal, 14)

            ScrollView {
                Text(text.isEmpty ? "没有崩溃记录。" : text)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(Ink.paper.opacity(0.85))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            .background(RoundedRectangle(cornerRadius: 8).fill(Ink.bg2))
            .padding(.horizontal, 14)
        }
        .padding(.top, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle("崩溃日志")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { text = CrashLog.text() }
    }
}
