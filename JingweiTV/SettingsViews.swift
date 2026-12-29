import SwiftUI

private struct SettingRow<Content: View>: View {
    let title: String
    let subtitle: String?
    let content: Content

    init(title: String, subtitle: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14, weight: .medium)).foregroundColor(.white)
                if let subtitle {
                    Text(subtitle).font(.system(size: 11)).foregroundColor(Theme.textMuted)
                }
            }
            Spacer()
            content
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassCard(cornerRadius: 8)
    }
}

private struct PanelShell<Content: View>: View {
    let title: String
    let onBack: () -> Void
    let content: Content

    init(title: String, onBack: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.title = title
        self.onBack = onBack
        self.content = content()
    }

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                HStack {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left").font(.system(size: 16, weight: .bold))
                            .foregroundColor(Theme.accentLight)
                    }
                    Text(title).font(.system(size: 17, weight: .bold)).foregroundColor(Theme.accentLight)
                    Spacer()
                    Button(action: onBack) {
                        Image(systemName: "xmark").font(.system(size: 14, weight: .bold))
                            .foregroundColor(Theme.textSub)
                    }
                }
                .padding(.horizontal, 16)
                .frame(height: 52)
                .background(Theme.accent.opacity(0.12))

                ScrollView { content.padding(14) }
            }
            .frame(width: geo.size.width * 0.56)
            .frame(maxHeight: .infinity, alignment: .leading)
            .background(
                LinearGradient(colors: [Theme.glassTop, Theme.glassBottom], startPoint: .top, endPoint: .bottom)
                    .opacity(0.96)
            )
            .overlay(Rectangle().fill(Theme.divider).frame(width: 1), alignment: .trailing)
        }
        .ignoresSafeArea(edges: .vertical)
    }
}

struct UISettingsView: View {
    @ObservedObject var state: AppState

    var body: some View {
        let cfg = state.config
        PanelShell(title: "界面设置", onBack: { state.panel = .quickMenu }) {
            VStack(spacing: 10) {
                SettingRow(title: "显示时间", subtitle: "默认右上角") {
                    Toggle("", isOn: Binding(get: { cfg.showTime }, set: { cfg.showTime = $0; cfg.save() }))
                        .labelsHidden().tint(Theme.accent)
                }
                SettingRow(title: "显示网速", subtitle: "默认右下角") {
                    Toggle("", isOn: Binding(get: { cfg.showSpeed }, set: { cfg.showSpeed = $0; cfg.save() }))
                        .labelsHidden().tint(Theme.accent)
                }
                positionRow(title: "时间位置", value: Binding(get: { cfg.timePosition }, set: { cfg.timePosition = $0; cfg.save() }))
                positionRow(title: "网速位置", value: Binding(get: { cfg.speedPosition }, set: { cfg.speedPosition = $0; cfg.save() }))
                SettingRow(title: "时间/网速透明度", subtitle: "\(Int(cfg.overlayOpacity * 100))%") {
                    Slider(value: Binding(get: { cfg.overlayOpacity }, set: { cfg.overlayOpacity = $0; cfg.save() }),
                           in: 0.2...1.0)
                        .frame(width: 160).tint(Theme.accent)
                }
                SettingRow(title: "换台反转") {
                    Toggle("", isOn: Binding(get: { cfg.reverseSwitch }, set: { cfg.reverseSwitch = $0; cfg.save() }))
                        .labelsHidden().tint(Theme.accent)
                }
                SettingRow(title: "跨选分类") {
                    Toggle("", isOn: Binding(get: { cfg.crossGroup }, set: { cfg.crossGroup = $0; cfg.save() }))
                        .labelsHidden().tint(Theme.accent)
                }
                Button("恢复默认（时间右上 · 网速右下）") {
                    cfg.restoreDefaultUI()
                    state.notify("已恢复默认界面布局")
                }
                .font(.system(size: 14, weight: .semibold)).foregroundColor(.white)
                .frame(maxWidth: .infinity).padding(.vertical, 11)
                .glassCard(cornerRadius: 8)

                Button("更多界面设置") { state.panel = .moreSettings }
                    .font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.accentLight)
                    .frame(maxWidth: .infinity).padding(.vertical, 11)
                    .glassCard(cornerRadius: 8)
            }
        }
    }

    private func positionRow(title: String, value: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 14, weight: .medium)).foregroundColor(.white)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 6) {
                ForEach(Array(Theme.timePositions.enumerated()), id: \.offset) { index, label in
                    Button(label) {
                        value.wrappedValue = index
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(value.wrappedValue == index ? .white : Theme.textSub)
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
                    .background(value.wrappedValue == index ? Theme.accent.opacity(0.42) : Color.clear)
                    .glassCard(cornerRadius: 6)
                }
            }
        }
        .padding(14)
        .glassCard(cornerRadius: 8)
    }
}

