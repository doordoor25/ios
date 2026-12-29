import Foundation
import Combine

enum Panel: Equatable {
    case none
    case channels
    case catchup
    case quickMenu
    case uiSettings
    case moreSettings
    case subscriptions
    case streamConfig
}

@MainActor
final class AppState: ObservableObject {
    let config = ConfigStore.shared
    let engine = PlayerEngine()
    let epg = EpgStore.shared

    @Published var channels: [TVChannel] = []
    @Published var selectedGroup: String = ""
    @Published var selectedChannelID: String = ""
    @Published var lineIndex: Int = 0
    @Published var panel: Panel = .none
    @Published var catchupProgram: Program? = nil
    @Published var infoVisible = false
    @Published var toast: String = ""
    @Published var isRefreshing = false
    @Published var refreshMessage = ""
    @Published var showExitConfirm = false

    private var toastTask: Task<Void, Never>?
    private var infoTask: Task<Void, Never>?

    var groups: [String] {
        var result: [String] = []
        for ch in channels {
            let g = ch.group.isEmpty ? "未分组" : ch.group
            if !result.contains(g) { result.append(g) }
        }
        return result
    }

    var groupChannels: [TVChannel] {
        channels.filter { ($0.group.isEmpty ? "未分组" : $0.group) == selectedGroup }
    }

    var currentChannel: TVChannel? {
        channels.first { $0.id == selectedChannelID }
    }

    var currentLineURL: String {
        guard let channel = currentChannel else { return "" }
        let urls = channel.allUrls()
        return urls[min(max(0, lineIndex), urls.count - 1)]
    }

    var currentURL: String {
        if let program = catchupProgram, !currentLineURL.isEmpty {
            return CatchupUtils.buildURL(base: currentLineURL, start: program.start, end: program.end)
        }
        return currentLineURL
    }

    var currentProgram: Program? {
        currentChannel.flatMap { epg.currentProgram(for: $0) }
    }

    func notify(_ message: String) {
        toast = message
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard let self, !Task.isCancelled else { return }
            self.toast = ""
        }
    }

    func flashInfo() {
        infoVisible = true
        infoTask?.cancel()
        infoTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard let self, !Task.isCancelled else { return }
            self.infoVisible = false
        }
    }

    /// 从用户自行配置的订阅源拉取并解析频道；空壳版无内置源。
    func refreshChannels(force: Bool = false) async {
        let sources = config.effectiveSources
        guard !sources.isEmpty else {
            channels = []
            refreshMessage = "尚未配置直播源"
            return
        }
        isRefreshing = true
        refreshMessage = "正在更新频道…"
        var merged: [TVChannel] = []
        var seenURLs: Set<String> = []
        var success = 0
        for source in sources {
            guard let text = await ChannelParser.downloadText(source.url),
                  ChannelParser.isValidChannelText(text, allowRTMP: config.allowRTMP, allowRTSP: config.allowRTSP) else {
                continue
            }
            success += 1
            let parsed = ChannelParser.parse(text, allowRTMP: config.allowRTMP, allowRTSP: config.allowRTSP)
            for ch in parsed {
                for url in ch.allUrls() where seenURLs.insert(url).inserted {
                    merged.append(ch)
                }
            }
        }
        // 合并同组同名频道的备用线路
        var order: [String] = []
        var byKey: [String: [TVChannel]] = [:]
        for ch in merged {
            let key = "\(ch.group.uppercased())|\(ch.name.uppercased())"
            if byKey[key] == nil { order.append(key) }
            byKey[key, default: []].append(ch)
        }
        channels = order.compactMap { key in
            guard let list = byKey[key], let first = list.first else { return nil }
            var urls: [String] = []
            var seen: Set<String> = []
            for item in list {
                for url in item.allUrls() where seen.insert(url).inserted { urls.append(url) }
            }
            let extra = config.customStreams[config.customStreamKey(group: first.group, name: first.name)] ?? []
            for url in extra where seen.insert(url).inserted { urls.append(url) }
            return TVChannel(tvgID: first.tvgID, name: first.name, group: first.group, logo: first.logo,
                             url: urls.first ?? first.url, urls: urls)
        }
        isRefreshing = false
        refreshMessage = success > 0 ? "已更新 \(channels.count) 个频道" : "订阅源不可用，请检查网络或地址"
        if !channels.isEmpty {
            if selectedGroup.isEmpty || !groups.contains(selectedGroup) {
                selectedGroup = groups.first ?? ""
            }
            if channels.first(where: { $0.id == selectedChannelID }) == nil {
                selectedChannelID = channels[0].id
                lineIndex = 0
                play(channel: channels[0])
            }
        } else {
            selectedChannelID = ""
            engine.stop()
        }
    }

    func play(channel: TVChannel) {
        selectedChannelID = channel.id
        selectedGroup = channel.group.isEmpty ? "未分组" : channel.group
        lineIndex = 0
        catchupProgram = nil
        config.lastChannelID = channel.id
        config.save()
        engine.play(urlString: currentURL)
        flashInfo()
    }

    func playCatchup(_ program: Program, channel: TVChannel? = nil) {
        if let channel { selectedChannelID = channel.id }
        catchupProgram = program
        engine.play(urlString: currentURL)
        flashInfo()
    }

    func backToLive() {
        catchupProgram = nil
        engine.play(urlString: currentLineURL)
        flashInfo()
    }

    func switchLine(to index: Int) {
        guard let channel = currentChannel else { return }
        let count = channel.lineCount
        lineIndex = ((index % count) + count) % count
        engine.play(urlString: currentURL)
        notify("已切换至线路 \(lineIndex + 1)/\(count)")
    }

    func toggleFavorite(_ channel: TVChannel) {
        if config.favorites.contains(channel.id) {
            config.favorites.removeAll { $0 == channel.id }
            notify("已取消收藏：\(channel.name)")
        } else {
            config.favorites.append(channel.id)
            notify("已收藏：\(channel.name)")
        }
        config.save()
    }

    func closeAllPanels() {
        panel = .none
    }
}
