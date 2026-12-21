import SwiftUI
import NotchCore

extension HomeSectionID {
    var tab: NotchTab {
        switch self {
        case .music: .music
        case .prayer: .prayer
        case .tasks: .tasks
        case .claude: .claude
        case .calendar: .calendar
        case .clipboard: .clipboard
        }
    }
}

/// Home, as in Main.png: the sections side by side, first one on the right.
struct HomeTabView: View {
    let state: NotchState
    @AppStorage(Preferences.Key.homeLayout) private var layoutText = Preferences.Default.homeLayout

    var body: some View {
        let sections = HomeLayout(encoded: layoutText).visible
        HStack(spacing: 0) {
            ForEach(Array(sections.enumerated()), id: \.element) { index, section in
                if index > 0 {
                    Rectangle().fill(Tokens.divider).frame(width: 1).padding(.vertical, 18)
                }
                HomeSection(section: section, state: state)
                    .frame(width: section == .music ? 270 : nil)
                    .frame(maxWidth: section == .music ? 270 : .infinity)
            }
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .frame(height: 227, alignment: .top)
        .environment(\.layoutDirection, AppLanguage.direction)
    }
}

private struct HomeSection: View {
    let section: HomeSectionID
    let state: NotchState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            content
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.top, 14).padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private var header: some View {
        HStack(spacing: 6) {
            Button { state.select(section.tab) } label: {
                Text(headerKey)
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Tokens.secondaryText)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Spacer(minLength: 4)
            if section == .tasks { TasksLeft() }
        }
        .frame(height: 20)
    }

    private var headerKey: LocalizedStringKey {
        switch section {
        case .tasks: "home.tasks.title"
        case .claude: "claude.usage.title"
        case .calendar: "home.calendar.title"
        case .clipboard: "home.clipboard.title"
        default: section.titleKey
        }
    }

    @ViewBuilder private var content: some View {
        switch section {
        case .music: HomeMusic(state: state)
        case .prayer: HomePrayer()
        case .tasks: HomeTasks(state: state)
        case .claude: HomeClaude(state: state)
        case .calendar: HomeMonth()
        case .clipboard: HomeClipboard(state: state)
        }
    }
}

/// One line that says why a section is empty, with the action that fixes it.
private struct EmptyLine: View {
    let text: LocalizedStringKey
    var action: LocalizedStringKey?
    var perform: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(text).font(.system(size: 13)).foregroundStyle(Tokens.secondaryText).fixedSize(horizontal: false, vertical: true)
            if let action {
                Button(action: perform) {
                    Text(action).font(.system(size: 13, weight: .semibold)).foregroundStyle(Tokens.text)
                        .padding(.horizontal, 14).frame(height: 28)
                        .background(Capsule().fill(Tokens.controlFill))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 6)
    }
}

// MARK: Music

private struct HomeMusic: View {
    let state: NotchState
    private let store = MusicStore.shared

    var body: some View {
        if let info = store.info {
            HStack(alignment: .top, spacing: 12) {
                ArtworkView(image: store.artwork, radius: 12).frame(width: 84, height: 84)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: info.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Tokens.text).lineLimit(2)
                    if let artist = info.artist {
                        Text(verbatim: artist).font(.system(size: 13)).foregroundStyle(Tokens.secondaryText).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            VStack(spacing: 10) {
                progress(info)
                controls(info)
            }
        } else {
            EmptyLine(text: "home.music.empty")
        }
    }

    private func progress(_ info: NowPlayingInfo) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let position = info.position(at: context.date)
            let fraction = (info.duration ?? 0) > 0 ? min(max(position / (info.duration ?? 1), 0), 1) : 0
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Tokens.controlFill)
                    Capsule().fill(store.tint).frame(width: proxy.size.width * fraction)
                }
            }
            .frame(height: 4)
            .environment(\.layoutDirection, .leftToRight)
        }
    }

    private func controls(_ info: NowPlayingInfo) -> some View {
        HStack(spacing: 26) {
            button("backward.fill", enabled: store.canPrevious) { store.previous() }
            button(info.playing ? "pause.fill" : "play.fill", enabled: true, size: 22) { store.togglePlayPause() }
            button("forward.fill", enabled: store.canNext) { store.next() }
        }
        .frame(maxWidth: .infinity)
        .environment(\.layoutDirection, .leftToRight)
    }

    private func button(_ symbol: String, enabled: Bool, size: CGFloat = 16, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size)).foregroundStyle(Tokens.text.opacity(enabled ? 1 : 0.35))
                .frame(width: 32, height: 32).contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(!enabled)
    }
}

// MARK: Prayer

private struct HomePrayer: View {
    private let store = PrayerStore.shared

