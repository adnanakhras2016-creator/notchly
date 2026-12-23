import SwiftUI

/// Calendar tab: month and year, this week, and the selected day's events.
struct CalendarTabView: View {
    let state: NotchState
    private let store = CalendarStore.shared

    var body: some View {
        let c = store.calendar
        let parts = c.dateComponents([.year, .month], from: store.selectedDay)
        ZStack(alignment: .topLeading) {
            VStack(alignment: .trailing, spacing: 2) {
                Text(Formatting.month(parts.month!)).font(.system(size: 20, weight: .semibold)).foregroundStyle(Tokens.text)
                Text(String(parts.year!)).font(.system(size: 13)).foregroundStyle(Tokens.secondaryText)
            }
            .frame(width: 130, alignment: .trailing)
            .position(x: 716 - 65, y: 44)

            HStack(spacing: 4) {
                ForEach(store.weekDays, id: \.self) { day in dayCell(day) }
            }
            .position(x: 24 + 285, y: 45)

            content
                .frame(width: 692, height: 114, alignment: .top)
                .position(x: 24 + 346, y: 92 + 57)
        }
        .frame(width: 740, height: 227, alignment: .topLeading)
        .onAppear {
            store.start()
            store.showToday()
        }
    }

    private func dayCell(_ day: Date) -> some View {
        let c = store.calendar
        let selected = c.isDate(day, inSameDayAs: store.selectedDay)
        let isToday = c.isDate(day, inSameDayAs: store.today)
        let fill: Color = selected ? (isToday ? Tokens.red : Tokens.blue) : .clear
        return Button { store.select(day) } label: {
            VStack(spacing: 3) {
                Text(Formatting.weekday(day)).font(.system(size: 13))
                Text(String(c.component(.day, from: day))).font(.system(size: 22, weight: .semibold)).monospacedDigit()
            }
            .foregroundStyle(!selected && isToday ? Tokens.red : (selected ? Tokens.text : Tokens.text))
            .frame(width: 78, height: 60)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(fill))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private var content: some View {
        switch store.access {
        case .notDetermined:
            message("calendar.request.hint", button: "calendar.request.button") {
                state.isBusy = true
                Task {
                    await store.requestAccess()
                    state.isBusy = false
                }
            }
        case .denied:
            message("calendar.denied.hint", button: "calendar.denied.button") { store.openPrivacySettings() }
        case .granted:
            if store.events.isEmpty {
                Text("calendar.empty").font(.system(size: 14)).foregroundStyle(Tokens.secondaryText)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(store.events) { event in row(event) }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func message(_ text: LocalizedStringKey, button: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        VStack(spacing: 10) {
            Text(text).font(.system(size: 14)).foregroundStyle(Tokens.secondaryText)
            PillButton(title: button, kind: .primary, action: action)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func row(_ event: CalendarEvent) -> some View {
        let minutes = Int(event.end.timeIntervalSince(event.start) / 60)
        let detail = event.isAllDay ? "" : Formatting.duration(minutes: max(minutes, 1))
        return Button { store.open(event) } label: {
            HStack(spacing: 10) {
                Text(event.isAllDay ? "calendar.allDay" : LocalizedStringKey(Formatting.time(event.start)))
                    .font(.system(size: event.isAllDay ? 13 : 17, weight: .semibold))
                    .monospacedDigit()
                    .frame(minWidth: 52, alignment: .trailing)
                Circle().fill(event.color).frame(width: 8, height: 8)
                Text(event.title).font(.system(size: 17, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 8)
                if !detail.isEmpty || event.isOnline {
                    Text(subtitle(detail, online: event.isOnline)).font(.system(size: 13)).foregroundStyle(Tokens.secondaryText).lineLimit(1)
                }
                if event.joinURL != nil {
                    Button { store.join(event) } label: {
                        Text("calendar.join").font(.system(size: 13, weight: .semibold)).foregroundStyle(Tokens.text)
                            .padding(.horizontal, 14).frame(height: 28)
                            .background(Capsule().fill(Tokens.blue))
                    }
                    .buttonStyle(.plain)
                }
            }
            .foregroundStyle(Tokens.text)
            .padding(.horizontal, 16)
            .frame(height: 52)
            .cardBackground(radius: 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func subtitle(_ duration: String, online: Bool) -> String {
        var parts: [String] = []
        if !duration.isEmpty { parts.append(duration) }
        if online { parts.append(String(localized: "calendar.online", locale: Formatting.locale)) }
        return parts.joined(separator: "، ")
    }
}
