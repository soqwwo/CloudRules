import Foundation
import SwiftUI
import UIKit

// MARK: - 规则类型

enum RuleKind: String, CaseIterable, Identifiable {
    case mianbai
    case lixian

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mianbai: return "免白规则"
        case .lixian: return "离线规则"
        }
    }

    var subtitle: String {
        switch self {
        case .mianbai: return "全火免白 · 云端最新"
        case .lixian: return "断网离线 · 云端最新"
        }
    }

    var symbol: String {
        switch self {
        case .mianbai: return "shield.lefthalf.filled"
        case .lixian: return "wifi.slash"
        }
    }

    /// 主源（原安卓端内置的云端接口）
    var defaultPrimaryURL: String {
        switch self {
        case .mianbai: return "http://zf.yyyxs.asia/jyp/hs"
        case .lixian: return "http://zf.yyyxs.asia/jyp/pz"
        }
    }

    /// 备用源（主源失效时自动回落）
    var defaultBackupURL: String {
        switch self {
        case .mianbai: return "https://pastebin.com/raw/DE6BAkh4"
        case .lixian: return "https://pastebin.com/raw/Si437sH5"
        }
    }

    var fileName: String {
        switch self {
        case .mianbai: return "免白规则.txt"
        case .lixian: return "离线规则.txt"
        }
    }
}

// MARK: - 状态

enum RuleStatus: Equatable {
    case idle
    case loading
    case success
    case failure(String)

    var isSuccess: Bool {
        if case .success = self { return true }
        return false
    }

    var isLoading: Bool {
        if case .loading = self { return true }
        return false
    }
}

struct RuleItem: Identifiable {
    let kind: RuleKind
    var status: RuleStatus = .idle
    var content: String = ""
    var byteCount: Int = 0
    var lineCount: Int = 0
    var fetchedAt: Date? = nil
    var sourceURL: String = ""
    var usedBackup: Bool = false
    var errorText: String = ""

    var id: String { kind.rawValue }
}

// MARK: - 错误

enum FetchError: LocalizedError {
    case badURL
    case http(Int)
    case empty
    case notRules

    var errorDescription: String? {
        switch self {
        case .badURL:
            return "地址格式不对"
        case .http(let code):
            return "服务器返回 \(code)"
        case .empty:
            return "返回内容为空"
        case .notRules:
            return "返回的不是规则内容"
        }
    }
}

// MARK: - 数据管理

@MainActor
final class RuleStore: ObservableObject {

    @Published var items: [RuleItem] = RuleKind.allCases.map { RuleItem(kind: $0) }
    @Published var autoBackup: Bool {
        didSet { UserDefaults.standard.set(autoBackup, forKey: Keys.autoBackup) }
    }

    private enum Keys {
        static let autoBackup = "autoBackupEnabled"
        static func primary(_ kind: RuleKind) -> String { "primaryURL_\(kind.rawValue)" }
        static func backup(_ kind: RuleKind) -> String { "backupURL_\(kind.rawValue)" }
    }

    private let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    init() {
        if UserDefaults.standard.object(forKey: Keys.autoBackup) == nil {
            UserDefaults.standard.set(true, forKey: Keys.autoBackup)
        }
        autoBackup = UserDefaults.standard.bool(forKey: Keys.autoBackup)
        loadSaved()
    }

    // MARK: 地址读写

    func primaryURL(for kind: RuleKind) -> String {
        UserDefaults.standard.string(forKey: Keys.primary(kind)) ?? kind.defaultPrimaryURL
    }

    func backupURL(for kind: RuleKind) -> String {
        UserDefaults.standard.string(forKey: Keys.backup(kind)) ?? kind.defaultBackupURL
    }

    func setPrimaryURL(_ value: String, for kind: RuleKind) {
        let v = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if v.isEmpty {
            UserDefaults.standard.removeObject(forKey: Keys.primary(kind))
        } else {
            UserDefaults.standard.set(v, forKey: Keys.primary(kind))
        }
    }

    func setBackupURL(_ value: String, for kind: RuleKind) {
        let v = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if v.isEmpty {
            UserDefaults.standard.removeObject(forKey: Keys.backup(kind))
        } else {
            UserDefaults.standard.set(v, forKey: Keys.backup(kind))
        }
    }