struct MoreSettingsView: View {
    @ObservedObject var state: AppState

    var body: some View {
        let cfg = state.config
        PanelShell(title: "更多界面设置", onBack: { state.panel = .quickMenu }) {
            VStack(spacing: 10) {
                SettingRow(title: "显示解码信息") {
                    Toggle("", isOn: Binding(get: { cfg.showDecodeInfo }, set: { cfg.showDecodeInfo = $0; cfg.save() }))
                        .labelsHidden().tint(Theme.accent)
                }
                SettingRow(title: "允许 RTMP 源", subtitle: "VLCKit 解码") {
                    Toggle("", isOn: Binding(get: { cfg.allowRTMP }, set: { cfg.allowRTMP = $0; cfg.save() }))
                        .labelsHidden().tint(Theme.accent)
                }
                SettingRow(title: "允许 RTSP 源", subtitle: "VLCKit 解码") {
                    Toggle("", isOn: Binding(get: { cfg.allowRTSP }, set: { cfg.allowRTSP = $0; cfg.save() }))
                        .labelsHidden().tint(Theme.accent)
                }
                SettingRow(title: "手动更新订阅") {
                    Button("更新") {
                        Task {
                            await state.refreshChannels(force: true)
                            await state.epg.refresh(force: true)
                        }
                    }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(.white)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .glassCard(cornerRadius: 6)
                }
                SettingRow(title: "清空 EPG 缓存") {
                    Button("清空") { state.epg.clear() }
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(.white)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .glassCard(cornerRadius: 6)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("操作说明").font(.system(size: 14, weight: .bold)).foregroundColor(Theme.accentLight)
                    Text("• 点击画面左侧打开频道列表，点击右侧显示频道信息\n• 长按画面或点击右上角 ☰ 打开菜单\n• 频道列表中长按频道可收藏\n• 节目单左栏切换频道、中栏按日期跳转、右栏点击历史节目回看\n• 本应用为空壳框架，不预置任何直播源或 EPG 地址")
                        .font(.system(size: 12)).foregroundColor(Theme.textSub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
                .glassCard(cornerRadius: 8)
            }
        }
    }
}

struct SubscriptionConfigView: View {
    @ObservedObject var state: AppState
    @State private var tab = 0
    @State private var editingSource: SourceItem? = nil
    @State private var newSourceName = ""
    @State private var newSourceURL = ""
    @State private var editingEpg: EpgConfig? = nil
    @State private var newEpgName = ""
    @State private var newEpgURL = ""
    @State private var templateText = ""

    var body: some View {
        let cfg = state.config
        PanelShell(title: "订阅配置", onBack: { state.panel = .quickMenu }) {
            VStack(spacing: 12) {
                Text("空壳版不内置任何聚合直播源或 EPG 地址，以下内容全部由你自行填写。")
                    .font(.system(size: 11)).foregroundColor(Theme.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 6) {
                    tabButton(0, title: "直播源")
                    tabButton(1, title: "EPG")
                    tabButton(2, title: "回看模板")
                }

                if tab == 0 {
                    VStack(spacing: 10) {
                        sourceForm(cfg: cfg)
                        ForEach(cfg.sources) { item in
                            sourceRow(cfg: cfg, item: item)
                        }
                        if cfg.sources.isEmpty {
                            emptyHint("尚未添加直播源")
                        }
                    }
                } else if tab == 1 {
                    VStack(spacing: 10) {
                        epgForm(cfg: cfg)
                        ForEach(cfg.epgConfigs) { item in
                            epgRow(cfg: cfg, item: item)
                        }
                        if cfg.epgConfigs.isEmpty {
                            emptyHint("尚未添加 EPG 订阅")
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("回看地址模板（留空默认追加 ?playseek=开始-结束）")
                            .font(.system(size: 13, weight: .medium)).foregroundColor(.white)
                        Text("支持占位符：{url}{start}{end}{start_hms}{end_hms}{date}{start_ts}{end_ts}{range}")
                            .font(.system(size: 11)).foregroundColor(Theme.textMuted)
                        TextEditor(text: $templateText)
                            .font(.system(size: 12, design: .monospaced))
                            .frame(height: 80)
                            .glassCard(cornerRadius: 8)
                            .onAppear { templateText = cfg.catchupTemplate }
                        Button("保存模板") {
                            cfg.catchupTemplate = templateText
                            cfg.save()
                            state.notify("回看地址模板已保存")
                        }
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 9)
                        .glassCard(cornerRadius: 8)
                    }
                    .padding(14)
                    .glassCard(cornerRadius: 10)
                }
            }
        }
    }

    private func tabButton(_ index: Int, title: String) -> some View {
        Button(title) {
            tab = index
        }
        .font(.system(size: 13, weight: .semibold))
        .foregroundColor(tab == index ? .white : Theme.textSub)
        .frame(maxWidth: .infinity).padding(.vertical, 9)
        .background(tab == index ? Theme.accent.opacity(0.42) : Color.clear)
        .glassCard(cornerRadius: 8)
    }

    private func emptyHint(_ text: String) -> some View {
        Text(text).font(.system(size: 13)).foregroundColor(Theme.textMuted)
            .frame(maxWidth: .infinity).padding(.vertical, 20)
            .glassCard(cornerRadius: 8)
    }

    private func sourceForm(cfg: ConfigStore) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(editingSource == nil ? "添加直播源（txt / m3u / m3u8）" : "编辑直播源")
                .font(.system(size: 13, weight: .bold)).foregroundColor(Theme.accentLight)
            TextField("名称（可选）", text: $newSourceName)
                .textFieldStyle(.plain).font(.system(size: 13)).foregroundColor(.white)
                .padding(9).glassCard(cornerRadius: 6)
            TextField("http/https 订阅地址", text: $newSourceURL)
                .textFieldStyle(.plain).font(.system(size: 12)).foregroundColor(.white)
                .autocapitalization(.none).disableAutocorrection(true)
                .padding(9).glassCard(cornerRadius: 6)
            HStack(spacing: 8) {
                Button("保存") {
                    let url = newSourceURL.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard url.hasPrefix("http://") || url.hasPrefix("https://") else {
                        state.notify("请输入有效的 http/https 地址"); return
                    }
                    if let old = editingSource {
                        cfg.sources.removeAll { $0.id == old.id }
                    }
                    if !cfg.sources.contains(where: { $0.url == url }) {
                        cfg.sources.append(SourceItem(name: newSourceName.isEmpty ? "自定义源" : newSourceName, url: url))
                    }
                    cfg.save()
                    newSourceName = ""; newSourceURL = ""; editingSource = nil
                    Task { await state.refreshChannels(force: true) }
                }
                .font(.system(size: 13, weight: .semibold)).foregroundColor(.white)
                .frame(maxWidth: .infinity).padding(.vertical, 8).glassCard(cornerRadius: 6)

                if editingSource != nil {
                    Button("取消") {
                        editingSource = nil; newSourceName = ""; newSourceURL = ""
                    }
                    .font(.system(size: 13)).foregroundColor(Theme.textSub)
                }
            }
        }
        .padding(14).glassCard(cornerRadius: 10)
    }