    var body: some View {
        let next = store.next
        let zone = store.today.timeZone
        VStack(alignment: .leading, spacing: 4) {
            Text(LocalizedStringKey(name(next.name))).font(.system(size: 15, weight: .semibold)).foregroundStyle(Tokens.text)
            Text(verbatim: Formatting.time(next.date, in: zone))
                .font(.system(size: 40, weight: .bold)).foregroundStyle(Tokens.text).monospacedDigit()
            TimelineView(.periodic(from: .now, by: 30)) { context in
                let minutes = max(Int((next.date.timeIntervalSince(AppClock.shifted(context.date)) / 60).rounded(.up)), 0)
                Text("home.prayer.in \(Formatting.duration(minutes: minutes))").font(.system(size: 14, weight: .medium)).foregroundStyle(Tokens.orange)
            }
        }
        HStack(spacing: 0) {
            ForEach(following(next), id: \.name) { time in
                VStack(spacing: 2) {
                    Text(LocalizedStringKey("prayer.name." + time.name.rawValue)).font(.system(size: 12)).foregroundStyle(Tokens.secondaryText)
                    Text(verbatim: Formatting.time(time.date, in: zone)).font(.system(size: 13, weight: .semibold)).foregroundStyle(Tokens.text).monospacedDigit()
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.top, 6)
    }

    private func following(_ next: PrayerTime) -> [PrayerTime] {
        let prayers = store.today.times.filter { $0.name.isPrayer && $0.date > next.date }
        return Array(prayers.prefix(3))
    }

    private func name(_ prayer: PrayerName) -> String {
        if prayer == .dhuhr, store.today.isFriday { return "prayer.name.jumuah" }
        return "prayer.name." + prayer.rawValue
    }
}

// MARK: Tasks

private struct TasksLeft: View {
    private let store = TaskStore.shared
    var body: some View {
        let left = store.home(count: 99).filter { !$0.isCompleted }.count
        if !store.connected.isEmpty, left > 0 {
            Text("home.tasks.left \(left)").font(.system(size: 12)).foregroundStyle(Tokens.secondaryText)
        }
    }
}

private struct HomeTasks: View {
    let state: NotchState
    private let store = TaskStore.shared
    @AppStorage(Preferences.Key.tasksHomeCount) private var count = Preferences.Default.tasksHomeCount

    var body: some View {
        if store.connected.isEmpty {
            EmptyLine(text: "home.tasks.connect.hint", action: "home.tasks.connect") { state.select(.tasks) }
        } else {
            let tasks = store.home(count: count)
            if tasks.isEmpty {
                EmptyLine(text: "tasks.empty")
            } else {
                VStack(spacing: 4) {
                    ForEach(tasks) { task in row(task) }
                }
            }
        }
    }

    private func row(_ task: TaskItem) -> some View {
        HStack(spacing: 8) {
            Button { store.toggle(task) } label: {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17)).foregroundStyle(task.isCompleted ? Tokens.green : Tokens.secondaryText)
                    .frame(width: 24, height: 24).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Text(verbatim: task.title).font(.system(size: 14)).lineLimit(1)
                .strikethrough(task.isCompleted)
                .foregroundStyle(task.isCompleted ? Tokens.secondaryText : Tokens.text)
            Spacer(minLength: 4)
            if case let .dateTime(date)? = task.due {
                Text(verbatim: Formatting.time(date)).font(.system(size: 12)).foregroundStyle(Tokens.secondaryText).monospacedDigit()
            }
        }
        .frame(height: 30)
    }
}

// MARK: Claude usage

private struct HomeClaude: View {
    let state: NotchState
    private let store = ClaudeStore.shared
    @AppStorage(Preferences.Key.claudeShow5h) private var show5h = true
    @AppStorage(Preferences.Key.claudeShowWeek) private var showWeek = true

    var body: some View {
        if !store.connected && store.usage.updated == nil {
            EmptyLine(text: "claude.usage.connect", action: "claude.connect") { state.select(.claude) }
        } else {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                let now = AppClock.shifted(context.date)
                VStack(spacing: 10) {
                    HStack(spacing: 14) {
                        if show5h { ring("claude.usage.5h", store.usage.fiveHour, now: now, resets: Self.countdown) }
                        if showWeek { ring("claude.usage.week", store.usage.sevenDay, now: now, resets: Self.weekday) }
                    }
                    if let updated = store.usage.updated {
                        Text("claude.usage.updated \(Formatting.time(updated))")
                            .font(.system(size: 11)).foregroundStyle(Tokens.secondaryText)
                    }
                }
            }
        }
    }

    private static func countdown(_ reset: Date, _ now: Date) -> String {
        Formatting.duration(minutes: max(Int(reset.timeIntervalSince(now) / 60), 1))
    }
    private static func weekday(_ reset: Date, _ now: Date) -> String { Formatting.weekday(reset) }

