import Foundation
import Combine

/// 本地配置持久化（UserDefaults）。空壳版默认不写入任何直播源或 EPG 地址。
final class ConfigStore: ObservableObject {
    static let shared = ConfigStore()

    @Published var sources: [SourceItem] = []
    @Published var activeSourceURL: String = ""
    @Published var epgConfigs: [EpgConfig] = []
    @Published var activeEpgURL: String = ""
    @Published var favorites: [String] = []
    @Published var customStreams: [String: [String]] = [:]
    @Published var catchupTemplate: String = ""

    @Published var showTime: Bool = true
    @Published var showSpeed: Bool = true
    @Published var timePosition: Int = 0      // 0 右上 / 1 右下 / 2 左上 / 3 左下 / 4 上居中 / 5 下居中
    @Published var speedPosition: Int = 1
    @Published var overlayOpacity: Double = 1.0
    @Published var reverseSwitch: Bool = false
    @Published var crossGroup: Bool = false
    @Published var aspectMode: Int = 0        // 0 默认 / 1 16:9 / 2 4:3 / 3 填充 / 5 裁剪
    @Published var playTimeout: Int = 8
    @Published var showDecodeInfo: Bool = true
    @Published var allowRTMP: Bool = true
    @Published var allowRTSP: Bool = true
    @Published var lastChannelID: String = ""

    private let defaults = UserDefaults.standard

    private enum Key {
        static let sources = "sources"
        static let activeSource = "active_source_url"
        static let epgConfigs = "epg_configs"
        static let activeEpg = "active_epg_url"
        static let favorites = "favorite_channels"
        static let customStreams = "custom_streams"
        static let catchupTemplate = "catchup_template"
        static let showTime = "show_time_bar"
        static let showSpeed = "show_speed_bar"
        static let timePosition = "status_bar_position"
        static let speedPosition = "speed_bar_position"
        static let overlayOpacity = "overlay_opacity"
        static let reverseSwitch = "reverse_switch_channel"
        static let crossGroup = "cross_group_select"
        static let aspectMode = "aspect_mode"
        static let playTimeout = "play_timeout_sec"
        static let showDecodeInfo = "show_decode_info"
        static let allowRTMP = "allow_rtmp"
        static let allowRTSP = "allow_rtsp"
        static let lastChannelID = "last_channel"
    }

    init() {
        sources = ConfigStore.decode([SourceItem].self, from: defaults.data(forKey: Key.sources)) ?? []
        activeSourceURL = defaults.string(forKey: Key.activeSource) ?? ""
        epgConfigs = ConfigStore.decode([EpgConfig].self, from: defaults.data(forKey: Key.epgConfigs)) ?? []
        activeEpgURL = defaults.string(forKey: Key.activeEpg) ?? ""
        favorites = defaults.stringArray(forKey: Key.favorites) ?? []
        customStreams = ConfigStore.decode([String: [String]].self, from: defaults.data(forKey: Key.customStreams)) ?? [:]
        catchupTemplate = defaults.string(forKey: Key.catchupTemplate) ?? ""

        if defaults.object(forKey: Key.showTime) != nil { showTime = defaults.bool(forKey: Key.showTime) }
        if defaults.object(forKey: Key.showSpeed) != nil { showSpeed = defaults.bool(forKey: Key.showSpeed) }
        timePosition = defaults.object(forKey: Key.timePosition) as? Int ?? 0
        speedPosition = defaults.object(forKey: Key.speedPosition) as? Int ?? 1
        overlayOpacity = defaults.object(forKey: Key.overlayOpacity) as? Double ?? 1.0
        reverseSwitch = defaults.bool(forKey: Key.reverseSwitch)
        crossGroup = defaults.bool(forKey: Key.crossGroup)
        aspectMode = defaults.object(forKey: Key.aspectMode) as? Int ?? 0
        playTimeout = defaults.object(forKey: Key.playTimeout) as? Int ?? 8
        if defaults.object(forKey: Key.showDecodeInfo) != nil { showDecodeInfo = defaults.bool(forKey: Key.showDecodeInfo) }
        allowRTMP = defaults.object(forKey: Key.allowRTMP) as? Bool ?? true
        allowRTSP = defaults.object(forKey: Key.allowRTSP) as? Bool ?? true
        lastChannelID = defaults.string(forKey: Key.lastChannelID) ?? ""

        // 清理失效的选中项
        if !activeSourceURL.isEmpty && !sources.contains(where: { $0.url == activeSourceURL && $0.enabled }) {
            activeSourceURL = ""
        }
        if !activeEpgURL.isEmpty && !epgConfigs.contains(where: { $0.url == activeEpgURL && $0.enabled }) {
            activeEpgURL = epgConfigs.first(where: { $0.enabled })?.url ?? ""
        }
    }

    private static func encode<T: Encodable>(_ value: T) -> Data? {
        try? JSONEncoder().encode(value)
    }

    private static func decode<T: Decodable>(_ type: T.Type, from data: Data?) -> T? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    func save() {
        defaults.set(ConfigStore.encode(sources), forKey: Key.sources)
        defaults.set(activeSourceURL, forKey: Key.activeSource)
        defaults.set(ConfigStore.encode(epgConfigs), forKey: Key.epgConfigs)
        defaults.set(activeEpgURL, forKey: Key.activeEpg)
        defaults.set(favorites, forKey: Key.favorites)
        defaults.set(ConfigStore.encode(customStreams), forKey: Key.customStreams)
        defaults.set(catchupTemplate, forKey: Key.catchupTemplate)
        defaults.set(showTime, forKey: Key.showTime)
        defaults.set(showSpeed, forKey: Key.showSpeed)
        defaults.set(timePosition, forKey: Key.timePosition)
        defaults.set(speedPosition, forKey: Key.speedPosition)
        defaults.set(overlayOpacity, forKey: Key.overlayOpacity)
        defaults.set(reverseSwitch, forKey: Key.reverseSwitch)
        defaults.set(crossGroup, forKey: Key.crossGroup)
        defaults.set(aspectMode, forKey: Key.aspectMode)
        defaults.set(playTimeout, forKey: Key.playTimeout)
        defaults.set(showDecodeInfo, forKey: Key.showDecodeInfo)
        defaults.set(allowRTMP, forKey: Key.allowRTMP)
        defaults.set(allowRTSP, forKey: Key.allowRTSP)
        defaults.set(lastChannelID, forKey: Key.lastChannelID)
    }

    /// 实际参与下载的直播源：优先当前选中源，未选中时合并全部已启用源。
    var effectiveSources: [SourceItem] {
        let enabled = sources.filter { $0.enabled }
        if !activeSourceURL.isEmpty, let hit = enabled.first(where: { $0.url == activeSourceURL }) {
            return [hit]
        }
        return enabled
    }

    var effectiveEpgURL: String {
        let enabled = epgConfigs.filter { $0.enabled }
        if !activeEpgURL.isEmpty, enabled.contains(where: { $0.url == activeEpgURL }) {
            return activeEpgURL
        }
        return enabled.first?.url ?? ""
    }

    func restoreDefaultUI() {
        showTime = true
        showSpeed = true
        timePosition = 0
        speedPosition = 1
        overlayOpacity = 1.0
        reverseSwitch = false
        crossGroup = false
        aspectMode = 0
        save()
    }

    func customStreamKey(group: String, name: String) -> String {
        let g = group.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return "\(g)|\(n)".replacingOccurrences(of: "\\s+", with: "", options: .regularExpression)
    }
}