    private func sourceRow(cfg: ConfigStore, item: SourceItem) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.system(size: 13, weight: .semibold)).foregroundColor(.white)
                Text(item.url).font(.system(size: 10)).foregroundColor(Theme.textMuted).lineLimit(1)
            }
            Spacer(minLength: 0)
            if cfg.activeSourceURL == item.url {
                Text("✓ 当前").font(.system(size: 10, weight: .bold)).foregroundColor(Theme.accentLight)
            }
            Button(item.enabled ? "启用" : "停用") {
                if let idx = cfg.sources.firstIndex(where: { $0.id == item.id }) {
                    cfg.sources[idx].enabled.toggle()
                    cfg.save()
                    Task { await state.refreshChannels(force: true) }
                }
            }.font(.system(size: 11)).foregroundColor(Theme.textSub)
            Button("切换") {
                cfg.activeSourceURL = cfg.activeSourceURL == item.url ? "" : item.url
                cfg.save()
                Task { await state.refreshChannels(force: true) }
            }.font(.system(size: 11)).foregroundColor(Theme.accentLight)
            Button("编辑") {
                editingSource = item; newSourceName = item.name; newSourceURL = item.url
            }.font(.system(size: 11)).foregroundColor(Theme.textSub)
            Button("删除") {
                cfg.sources.removeAll { $0.id == item.id }
                cfg.save()
                Task { await state.refreshChannels(force: true) }
            }.font(.system(size: 11)).foregroundColor(.orange)
        }
        .padding(12).glassCard(cornerRadius: 8)
    }

    private func epgForm(cfg: ConfigStore) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(editingEpg == nil ? "添加 EPG（XMLTV）" : "编辑 EPG")
                .font(.system(size: 13, weight: .bold)).foregroundColor(Theme.accentLight)
            TextField("名称（可选）", text: $newEpgName)
                .textFieldStyle(.plain).font(.system(size: 13)).foregroundColor(.white)
                .padding(9).glassCard(cornerRadius: 6)
            TextField("http/https XMLTV 地址", text: $newEpgURL)
                .textFieldStyle(.plain).font(.system(size: 12)).foregroundColor(.white)
                .autocapitalization(.none).disableAutocorrection(true)
                .padding(9).glassCard(cornerRadius: 6)
            HStack(spacing: 8) {
                Button("保存") {
                    let url = newEpgURL.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard url.hasPrefix("http://") || url.hasPrefix("https://") else {
                        state.notify("请输入有效的 http/https 地址"); return
                    }
                    if let old = editingEpg { cfg.epgConfigs.removeAll { $0.id == old.id } }
                    if !cfg.epgConfigs.contains(where: { $0.url == url }) {
                        cfg.epgConfigs.append(EpgConfig(name: newEpgName.isEmpty ? "EPG" : newEpgName, url: url))
                    }
                    cfg.save()
                    newEpgName = ""; newEpgURL = ""; editingEpg = nil
                    Task { await state.epg.refresh(force: true) }
                }
                .font(.system(size: 13, weight: .semibold)).foregroundColor(.white)
                .frame(maxWidth: .infinity).padding(.vertical, 8).glassCard(cornerRadius: 6)

                if editingEpg != nil {
                    Button("取消") { editingEpg = nil; newEpgName = ""; newEpgURL = "" }
                        .font(.system(size: 13)).foregroundColor(Theme.textSub)
                }
            }
        }
        .padding(14).glassCard(cornerRadius: 10)
    }

    private func epgRow(cfg: ConfigStore, item: EpgConfig) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.system(size: 13, weight: .semibold)).foregroundColor(.white)
                Text(item.url).font(.system(size: 10)).foregroundColor(Theme.textMuted).lineLimit(1)
            }
            Spacer(minLength: 0)
            if cfg.activeEpgURL == item.url {
                Text("✓ 当前").font(.system(size: 10, weight: .bold)).foregroundColor(Theme.accentLight)
            }
            Button("切换") {
                cfg.activeEpgURL = item.url
                cfg.save()
                Task { await state.epg.refresh(force: true) }
            }.font(.system(size: 11)).foregroundColor(Theme.accentLight)
            Button("编辑") {
                editingEpg = item; newEpgName = item.name; newEpgURL = item.url
            }.font(.system(size: 11)).foregroundColor(Theme.textSub)
            Button("删除") {
                cfg.epgConfigs.removeAll { $0.id == item.id }
                cfg.save()
                state.epg.clear()
            }.font(.system(size: 11)).foregroundColor(.orange)
        }
        .padding(12).glassCard(cornerRadius: 8)
    }
}

