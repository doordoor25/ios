import Foundation

/// 兼容 #EXTM3U/#EXTINF 与「频道名,URL」「分组,#genre#」两类直播源格式。
enum ChannelParser {
    static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    private static let urlPattern = try! NSRegularExpression(pattern: "(?:https?|rtmps?|rtsps?|udp|tcp)://[^\\s]+", options: [.caseInsensitive])
    private static let noticeNames: Set<String> = ["仅供个人学习研究", "严禁用于商业用途", "请于24小时内删除"]

    static func decode(_ data: Data) -> String {
        if let utf8 = String(data: data, encoding: .utf8), !utf8.contains("\u{FFFD}") {
            return utf8
        }
        let encoding = CFStringConvertEncodingToNSStringEncoding(
            CFStringConvertIANACharSetNameToEncoding("GB18030" as CFString)
        )
        if encoding != UInt(kCFStringEncodingInvalidId),
           let gbk = String(data: data, encoding: String.Encoding(rawValue: encoding)),
           !gbk.contains("\u{FFFD}") {
            return gbk
        }
        return String(decoding: data, as: UTF8.self)
    }

    static func isValidChannelText(_ content: String, allowRTMP: Bool, allowRTSP: Bool) -> Bool {
        let text = content.trimmingCharacters(in: CharacterSet(charactersIn: "\u{FEFF}"))
        if text.isEmpty { return false }
        let head = String(text.prefix(512)).lowercased()
        if head.contains("<!doctype html") || head.contains("<html") { return false }
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.localizedCaseInsensitiveContains("webview://") { continue }
            if let url = firstURL(String(line)), isAllowedURL(url, allowRTMP: allowRTMP, allowRTSP: allowRTSP) {
                return true
            }
        }
        return false
    }

    static func isAllowedURL(_ url: String, allowRTMP: Bool, allowRTSP: Bool) -> Bool {
        let lower = url.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") { return true }
        if lower.hasPrefix("rtmp://") || lower.hasPrefix("rtmps://") { return allowRTMP }
        if lower.hasPrefix("rtsp://") || lower.hasPrefix("rtsps://") { return allowRTSP }
        return false
    }

    static func firstURL(_ line: String) -> String? {
        let ns = line as NSString
        let range = NSRange(location: 0, length: ns.length)
        guard let match = urlPattern.firstMatch(in: line, options: [], range: range) else { return nil }
        return ns.substring(with: match.range)
    }

    private static func cleanAttr(_ value: String?) -> String {
        guard let value else { return "" }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.caseInsensitiveCompare("null") == .orderedSame ||
            trimmed.caseInsensitiveCompare("undefined") == .orderedSame {
            return ""
        }
        return trimmed
    }

    private static func attr(_ pattern: String, in line: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return "" }
        let ns = line as NSString
        let range = NSRange(location: 0, length: ns.length)
        guard let match = regex.firstMatch(in: line, options: [], range: range), match.numberOfRanges > 1 else { return "" }
        return cleanAttr(ns.substring(with: match.range(at: 1)))
    }

    /// 解析并合并同组同名频道，线路按出现顺序去重。
    static func parse(_ content: String, allowRTMP: Bool, allowRTSP: Bool) -> [TVChannel] {
        var raw: [TVChannel] = []
        var seenURLs: Set<String> = []
        var group = ""
        var pendingName = ""
        var id = ""
        var logo = ""
        var extName = ""
        var extGroup = ""
        var hasExtInf = false
        var anonymousCount = 0

        let lines = content.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: false)
        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "\u{FEFF}"))
            if line.isEmpty { continue }
            let lower = line.lowercased()

            if lower.hasPrefix("#extgrp") {
                let rest = line.dropFirst("#EXTGRP".count).trimmingCharacters(in: CharacterSet(charactersIn: ":,， "))
                group = String(rest)
                pendingName = ""
            } else if lower.hasPrefix("#extinf") {
                id = attr("tvg-id=\"([^\"]*)\"", in: line)
                logo = attr("tvg-logo=\"([^\"]*)\"", in: line)
                extGroup = attr("group-title=\"([^\"]*)\"", in: line)
                let tvgName = attr("tvg-name=\"([^\"]*)\"", in: line)
                extName = ""
                if let comma = line.firstIndex(of: ",") {
                    extName = String(line[line.index(after: comma)...])
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                }
                if extName.isEmpty { extName = tvgName }
                hasExtInf = true
                pendingName = ""
            } else if line.localizedCaseInsensitiveContains("#genre#") {
                group = line.components(separatedBy: "#genre#")[0]
                    .trimmingCharacters(in: CharacterSet(charactersIn: ",， "))
                pendingName = ""
                hasExtInf = false
            } else if lower.hasPrefix("#") || lower.hasPrefix("webview://") {
                pendingName = ""
                continue
            } else if let urlMatch = firstURL(line) {
                let ns = line as NSString
                let urlRange = ns.range(of: urlMatch)
                let prefix = urlRange.location > 0 ? String(ns.substring(to: urlRange.location)) : ""
                if prefix.localizedCaseInsensitiveContains("webview://") ||
                    prefix.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().hasSuffix("webview") {
                    pendingName = ""
                    hasExtInf = false
                    continue
                }
                let url = urlMatch.trimmingCharacters(in: CharacterSet(charactersIn: ",，"))
                if hasExtInf && urlRange.location == 0 {
                    addChannel(id: id, name: extName, group: extGroup, logo: logo, url: url,
                               seenURLs: &seenURLs, target: &raw, allowRTMP: allowRTMP, allowRTSP: allowRTSP)
                    hasExtInf = false
                    pendingName = ""
                    continue
                }
                var name = prefix.trimmingCharacters(in: CharacterSet(charactersIn: ",，#:： \t"))
                if name.isEmpty { name = pendingName }
                pendingName = ""
                hasExtInf = false
                if name.isEmpty {
                    anonymousCount += 1
                    name = "频道 \(anonymousCount)"
                }
                if noticeNames.contains(name) { continue }
                addChannel(id: "", name: name, group: group, logo: "", url: url,
                           seenURLs: &seenURLs, target: &raw, allowRTMP: allowRTMP, allowRTSP: allowRTSP)
            } else if line.contains("://") {
                pendingName = ""
                hasExtInf = false
            } else {
                pendingName = line.trimmingCharacters(in: CharacterSet(charactersIn: ",，#:： "))
                hasExtInf = false
            }
        }
        return mergeSameName(raw)
    }

    private static func addChannel(id: String, name: String, group: String, logo: String, url: String,
                                   seenURLs: inout Set<String>, target: inout [TVChannel],
                                   allowRTMP: Bool, allowRTSP: Bool) {
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return }
        if !isAllowedURL(url, allowRTMP: allowRTMP, allowRTSP: allowRTSP) { return }
        if !seenURLs.insert(url).inserted { return }
        target.append(TVChannel(tvgID: id, name: name, group: group.trimmingCharacters(in: .whitespacesAndNewlines),
                                logo: logo, url: url))
    }

    private static func channelKey(group: String, name: String) -> String {
        let g = group.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        return "\(g)\u{0000}\(n)"
    }

    private static func mergeSameName(_ raw: [TVChannel]) -> [TVChannel] {
        var groups: [String: [TVChannel]] = [:]
        var order: [String] = []
        for tv in raw {
            let key = channelKey(group: tv.group, name: tv.name)
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append(tv)
        }
        return order.compactMap { key in
            guard let list = groups[key], let first = list.first else { return nil }
            var urls: [String] = []
            var seen: Set<String> = []
            for tv in list {
                for u in tv.allUrls() where !u.isEmpty && seen.insert(u).inserted {
                    urls.append(u)
                }
            }
            let logo = list.first { !$0.logo.isEmpty }?.logo ?? ""
            let id = list.first { !$0.tvgID.isEmpty }?.tvgID ?? ""
            return TVChannel(tvgID: id, name: first.name, group: first.group, logo: logo,
                             url: urls.first ?? first.url, urls: urls)
        }
    }

    /// 下载用户配置的订阅源文本（仅 http/https）。
    static func downloadText(_ urlString: String) async -> String? {
        guard let url = URL(string: urlString),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else { return nil }
        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { return nil }
            return decode(data)
        } catch {
            return nil
        }
    }
}
