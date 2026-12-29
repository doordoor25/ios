import SwiftUI

struct CatchupView: View {
    @ObservedObject var state: AppState
    @State private var selectedChannelID: String = ""
    @State private var highlightedDate: String = ""
    @State private var didLocate = false

    private var channels: [TVChannel] {
        let list = state.groupChannels
        return list.isEmpty ? state.channels : list
    }

    private var selectedChannel: TVChannel? {
        channels.first { $0.id == selectedChannelID } ?? state.currentChannel ?? channels.first
    }

    private var programs: [Program] {
        selectedChannel.map { state.epg.programs(for: $0) } ?? []
    }

    /// 中栏逐日日期轴：今天前 6 天至今天后 2 天，并补充 EPG 实际覆盖的日期。
    private var dateAxis: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var days = (-6...2).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        var keys = Set(days.map { dateKey($0) })
        for p in programs {
            let day = calendar.startOfDay(for: Date(timeIntervalSince1970: p.start))
            let key = dateKey(day)
            if !keys.contains(key) {
                keys.insert(key)
                days.append(day)
            }
        }
        return days.sorted()
    }

    private struct ProgramItem: Identifiable {
        let program: Program
        let isLive: Bool
        var id: String { program.id }
    }

    private var groupedPrograms: [(key: String, date: Date, items: [ProgramItem])] {
        let now = Date().timeIntervalSince1970
        let calendar = Calendar.current
        var result: [(key: String, date: Date, items: [ProgramItem])] = []
        for p in programs {
            let day = calendar.startOfDay(for: Date(timeIntervalSince1970: p.start))
            let key = dateKey(day)
            let isLive = p.start <= now && now < p.end
            if let idx = result.firstIndex(where: { $0.key == key }) {
                result[idx].items.append(ProgramItem(program: p, isLive: isLive))
            } else {
                result.append((key, day, [ProgramItem(program: p, isLive: isLive)]))
            }
        }
        return result
    }

    private var locateID: String? {
        let now = Date().timeIntervalSince1970
        guard let liveIndex = programs.firstIndex(where: { $0.start <= now && now < $0.end }) else { return nil }
        let target = max(0, liveIndex - 3)
        return programs[target].id
    }

    var body: some View {
        GeometryReader { geo in
            ScrollViewReader { proxy in
            HStack(spacing: 0) {
                // 左侧竖排「频道组 «」
                Button { state.panel = .channels } label: {
                    VStack(spacing: 6) {
                        Text("频\n道\n组\n«")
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

                // 左栏：当前分组频道
                VStack(spacing: 0) {
                    columnHeader("频道")
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(channels) { ch in
                                let isSelected = selectedChannel?.id == ch.id
                                let current = state.epg.currentProgram(for: ch)
                                Button {
                                    selectedChannelID = ch.id
                                    highlightedDate = dateKey(Date())
                                } label: {
                                    HStack(spacing: 6) {
                                        Text(String(format: "%02d", (state.channels.firstIndex(where: { $0.id == ch.id }) ?? 0) + 1))
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            .foregroundColor(isSelected ? Theme.accentLight : Theme.textMuted)
                                            .frame(width: 26, height: 20)
                                            .background(Theme.accent.opacity(isSelected ? 0.32 : 0.12))
                                            .cornerRadius(4)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(ch.name)
                                                .font(.system(size: 12, weight: isSelected ? .bold : .medium))
                                                .foregroundColor(isSelected ? Theme.accentLight : .white)
                                                .lineLimit(1)
                                            Text(current?.title ?? "")
                                                .font(.system(size: 10))
                                                .foregroundColor(Theme.textMuted)
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 0)
                                    }
                                    .padding(.horizontal, 6).padding(.vertical, 6)
                                    .background(isSelected ? Theme.accent.opacity(0.20) : Color.clear)
                                    .overlay(
                                        Rectangle().fill(isSelected ? Theme.accentLight : Color.clear)
                                            .frame(width: 3), alignment: .leading
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .frame(width: (geo.size.width - 44 - 88) * 0.42)

                Rectangle().fill(Theme.divider).frame(width: 1)

                // 中栏：逐日日期轴
                VStack(spacing: 0) {
                    columnHeader("日期")
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(dateAxis, id: \.self) { day in
                                let key = dateKey(day)
                                let active = highlightedDate == key || (highlightedDate.isEmpty && key == dateKey(Date()))
                                Button {
                                    highlightedDate = key
                                    if let first = groupedPrograms.first(where: { $0.key == key })?.items.first {
                                        let pid = first.program.id == locateID ? "LOCATE" : "PROG_\(key)_\(first.program.id)"
                                        withAnimation { proxy.scrollTo(pid, anchor: .top) }
                                    }
                                } label: {
                                    VStack(spacing: 1) {
                                        Text(dayLabel(day))
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(active ? .white : Theme.textSub)
                                        Text(shortDate(day))
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundColor(active ? Theme.accentLight : Theme.textMuted)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(active ? Theme.accent.opacity(0.32) : Color.clear)
                                    .cornerRadius(6)
                                    .padding(.horizontal, 3)
                                }
                                .buttonStyle(.plain)
                                .id("DATE_\(key)")
                            }
                        }
                    }
                }
                .frame(width: 88)
                .background(Color(red: 0.04, green: 0.09, blue: 0.14, opacity: 0.55))
                .onAppear {
                    highlightedDate = dateKey(Date())
                    proxy.scrollTo("DATE_\(dateKey(Date()))", anchor: .center)
                }

                Rectangle().fill(Theme.divider).frame(width: 1)

                // 右栏：所选频道全部节目（连续滚动）
                VStack(spacing: 0) {
                        HStack {
                            columnHeader(selectedChannel?.name ?? "节目")
                            Spacer()
                            Button { state.closeAllPanels() } label: {
                                Image(systemName: "xmark").font(.system(size: 12, weight: .bold))
                                    .foregroundColor(Theme.textSub)
                            }.padding(.trailing, 8)
                        }
                        if programs.isEmpty {
                            VStack(spacing: 10) {
                                Text("暂无 EPG 节目数据")
                                    .font(.system(size: 13))
                                    .foregroundColor(Theme.textSub)
                                Text("可在「订阅配置 → EPG配置」中添加节目源")
                                    .font(.system(size: 11))
                                    .foregroundColor(Theme.textMuted)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            ScrollView {
                                LazyVStack(spacing: 2) {
                                    ForEach(groupedPrograms, id: \.key) { section in
                                        ForEach(section.items) { item in
                                            let program = item.program
                                            let isLive = item.isLive
                                            let isPast = program.end <= Date().timeIntervalSince1970
                                            let isFuture = program.start > Date().timeIntervalSince1970
                                            Button {
                                                if let channel = selectedChannel {
                                                    if isFuture {
                                                        state.notify("节目尚未开播")
                                                    } else if isLive {
                                                        state.play(channel: channel)
                                                        state.closeAllPanels()
                                                    } else {
                                                        state.playCatchup(program, channel: channel)
                                                        state.closeAllPanels()
                                                    }
                                                }
                                            } label: {
                                                HStack(spacing: 6) {
                                                    VStack(alignment: .leading, spacing: 2) {
                                                        Text("\(clockString(program.start)) - \(clockString(program.end))")
                                                            .font(.system(size: 10, design: .monospaced))
                                                            .foregroundColor(isLive ? Theme.accentLight : Theme.textMuted)
                                                        Text(program.title)
                                                            .font(.system(size: 12, weight: isLive ? .bold : .regular))
                                                            .foregroundColor(isLive ? .white : (isPast ? Theme.textSub : Theme.textMuted))
                                                            .lineLimit(1)
                                                    }
                                                    Spacer(minLength: 0)
                                                    if isLive {
                                                        Text("直播")
                                                            .font(.system(size: 10, weight: .bold))
                                                            .foregroundColor(Theme.accentLight)
                                                            .padding(.horizontal, 6).padding(.vertical, 3)
                                                            .background(Theme.accent.opacity(0.35))
                                                            .cornerRadius(4)
                                                    }
                                                }
                                                .padding(.horizontal, 8).padding(.vertical, 6)
                                                .background(isLive ? Theme.accent.opacity(0.24) : Color.clear)
                                                .overlay(
                                                    Rectangle().fill(isLive ? Theme.accentLight : Color.clear)
                                                        .frame(width: 3), alignment: .leading
                                                )
                                            }
                                            .buttonStyle(.plain)
                                            .id(program.id == locateID ? "LOCATE" : "PROG_\(section.key)_\(program.id)")
                                            .onAppear { highlightedDate = section.key }
                                        }
                                    }
                                }
                            }
                            .onAppear {
                                guard !didLocate else { return }
                                didLocate = true
                                if locateID != nil {
                                    proxy.scrollTo("LOCATE", anchor: .top)
                                } else if let first = groupedPrograms.first {
                                    proxy.scrollTo("PROG_\(first.key)_\(first.items[0].program.id)", anchor: .top)
                                }
                            }
                            .onChange(of: selectedChannelID) { _ in
                                didLocate = false
                                DispatchQueue.main.async {
                                    if locateID != nil { proxy.scrollTo("LOCATE", anchor: .top) }
                                }
                            }
                        }
                }
            }
            .background(
                LinearGradient(colors: [Theme.glassTop, Theme.glassBottom], startPoint: .top, endPoint: .bottom)
                    .opacity(0.94)
            )
            }
        }
        .frame(width: UIScreen.main.bounds.width * 0.58)
        .ignoresSafeArea(edges: .vertical)
        .onAppear {
            if selectedChannelID.isEmpty { selectedChannelID = state.currentChannel?.id ?? channels.first?.id ?? "" }
            highlightedDate = dateKey(Date())
        }
    }

    private func columnHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(Theme.accentLight)
            .frame(height: 40)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 8)
            .background(Theme.accent.opacity(0.12))
    }

    private func dateKey(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.timeZone = TimeZone.current
        return fmt.string(from: date)
    }

    private func shortDate(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "MM.dd"
        fmt.timeZone = TimeZone.current
        return fmt.string(from: date)
    }

    private func dayLabel(_ date: Date) -> String {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let diff = calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: date)).day else { return "" }
        switch diff {
        case 0: return "今天"
        case -1: return "昨天"
        case 1: return "明天"
        case 2: return "后天"
        default:
            let fmt = DateFormatter()
            fmt.dateFormat = "EEE"
            fmt.locale = Locale(identifier: "zh_CN")
            fmt.timeZone = TimeZone.current
            return fmt.string(from: date)
        }
    }

    private func clockString(_ time: TimeInterval) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm"
        fmt.timeZone = TimeZone.current
        return fmt.string(from: Date(timeIntervalSince1970: time))
    }
}
