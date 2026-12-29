import Foundation

/// XMLTV 节目单解析与缓存（仅使用用户自行配置的 EPG 地址）。
enum EpgParser {
    static let windowDays: TimeInterval = 7 * 24 * 3600
    static let maxPrograms = 60000

    static func normalize(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            .replacingOccurrences(of: "\\s+", with: "", options: .regularExpression)
    }

    static func parseTime(_ raw: String?) -> TimeInterval {
        guard let raw, !raw.isEmpty else { return 0 }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let formats = ["yyyyMMddHHmmss Z", "yyyyMMddHHmmss", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm"]
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        for format in formats {
            formatter.dateFormat = format
            if let date = formatter.date(from: trimmed) { return date.timeIntervalSince1970 }
        }
        if let numeric = Double(trimmed) {
            return numeric > 1_000_000_000_000 ? numeric / 1000 : numeric
        }
        return 0
    }

    /// 解析 XMLTV，返回归一化频道名 -> 按开始时间升序的节目列表。
    static func parseXMLTV(_ text: String) -> [String: [Program]] {
        let clean = text.replacingOccurrences(
            of: "<!DOCTYPE\\s+tv[^>]*>", with: "", options: [.regularExpression, .caseInsensitive]
        )
        let delegate = XMLTVDelegate()
        let parser = XMLParser(data: Data(clean.utf8))
        parser.delegate = delegate
        _ = parser.parse()

        let now = Date().timeIntervalSince1970
        var result: [String: [Program]] = [:]
        for item in delegate.rawPrograms {
            if item.stop < now - windowDays || item.start > now + windowDays { continue }
            let keys = delegate.channelNames[item.channel] ?? [item.channel]
            let program = Program(start: item.start, end: item.stop, title: item.title)
            for key in keys {
                let normalized = normalize(key)
                if !normalized.isEmpty { result[normalized, default: []].append(program) }
            }
        }
        return trim(result)
    }

    /// 兼容纯文本：频道名|开始时间|结束时间|节目名。
    static func parseSimpleText(_ text: String) -> [String: [Program]] {
        let now = Date().timeIntervalSince1970
        let day: TimeInterval = 86400
        var result: [String: [Program]] = [:]
        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let parts = String(rawLine).split(separator: "|", omittingEmptySubsequences: false)
            let fields = parts.map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            if fields.count < 4 { continue }
            let channel = normalize(fields[0])
            let title = fields[3]
            if channel.isEmpty || title.isEmpty { continue }
            let start = parseClock(fields[1], baseDay: now - day)
            var end = parseClock(fields[2], baseDay: now - day)
            if end <= start { end += day }
            if start <= 0 { continue }
            result[channel, default: []].append(Program(start: start, end: end, title: title))
        }
        return trim(result)
    }