struct StreamConfigView: View {
    @ObservedObject var state: AppState
    @State private var newURL = ""

    var body: some View {
        let cfg = state.config
        let channel = state.currentChannel
        let key = channel.map { cfg.customStreamKey(group: $0.group, name: $0.name) } ?? ""
        let custom = cfg.customStreams[key] ?? []

        PanelShell(title: "频道线路配置", onBack: { state.panel = .quickMenu }) {
            VStack(spacing: 10) {
                Text(channel.map { "当前频道：\($0.name)（\($0.lineCount) 条线路）" } ?? "尚未选择频道")
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let channel {
                    ForEach(Array(channel.allUrls().enumerated()), id: \.offset) { index, url in
                        HStack {
                            Text("线路 \(index + 1)").font(.system(size: 11)).foregroundColor(Theme.accentLight)
                            Text(url).font(.system(size: 11)).foregroundColor(Theme.textSub).lineLimit(1)
                            Spacer()
                            Button("播放") { state.switchLine(to: index) }
                                .font(.system(size: 11)).foregroundColor(Theme.accentLight)
                        }
                        .padding(10).glassCard(cornerRadius: 6)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("追加自定义线路").font(.system(size: 13, weight: .bold)).foregroundColor(Theme.accentLight)
                    TextField("http/https 地址", text: $newURL)
                        .textFieldStyle(.plain).font(.system(size: 12)).foregroundColor(.white)
                        .autocapitalization(.none).disableAutocorrection(true)
                        .padding(9).glassCard(cornerRadius: 6)
                    Button("添加线路") {
                        let url = newURL.trimmingCharacters(in: .whitespacesAndNewlines)
                        let lower = url.lowercased()
                        let schemes = ["http://", "https://", "rtmp://", "rtmps://", "rtsp://", "rtsps://"]
                        guard schemes.contains(where: { lower.hasPrefix($0) }) else {
                            state.notify("请输入 http/https/rtmp/rtsp 地址"); return
                        }
                        guard !key.isEmpty else { state.notify("请先选择频道"); return }
                        var list = cfg.customStreams[key] ?? []
                        if !list.contains(url) { list.append(url) }
                        cfg.customStreams[key] = list
                        cfg.save()
                        newURL = ""
                        Task { await state.refreshChannels(force: true) }
                    }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 8).glassCard(cornerRadius: 6)
                }
                .padding(14).glassCard(cornerRadius: 10)

                ForEach(Array(custom.enumerated()), id: \.offset) { index, url in
                    HStack {
                        Text("自定义 \(index + 1)").font(.system(size: 11)).foregroundColor(Theme.textMuted)
                        Text(url).font(.system(size: 11)).foregroundColor(Theme.textSub).lineLimit(1)
                        Spacer()
                        Button("删除") {
                            var list = cfg.customStreams[key] ?? []
                            if index < list.count {
                                list.remove(at: index)
                                cfg.customStreams[key] = list
                                cfg.save()
                                Task { await state.refreshChannels(force: true) }
                            }
                        }.font(.system(size: 11)).foregroundColor(.orange)
                    }
                    .padding(10).glassCard(cornerRadius: 6)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("协议支持").font(.system(size: 13, weight: .bold)).foregroundColor(Theme.accentLight)
                    Text("双引擎解码：AVPlayer 支持 HLS / HTTPS / MP4；VLCKit(FFmpeg) 支持 RTMP / RTMPS / RTSP / RTSPS / FLV / TS 等协议与格式，AVPlayer 播放失败时会自动切换到 VLC 解码。")
                        .font(.system(size: 11)).foregroundColor(Theme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14).glassCard(cornerRadius: 10)
            }
        }
    }
}
