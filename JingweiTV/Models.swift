import Foundation

/// 频道模型：同一分组同名频道可包含多条备用线路。
struct TVChannel: Identifiable, Equatable, Hashable {
    var id: String { "\(group)|\(name)" }
    var tvgID: String = ""
    var name: String
    var group: String = ""
    var logo: String = ""
    var url: String
    var urls: [String] = []

    func allUrls() -> [String] {
        let raw = urls.isEmpty ? [url] : urls
        let cleaned = raw.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return cleaned.isEmpty ? [url] : cleaned
    }

    var lineCount: Int { max(1, allUrls().count) }
}

/// 用户自行添加的直播源（空壳版不预置任何地址）。
struct SourceItem: Identifiable, Codable, Equatable {
    var id: String { url }
    var name: String
    var url: String
    var enabled: Bool = true
}

/// 用户自行添加的 EPG 订阅（空壳版不预置任何地址）。
struct EpgConfig: Identifiable, Codable, Equatable {
    var id: String { url }
    var name: String
    var url: String
    var enabled: Bool = true
}

/// EPG 节目条目。
struct Program: Identifiable, Equatable {
    var id: String { "\(start)-\(end)-\(title)" }
    let start: TimeInterval
    let end: TimeInterval
    let title: String
}

/// 菜单项。
struct MenuOption: Identifiable {
    var id: String { label }
    let label: String
    var selected: Bool = false
    var keepOpen: Bool = false
    let action: () -> Void
}

struct MenuSection: Identifiable {
    var id: String { title }
    let title: String
    let options: [MenuOption]
}