    private static func parseClock(_ value: String, baseDay: TimeInterval) -> TimeInterval {
        if let numeric = Double(value) {
            return numeric > 1_000_000_000_000 ? numeric / 1000 : numeric
        }
        let parts = value.split(separator: ":")
        if parts.count < 2, let date = ISO8601DateFormatter().date(from: value) {
            return date.timeIntervalSince1970
        }
        if parts.count >= 2, let hour = Int(parts[0]), let minute = Int(parts[1]) {
            var calendar = Calendar.current
            calendar.timeZone = TimeZone.current
            var date = calendar.date(from: calendar.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: baseDay))) ?? Date()
            date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: date) ?? date
            return date.timeIntervalSince1970
        }
        return 0
    }

    private static func trim(_ map: [String: [Program]]) -> [String: [Program]] {
        var remaining = maxPrograms
        var result: [String: [Program]] = [:]
        for (key, list) in map {
            if remaining <= 0 { break }
            let take = Array(list.sorted { $0.start < $1.start }.prefix(remaining))
            result[key] = take
            remaining -= take.count
        }
        return result
    }

    private struct RawProgram {
        let channel: String
        let start: TimeInterval
        let stop: TimeInterval
        let title: String
    }

    private final class XMLTVDelegate: NSObject, XMLParserDelegate {
        var channelNames: [String: Set<String>] = [:]
        var rawPrograms: [RawProgram] = []

        private var channelID = ""
        private var start: TimeInterval = 0
        private var stop: TimeInterval = 0
        private var title = ""
        private var inDisplayName = false
        private var inTitle = false

        func parser(_ parser: XMLParser, didStartElement elementName: String,
                    namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
            switch elementName.lowercased() {
            case "channel":
                channelID = attributeDict["id"] ?? ""
            case "display-name":
                inDisplayName = true
            case "programme":
                channelID = attributeDict["channel"] ?? ""
                start = parseTime(attributeDict["start"])
                stop = parseTime(attributeDict["stop"])
                title = ""
            case "title":
                inTitle = true
            default:
                break
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            let value = string.trimmingCharacters(in: .whitespacesAndNewlines)
            if value.isEmpty { return }
            if inDisplayName && !channelID.isEmpty {
                channelNames[channelID, default: []].insert(value)
            }
            if inTitle {
                if !title.isEmpty { title.append(" ") }
                title.append(value)
            }
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String,
                    namespaceURI: String?, qualifiedName qName: String?) {
            switch elementName.lowercased() {
            case "display-name":
                inDisplayName = false
            case "title":
                inTitle = false
            case "programme":
                if !channelID.isEmpty && start > 0 && stop > start && !title.isEmpty {
                    rawPrograms.append(RawProgram(channel: channelID, start: start, stop: stop, title: title))
                }
            default:
                break
            }
        }
    }
}

/// EPG 数据缓存与查询。
@MainActor
final class EpgStore: ObservableObject {
    static let shared = EpgStore()

    @Published private(set) var programsByChannel: [String: [Program]] = [:]
    @Published private(set) var lastUpdated: Date? = nil
    @Published private(set) var isLoading = false
    @Published private(set) var statusMessage = ""

    private var loadedURL: String = ""

    @MainActor
    func refresh(force: Bool = false) async {
        let url = ConfigStore.shared.effectiveEpgURL
        guard !url.isEmpty else {
            programsByChannel = [:]
            loadedURL = ""
            statusMessage = "未配置 EPG"
            return
        }
        if !force && url == loadedURL && lastUpdated != nil { return }
        isLoading = true
        statusMessage = "正在获取节目单…"
        let text = await ChannelParser.downloadText(url)
        let parsed: [String: [Program]] = {
            guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [:] }
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.hasPrefix("<") { return EpgParser.parseXMLTV(trimmed) }
            if trimmed.hasPrefix("{") || trimmed.hasPrefix("[") { return [:] }
            return EpgParser.parseSimpleText(trimmed)
        }()
        isLoading = false
        loadedURL = url
        programsByChannel = parsed
        lastUpdated = Date()
        let count = parsed.values.reduce(0) { $0 + $1.count }
        statusMessage = count > 0 ? "已载入 \(count) 条节目" : "EPG 暂无节目数据"
    }

    func clear() {
        programsByChannel = [:]
        lastUpdated = nil
        loadedURL = ""
        statusMessage = ""
    }

    /// 按频道名与分组模糊匹配节目列表。
    func programs(for channel: TVChannel) -> [Program] {
        let candidates = [
            EpgParser.normalize(channel.name),
            EpgParser.normalize(channel.name.replacingOccurrences(
                of: "(高清|标清|HD|SD|超清|4K)$", with: "", options: .regularExpression)),
            EpgParser.normalize("\(channel.group)|\(channel.name)"),
            EpgParser.normalize(channel.name.components(separatedBy: "|")[0]),
            EpgParser.normalize(channel.name.components(separatedBy: "-")[0])
        ]
        var merged: [TimeInterval: Program] = [:]
        for key in candidates {
            for p in programsByChannel[key] ?? [] { merged[p.start] = p }
        }
        return merged.values.sorted { $0.start < $1.start }
    }

    func currentProgram(for channel: TVChannel) -> Program? {
        let now = Date().timeIntervalSince1970
        return programs(for: channel).first { $0.start <= now && now < $0.end }
    }
}
