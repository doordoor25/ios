import SwiftUI

struct ChannelListView: View {
    @ObservedObject var state: AppState

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                // 左侧分组
                VStack(alignment: .leading, spacing: 0) {
                    header("频道组")
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(state.groups, id: \.self) { group in
                                Button {
                                    state.selectedGroup = group
                                    if let first = state.groupChannels.first {
                                        state.selectedChannelID = first.id
                                    }
                                } label: {
                                    Text(group)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(state.selectedGroup == group ? Theme.accentLight : Theme.textSub)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 9)
                                        .background(state.selectedGroup == group ? Theme.accent.opacity(0.22) : Color.clear)
                                        .overlay(
                                            Rectangle().fill(state.selectedGroup == group ? Theme.accentLight : Color.clear)
                                                .frame(width: 3), alignment: .leading
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .frame(width: geo.size.width * 0.23)

                Rectangle().fill(Theme.divider).frame(width: 1)

                // 右侧频道列表
                VStack(spacing: 0) {
                    HStack {
                        header("频道列表")
                        Spacer()
                        Button { state.closeAllPanels() } label: {
                            Image(systemName: "xmark").font(.system(size: 13, weight: .bold))
                                .foregroundColor(Theme.textSub)
                        }
                        .padding(.trailing, 10)
                    }
                    if state.channels.isEmpty {
                        VStack(spacing: 12) {
                            Text(state.refreshMessage.isEmpty ? "暂无频道" : state.refreshMessage)
                                .font(.system(size: 14))
                                .foregroundColor(Theme.textSub)
                            Button("订阅配置") { state.panel = .subscriptions }
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14).padding(.vertical, 7)
                                .glassCard(cornerRadius: 8)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 2) {
                                ForEach(Array(state.groupChannels.enumerated()), id: \.element.id) { index, ch in
                                    let number = state.channels.firstIndex(where: { $0.id == ch.id }).map { $0 + 1 } ?? index + 1
                                    let isPlaying = state.currentChannel?.id == ch.id
                                    let isFavorite = state.config.favorites.contains(ch.id)
                                    let program = state.epg.currentProgram(for: ch)
                                    Button {
                                        state.play(channel: ch)
                                        state.closeAllPanels()
                                    } label: {
                                        HStack(spacing: 8) {
                                            Text(String(format: "%02d", number))
                                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                                .foregroundColor(isPlaying ? Theme.accentLight : Theme.textMuted)
                                                .frame(width: 32, height: 22)
                                                .background(Theme.accent.opacity(isPlaying ? 0.28 : 0.12))
                                                .cornerRadius(5)
                                            VStack(alignment: .leading, spacing: 2) {
                                                HStack(spacing: 5) {
                                                    Text(ch.name)
                                                        .font(.system(size: 14, weight: isPlaying ? .bold : .medium))
                                                        .foregroundColor(isPlaying ? Theme.accentLight : .white)
                                                    if isFavorite {
                                                        Image(systemName: "star.fill").font(.system(size: 9))
                                                            .foregroundColor(.yellow)
                                                    }
                                                }
                                                Text(program?.title ?? "")
                                                    .font(.system(size: 11))
                                                    .foregroundColor(Theme.textMuted)
                                                    .lineLimit(1)
                                            }
                                            Spacer()
                                            if ch.lineCount > 1 {
                                                Text("\(ch.lineCount)路")
                                                    .font(.system(size: 10))
                                                    .foregroundColor(Theme.textMuted)
                                            }
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 7)
                                        .background(isPlaying ? Theme.accent.opacity(0.18) : Color.clear)
                                        .overlay(
                                            Rectangle().fill(isPlaying ? Theme.accentLight : Color.clear)
                                                .frame(width: 3), alignment: .leading
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    .simultaneousGesture(
                                        LongPressGesture(minimumDuration: 0.5).onEnded { _ in
                                            state.toggleFavorite(ch)
                                        }
                                    )
                                }
                            }
                        }
                    }
                }

                Rectangle().fill(Theme.divider).frame(width: 1)

                // 右侧竖排「节目单 »」
                Button {
                    state.panel = .catchup
                } label: {
                    VStack(spacing: 6) {
                        Text("节\n目\n单\n»")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(Theme.accentLight)
                            .multilineTextAlignment(.center)
                            .lineSpacing(3)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.accent.opacity(0.16))
                }
                .buttonStyle(.plain)
                .frame(width: 44)
            }
            .background(
                LinearGradient(colors: [Theme.glassTop, Theme.glassBottom], startPoint: .top, endPoint: .bottom)
                    .opacity(0.96)
            )
        }
        .frame(width: UIScreen.main.bounds.width * 0.74)
        .ignoresSafeArea(edges: .vertical)
        .overlay(
            Rectangle().fill(Theme.divider).frame(width: 1), alignment: .trailing
        )
    }

    private func header(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .bold))
            .foregroundColor(Theme.accentLight)
            .padding(.horizontal, 10)
            .frame(height: 44)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.accent.opacity(0.12))
    }
}