    private func ring(_ title: LocalizedStringKey, _ window: ClaudeUsageWindow?, now: Date,
                      resets: (Date, Date) -> String) -> some View {
        let reading = ClaudeUsage.reading(window, now: now)
        let percent = reading?.percent ?? 0
        let color = percent >= 75 ? Tokens.orange : Tokens.green
        return VStack(spacing: 6) {
            ZStack {
                Circle().stroke(Tokens.controlFill, lineWidth: 8)
                Circle().trim(from: 0, to: percent / 100).stroke(color, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                if reading != nil {
                    Text("general.percent \(Int(percent.rounded()))").font(.system(size: 15, weight: .bold)).foregroundStyle(Tokens.text)
                }
            }
            .frame(width: 66, height: 66)
            .environment(\.layoutDirection, .leftToRight)
            Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(Tokens.text)
            if reading == nil {
                Text("claude.usage.nodata").font(.system(size: 11)).foregroundStyle(Tokens.secondaryText).multilineTextAlignment(.center)
            } else if reading?.estimated == true {
                Text("claude.usage.estimated").font(.system(size: 11)).foregroundStyle(Tokens.secondaryText)
            } else if let at = window?.resetsAt {
                let text = resets(Date(timeIntervalSince1970: at), now)
                Text(title == "claude.usage.5h" ? "claude.usage.resets \(text)" : "claude.usage.resetsOn \(text)")
                    .font(.system(size: 11)).foregroundStyle(color == Tokens.orange ? Tokens.orange : Tokens.secondaryText)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: Month

private struct HomeMonth: View {
    private let store = CalendarStore.shared

    var body: some View {
        let calendar = store.calendar
        let today = store.today
        let days = grid(calendar: calendar, today: today)
        VStack(spacing: 6) {
            Text(verbatim: "\(Formatting.month(calendar.component(.month, from: today))) \(calendar.component(.year, from: today))")
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(Tokens.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(0..<7, id: \.self) { i in
                    Text(verbatim: weekdayLetter(calendar, i)).font(.system(size: 10)).foregroundStyle(Tokens.secondaryText)
                }
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    if let day {
                        let isToday = calendar.isDate(day, inSameDayAs: today)
                        Text(verbatim: "\(calendar.component(.day, from: day))")
                            .font(.system(size: 11, weight: isToday ? .bold : .regular)).monospacedDigit()
                            .foregroundStyle(Tokens.text)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(isToday ? Tokens.red : .clear))
                    } else { Color.clear.frame(height: 22) }
                }
            }
            .environment(\.layoutDirection, AppLanguage.direction)
        }
    }

    /// Saturday first, as the week is drawn in Main.png.
    private func offset(_ date: Date, _ calendar: Calendar) -> Int { (calendar.component(.weekday, from: date) + 7 - 7) % 7 }

    private func grid(calendar: Calendar, today: Date) -> [Date?] {
        guard let start = calendar.date(from: calendar.dateComponents([.year, .month], from: today)),
              let range = calendar.range(of: .day, in: .month, for: start) else { return [] }
        // weekday: 1 = Sunday … 7 = Saturday. Saturday-first column index:
        let weekday = calendar.component(.weekday, from: start)
        let lead = weekday % 7
        var cells: [Date?] = Array(repeating: nil, count: lead)
        for day in range { cells.append(calendar.date(byAdding: .day, value: day - 1, to: start)) }
        return cells
    }

    private func weekdayLetter(_ calendar: Calendar, _ column: Int) -> String {
        let symbols = calendar.veryShortWeekdaySymbols // Sunday first
        return symbols[(6 + column) % 7]
    }
}

// MARK: Clipboard

private struct HomeClipboard: View {
    let state: NotchState
    private let store = ClipboardStore.shared
    @AppStorage(Preferences.Key.clipHomeCount) private var count = Preferences.Default.clipHomeCount

    var body: some View {
        let items = Array(store.history.items.prefix(count))
        if items.isEmpty {
            EmptyLine(text: "clip.empty")
        } else {
            VStack(spacing: 6) {
                ForEach(items) { item in
                    Button { store.copy(item) } label: {
                        HStack(spacing: 8) {
                            icon(item).frame(width: 16)
                            Text(verbatim: text(item)).font(.system(size: 13)).lineLimit(1).foregroundStyle(Tokens.text)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 10).frame(height: 36)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Tokens.cardFill))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder private func icon(_ item: ClipItem) -> some View {
        switch item.kind {
        case .color:
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(Color(clipHex: item.text ?? "") ?? Tokens.red).frame(width: 12, height: 12)
        default:
            Image(systemName: symbol(item.kind)).font(.system(size: 12)).foregroundStyle(Tokens.secondaryText)
        }
    }

    private func symbol(_ kind: ClipKind) -> String {
        switch kind {
        case .link: "link"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .image: "photo"
        case .file: "doc"
        case .password: "lock"
        default: "text.alignright"
        }
    }

    private func text(_ item: ClipItem) -> String {
        switch item.kind {
        case .password: "••••••••"
        case .image: Formatting.string("clip.kind.image")
        default: (item.text ?? "").replacingOccurrences(of: "\n", with: " ")
        }
    }
}
