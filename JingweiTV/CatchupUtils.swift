import Foundation

/// 回看地址生成：默认在直播源后追加 ?playseek=开始-结束，也支持用户自定义模板。
enum CatchupUtils {
    static func buildURL(base: String, start: TimeInterval, end: TimeInterval,
                         template: String = ConfigStore.shared.catchupTemplate) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current

        func fmt(_ pattern: String, _ time: TimeInterval) -> String {
            formatter.dateFormat = pattern
            return formatter.string(from: Date(timeIntervalSince1970: time))
        }

        let range = "\(fmt("yyyyMMddHHmmss", start))-\(fmt("yyyyMMddHHmmss", end))"
        let t = template.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty {
            let sep = base.contains("?") ? "&" : "?"
            return "\(base)\(sep)playseek=\(range)"
        }
        return t
            .replacingOccurrences(of: "{url}", with: base)
            .replacingOccurrences(of: "{start}", with: fmt("yyyyMMddHHmmss", start))
            .replacingOccurrences(of: "{end}", with: fmt("yyyyMMddHHmmss", end))
            .replacingOccurrences(of: "{start_hms}", with: fmt("HHmmss", start))
            .replacingOccurrences(of: "{end_hms}", with: fmt("HHmmss", end))
            .replacingOccurrences(of: "{date}", with: fmt("yyyyMMdd", start))
            .replacingOccurrences(of: "{start_ts}", with: "\(Int(start))")
            .replacingOccurrences(of: "{end_ts}", with: "\(Int(end))")
            .replacingOccurrences(of: "{range}", with: range)
    }
}
