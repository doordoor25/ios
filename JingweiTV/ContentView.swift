import SwiftUI

struct ContentView: View {
    @StateObject private var state = AppState()
    @State private var currentTime = Date()

    private let clockTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                PlayerLayerView(engine: state.engine)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { x in
                        if state.panel != .none {
                            state.closeAllPanels()
                        } else if x.x < geo.size.width * 0.34 {
                            state.panel = .channels
                        } else {
                            state.flashInfo()
                        }
                    }
                    .onLongPressGesture(minimumDuration: 0.45) {
                        if state.panel == .none { state.panel = .quickMenu }
                    }

                // 右上角菜单按钮（iPhone 无鼠标右键）
                if state.panel == .none {
                    Button {
                        state.panel = .quickMenu
                    } label: {
                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white)
                            .padding(10)
                            .glassCard(cornerRadius: 10)
                    }
                    .padding(.top, 44)
                    .padding(.trailing, 16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }

                // 回看角标
                if state.catchupProgram != nil && state.panel == .none {
                    Button {
                        state.backToLive()
                    } label: {
                        Text("回看中 · 返回直播")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(Theme.mint)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .glassCard(cornerRadius: 8)
                    }
                    .padding(.top, 52)
                    .padding(.leading, 18)
                }

                // 时间 / 网速（独立定位）
                if state.config.showTime {
                    Text(timeString)
                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.6), radius: 3)
                        .opacity(state.config.overlayOpacity)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment(for: state.config.timePosition))
                        .padding(20)
                        .allowsHitTesting(false)
                }
                if state.config.showSpeed {
                    Text(speedString)
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundColor(Theme.accentLight)
                        .shadow(color: .black.opacity(0.6), radius: 3)
                        .opacity(state.config.overlayOpacity)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment(for: state.config.speedPosition))
                        .padding(20)
                        .allowsHitTesting(false)
                }

                // 频道信息 + 解码信息（下边居中，3 秒后自动消失）
                if state.infoVisible && state.panel == .none {
                    VStack(spacing: 4) {
                        if let channel = state.currentChannel {
                            let number = state.channels.firstIndex(where: { $0.id == channel.id }).map { $0 + 1 } ?? 0
                            Text("\(String(format: "%02d", number))  \(channel.name)  [线路 \(state.lineIndex + 1)/\(channel.lineCount)]")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(Theme.accentLight)
                            if let program = state.currentProgram {
                                Text(program.title)
                                    .font(.system(size: 13))
                                    .foregroundColor(Theme.textSub)
                            }
                        } else {
                            Text("尚未选择频道")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(Theme.textSub)
                        }
                        if state.config.showDecodeInfo {
                            Text("\(state.engine.statusText)  ·  \(state.engine.resolution)  ·  \(state.engine.codec)  ·  \(String(format: "%.2f", state.engine.bitrateMbps)) Mbps")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(Theme.textMuted)
                        }
                        if !state.engine.errorMessage.isEmpty {
                            Text(state.engine.errorMessage)
                                .font(.system(size: 11))
                                .foregroundColor(.orange)
                        }
                    }
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glassBackground(cornerRadius: 12)
                    .padding(.bottom, 34)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .allowsHitTesting(false)
                }

                // 空壳引导
                if state.channels.isEmpty && state.panel == .none && !state.isRefreshing {
                    VStack(spacing: 14) {
                        Image(systemName: "tv")
                            .font(.system(size: 42))
                            .foregroundColor(Theme.accentLight)
                        Text("尚未配置直播源")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.white)
                        Text("本应用为空壳框架，不内置任何聚合直播源或节目单。\n请自行添加订阅源后开始观看。")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.textSub)
                            .multilineTextAlignment(.center)
                        Button("打开订阅配置") { state.panel = .subscriptions }
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .glassCard(cornerRadius: 10)
                    }
                    .padding(24)
                    .glassBackground(cornerRadius: 16)
                }

                // 提示条
                if !state.toast.isEmpty {
                    Text(state.toast)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .glassCard(cornerRadius: 8)
                        .padding(.top, 96)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .allowsHitTesting(false)
                }

                // 浮层面板
                switch state.panel {
                case .channels:
                    ChannelListView(state: state)
                case .catchup:
                    CatchupView(state: state)
                case .quickMenu:
                    QuickMenuView(state: state)
                case .uiSettings:
                    UISettingsView(state: state)
                case .moreSettings:
                    MoreSettingsView(state: state)
                case .subscriptions:
                    SubscriptionConfigView(state: state)
                case .streamConfig:
                    StreamConfigView(state: state)
                case .none:
                    EmptyView()
                }
            }
        }
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
        .alert("退出直播", isPresented: $state.showExitConfirm) {
            Button("取消", role: .cancel) {}
            Button("确认退出", role: .destructive) {
                state.catchupProgram = nil
                state.selectedChannelID = ""
                state.engine.stop()
                state.closeAllPanels()
            }
        } message: {
            Text("将停止当前播放并返回初始界面，是否继续？")
        }
        .onReceive(clockTimer) { currentTime = $0 }
        .task {
            await state.refreshChannels()
            await state.epg.refresh()
        }
    }

    private var timeString: String {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm:ss"
        fmt.locale = Locale(identifier: "en_US_POSIX")
        return fmt.string(from: currentTime)
    }

    private var speedString: String {
        String(format: "%.2f Mbps", state.engine.bitrateMbps)
    }

    private func alignment(for position: Int) -> Alignment {
        switch position {
        case 1: return .bottomTrailing
        case 2: return .topLeading
        case 3: return .bottomLeading
        case 4: return .top
        case 5: return .bottom
        default: return .topTrailing
        }
    }
}
