import SwiftUI
import UIKit

struct QuickMenuView: View {
    @ObservedObject var state: AppState
    @State private var activeSection: Int = 0

    private let titles = ["线路选择", "画面比例", "播放解码", "超时换源", "订阅配置", "直播地址", "界面设置", "退出直播"]

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                // 左侧子选项列
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: topPadding(geo.size.height))
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(sections[activeSection].options) { option in
                                Button {
                                    option.action()
                                    if !option.keepOpen { state.closeAllPanels() }
                                } label: {
                                    HStack(spacing: 8) {
                                        if option.selected {
                                            Image(systemName: "checkmark").font(.system(size: 12, weight: .bold))
                                                .foregroundColor(Theme.accentLight)
                                        }
                                        Text(option.label)
                                            .font(.system(size: 15, weight: .medium))
                                            .foregroundColor(option.selected ? Theme.accentLight : .white)
                                            .lineLimit(1)
                                        Spacer(minLength: 0)
                                    }
                                    .padding(.horizontal, 22)
                                    .frame(height: rowHeight(geo.size.height, count: sections[activeSection].options.count))
                                    .background(option.selected ? Theme.accent.opacity(0.22) : Color.clear)
                                    .overlay(
                                        Rectangle().fill(Theme.accentLight.opacity(0.7))
                                            .frame(width: 3), alignment: .leading
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .frame(width: geo.size.width * 0.46)
                .background(Color(red: 0.03, green: 0.08, blue: 0.13, opacity: 0.90))

                Rectangle().fill(Theme.divider).frame(width: 1)

                // 右侧主菜单 8 项，紧凑上排，下方留白
                VStack(spacing: 0) {
                    Color.clear.frame(height: topPadding(geo.size.height))
                    ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                        Button {
                            activeSection = index
                        } label: {
                            Text(title)
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(activeSection == index ? Theme.accentLight : .white)
                                .shadow(color: .black.opacity(0.5), radius: 2)
                                .frame(maxWidth: .infinity)
                                .frame(height: rowHeight(geo.size.height, count: titles.count))
                                .background(activeSection == index ? Theme.accent.opacity(0.30) : Color.clear)
                                .overlay(
                                    Rectangle().fill(activeSection == index ? Theme.accentLight : Color.clear)
                                        .frame(width: 3), alignment: .trailing
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 0)
                }
                .frame(width: geo.size.width * 0.54)
                .background(
                    LinearGradient(colors: [Theme.glassTop, Theme.glassBottom], startPoint: .top, endPoint: .bottom)
                        .opacity(0.88)
                )
            }
        }
        .ignoresSafeArea(edges: .vertical)
    }

    private func topPadding(_ height: CGFloat) -> CGFloat {
        max(56, height * 0.07)
    }

    private func rowHeight(_ height: CGFloat, count: Int) -> CGFloat {
        let preferred = height * 0.078
        let maxFit = (height - topPadding(height)) / CGFloat(max(1, count))
        return max(44, min(preferred, maxFit))
    }

    private var sections: [MenuSection] {
        let cfg = state.config
        let channel = state.currentChannel
        let sources = cfg.sources
        let epgs = cfg.epgConfigs

        let lineOptions = (channel?.allUrls() ?? []).enumerated().map { index, _ in
            MenuOption(label: "线路 \(index + 1)", selected: index == state.lineIndex) {
                state.switchLine(to: index)
            }
        }

        let aspectOptions = Theme.aspectLabels.map { mode, label in
            MenuOption(label: label, selected: cfg.aspectMode == mode) {
                cfg.aspectMode = mode
                cfg.save()
                state.notify("已设置画面比例：\(label)")
            }
        }

        let decoderOptions = [
            MenuOption(label: "系统解码（AVPlayer）", selected: true, keepOpen: true) {
                state.notify("当前使用系统原生解码")
            },
            MenuOption(label: "说明", keepOpen: true) {
                state.notify("iOS 原生支持 HLS/HTTPS；RTMP/RTSP/FLV 需接入 VLCKit")
            }
        ]

        let timeoutOptions = Theme.timeoutLabels.map { sec, label in
            MenuOption(label: label, selected: cfg.playTimeout == sec) {
                cfg.playTimeout = sec
                cfg.save()
                state.notify("已设置：\(label)")
            }
        }

        let subscriptionOptions = [
            MenuOption(label: "直播源配置（\(sources.count)）") { state.panel = .subscriptions },
            MenuOption(label: "EPG配置（\(epgs.count)）") { state.panel = .subscriptions },
            MenuOption(label: "频道线路配置") { state.panel = .streamConfig },
            MenuOption(label: "更新全部订阅", keepOpen: true) {
                Task { await state.refreshChannels(force: true); await state.epg.refresh(force: true) }
            },
            MenuOption(label: "刷新节目单", keepOpen: true) {
                Task { await state.epg.refresh(force: true) }
            }
        ]

        let urlOptions: [MenuOption] = {
            var list: [MenuOption] = []
            if state.catchupProgram != nil {
                list.append(MenuOption(label: "返回直播") { state.backToLive() })
            }
            list.append(MenuOption(label: "复制当前地址", keepOpen: true) {
                UIPasteboard.general.string = state.currentURL
                state.notify("直播地址已复制")
            })
            list.append(MenuOption(label: state.currentURL.isEmpty ? "当前无播放地址" : "当前：\(state.currentURL)", keepOpen: true) {})
            return list
        }()

        let uiOptions = [
            MenuOption(label: "显示时间：\(cfg.showTime ? "开" : "关")", selected: cfg.showTime, keepOpen: true) {
                cfg.showTime.toggle(); cfg.save()
            },
            MenuOption(label: "显示网速：\(cfg.showSpeed ? "开" : "关")", selected: cfg.showSpeed, keepOpen: true) {
                cfg.showSpeed.toggle(); cfg.save()
            },
            MenuOption(label: "界面设置") { state.panel = .uiSettings },
            MenuOption(label: "更多设置") { state.panel = .moreSettings }
        ]

        let exitOptions = [
            MenuOption(label: "停止播放并退出直播") { state.showExitConfirm = true }
        ]

        return [
            MenuSection(title: "线路选择", options: lineOptions.isEmpty ? [MenuOption(label: "暂无频道线路", keepOpen: true) {}] : lineOptions),
            MenuSection(title: "画面比例", options: aspectOptions),
            MenuSection(title: "播放解码", options: decoderOptions),
            MenuSection(title: "超时换源", options: timeoutOptions),
            MenuSection(title: "订阅配置", options: subscriptionOptions),
            MenuSection(title: "直播地址", options: urlOptions),
            MenuSection(title: "界面设置", options: uiOptions),
            MenuSection(title: "退出直播", options: exitOptions)
        ]
    }
}