    func resetURLs(for kind: RuleKind) {
        UserDefaults.standard.removeObject(forKey: Keys.primary(kind))
        UserDefaults.standard.removeObject(forKey: Keys.backup(kind))
    }

    func item(_ kind: RuleKind) -> RuleItem {
        items.first(where: { $0.kind == kind }) ?? RuleItem(kind: kind)
    }

    // MARK: 本地文件

    func fileURL(for kind: RuleKind) -> URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent(kind.fileName)
    }

    private func loadSaved() {
        for kind in RuleKind.allCases {
            let url = fileURL(for: kind)
            guard let data = try? Data(contentsOf: url), !data.isEmpty else { continue }
            let text = Self.decode(data)
            guard !text.isEmpty else { continue }
            let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
            var item = RuleItem(kind: kind)
            item.content = text
            item.byteCount = data.count
            item.lineCount = text.components(separatedBy: .newlines).count
            item.fetchedAt = attrs?[.modificationDate] as? Date
            item.status = .success
            item.sourceURL = "本机已保存"
            if let idx = items.firstIndex(where: { $0.kind == kind }) {
                items[idx] = item
            }
        }
    }

    // MARK: 获取

    func fetch(_ kind: RuleKind) {
        guard let idx = items.firstIndex(where: { $0.kind == kind }) else { return }
        if items[idx].status.isLoading { return }

        items[idx].status = .loading
        items[idx].errorText = ""

        var sources: [String] = [primaryURL(for: kind)]
        if autoBackup {
            let backup = backupURL(for: kind)
            if !backup.isEmpty && backup != sources[0] {
                sources.append(backup)
            }
        }

        Task { [weak self] in
            guard let self else { return }
            var lastError = "网络请求失败"
            for (index, source) in sources.enumerated() {
                do {
                    let (data, text) = try await self.download(source)
                    self.save(kind: kind, data: data, text: text)
                    var item = self.item(kind)
                    item.status = .success
                    item.sourceURL = source
                    item.usedBackup = index > 0
                    item.fetchedAt = Date()
                    if let i = self.items.firstIndex(where: { $0.kind == kind }) {
                        self.items[i] = item
                    }
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    return
                } catch {
                    lastError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                }
            }
            if let i = self.items.firstIndex(where: { $0.kind == kind }) {
                self.items[i].status = .failure(lastError)
                self.items[i].errorText = lastError
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            }
        }
    }

    private func save(kind: RuleKind, data: Data, text: String) {
        let url = fileURL(for: kind)
        try? data.write(to: url, options: .atomic)
        if let i = items.firstIndex(where: { $0.kind == kind }) {
            items[i].content = text
            items[i].byteCount = data.count
            items[i].lineCount = text.components(separatedBy: .newlines).count
        }
    }

    private func download(_ urlString: String) async throws -> (Data, String) {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            throw FetchError.badURL
        }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw FetchError.http(http.statusCode)
        }
        guard !data.isEmpty else { throw FetchError.empty }
        let text = Self.decode(data)
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { throw FetchError.empty }

        // 防止域名失效后返回的跳转页 / 错误页被当成规则保存
        let lower = trimmedText.lowercased()
        if lower.hasPrefix("<!doctype") || lower.hasPrefix("<html") ||
            lower.contains("<head") || lower.contains("<body") {
            throw FetchError.notRules
        }
        return (data, text)
    }

    static func decode(_ data: Data) -> String {
        if let s = String(data: data, encoding: .utf8), !s.isEmpty {
            return s
        }
        let gb = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
        if let s = String(data: data, encoding: String.Encoding(rawValue: gb)), !s.isEmpty {
            return s
        }
        return String(data: data, encoding: .isoLatin1) ?? ""
    }

    // MARK: 展示辅助

    static func sizeText(_ bytes: Int) -> String {
        if bytes < 1024 { return "\(bytes) B" }
        let kb = Double(bytes) / 1024.0
        if kb < 1024 { return String(format: "%.1f KB", kb) }
        return String(format: "%.2f MB", kb / 1024.0)
    }

    static func timeText(_ date: Date?) -> String {
        guard let date else { return "—" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "MM-dd HH:mm"
        return f.string(from: date)
    }
}
