import SwiftUI
import NotchCore

/// Prayer tab: countdown, city, reminder switch, the sun curve and today's times.
struct PrayerTabView: View {
    private let store = PrayerStore.shared
    @AppStorage(Preferences.Key.prayerRemindersOn) private var remindersOn = true

    // Drawn positions inside the 740-wide body, from the design image.
    private let chart = CGRect(x: 24, y: 24, width: 496, height: 110)
    private let pointX: [CGFloat] = [478, 396, 312, 230, 147, 65]      // Fajr … Isha, right to left
    private let pointY: [CGFloat] = [102, 80, 30, 54, 80, 102]
    private let baseline: CGFloat = 80

    var body: some View {
        let today = store.today
        ZStack(alignment: .topLeading) {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                curve(now: AppClock.shifted(context.date))
            }
            ForEach(Array(today.times.enumerated()), id: \.offset) { index, item in
                timeColumn(item, index: index, friday: today.isFriday)
            }
            rightColumn
        }
        .frame(width: 740, height: 227, alignment: .topLeading)
        .environment(\.layoutDirection, .leftToRight)
    }

    private var isNext: (PrayerName) -> Bool { { $0 == store.next.name && $0.isPrayer } }

    // MARK: Right column

    private var rightColumn: some View {
        let friday = store.nextIsFridayDhuhr
        let name = friday ? "prayer.name.jumuah" : "prayer.name." + store.next.name.rawValue
        return ZStack(alignment: .topLeading) {
            Text("prayer.next.title \(Formatting.string(name))")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Tokens.text)
                .frame(width: 190, alignment: .trailing)
                .position(x: 716 - 95, y: 27)
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(countdown(to: store.next.date, now: AppClock.shifted(context.date)))
                    .font(.system(size: 64, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Tokens.orange)
                    .frame(width: 190, alignment: .trailing)
            }
            .position(x: 716 - 95, y: 74)
            Text(LocalizedStringKey("city." + store.city.id))
                .font(.system(size: 13))
                .foregroundStyle(Tokens.secondaryText)
                .frame(width: 190, alignment: .trailing)
                .position(x: 716 - 95, y: 117)
            Button { store.toggleReminders() } label: {
                HStack(spacing: 8) {
                    Text(remindersOn ? "prayer.reminders.on" : "prayer.reminders.off")
                    Image(systemName: remindersOn ? "bell" : "bell.slash")
                }
                .font(.system(size: 15))
                .foregroundStyle(Tokens.text)
                .frame(width: 176, height: 44)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Tokens.controlFill.opacity(0.7)))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .position(x: 716 - 88, y: 185)
        }
    }

    private func countdown(to date: Date, now: Date) -> String {
        let seconds = max(Int(date.timeIntervalSince(now)), 0)
        if seconds >= 3600 { return String(format: "%d:%02d", seconds / 3600, (seconds % 3600) / 60) }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    // MARK: Times

    private func timeColumn(_ item: PrayerTime, index: Int, friday: Bool) -> some View {
        let next = isNext(item.name)
        let label = (item.name == .dhuhr && friday) ? "prayer.name.jumuah" : "prayer.name." + item.name.rawValue
        return VStack(spacing: 4) {
            Text(LocalizedStringKey(label)).font(.system(size: 14, weight: next ? .semibold : .regular))
            Text(Formatting.time(item.date, in: store.today.timeZone)).font(.system(size: 14)).monospacedDigit()
        }
        .foregroundStyle(next ? Tokens.orange : Tokens.secondaryText)
        .frame(width: 80)
        .position(x: pointX[index], y: 186)
    }

    // MARK: Curve

    /// Catmull-Rom through the six points.
    private func bezier() -> [(CGPoint, CGPoint, CGPoint, CGPoint)] {
        let pts = zip(pointX, pointY).map { CGPoint(x: $0, y: $1) }
        var segments: [(CGPoint, CGPoint, CGPoint, CGPoint)] = []
        for i in 0..<(pts.count - 1) {
            let p0 = pts[max(i - 1, 0)], p1 = pts[i], p2 = pts[i + 1], p3 = pts[min(i + 2, pts.count - 1)]
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            segments.append((p1, c1, c2, p2))
        }
        return segments
    }

    private func point(_ segment: (CGPoint, CGPoint, CGPoint, CGPoint), _ t: CGFloat) -> CGPoint {
        let u = 1 - t
        func mix(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> CGFloat {
            u * u * u * a + 3 * u * u * t * b + 3 * u * t * t * c + t * t * t * d
        }
        return CGPoint(x: mix(segment.0.x, segment.1.x, segment.2.x, segment.3.x),
                       y: mix(segment.0.y, segment.1.y, segment.2.y, segment.3.y))
    }

    /// Where "now" sits on the curve: between the two times around it.
    private func nowPoint(_ now: Date) -> CGPoint {
        let times = store.today.times.map(\.date)
        let segments = bezier()
        if now <= times[0] { return CGPoint(x: pointX[0], y: pointY[0]) }
        if now >= times[5] { return CGPoint(x: pointX[5], y: pointY[5]) }
        let i = times.lastIndex { $0 <= now }!
        let t = now.timeIntervalSince(times[i]) / times[i + 1].timeIntervalSince(times[i])
        return point(segments[i], CGFloat(t))
    }

    private func curve(now: Date) -> some View {
        let segments = bezier()
        var line = Path()
        line.move(to: segments[0].0)
        for s in segments { line.addCurve(to: s.3, control1: s.1, control2: s.2) }
        var area = line
        area.addLine(to: CGPoint(x: pointX[5], y: baseline))
        area.addLine(to: CGPoint(x: pointX[0], y: baseline))
        area.closeSubpath()
        let here = nowPoint(now)

        return ZStack(alignment: .topLeading) {
            Path { p in
                p.move(to: CGPoint(x: chart.minX, y: baseline))
                p.addLine(to: CGPoint(x: chart.maxX, y: baseline))
            }
            .stroke(Color.white.opacity(0.2), lineWidth: 1)
            area.fill(Color.white.opacity(0.12))
                .mask(Rectangle().frame(width: 740, height: baseline).frame(maxHeight: .infinity, alignment: .top))
            line.stroke(Color.white.opacity(0.7), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            ForEach(0..<6, id: \.self) { i in
                let next = isNext(store.today.times[i].name)
                Circle()
                    .fill(next ? Tokens.orange : Color(hex: 0xC8C8CC))
                    .frame(width: next ? 11 : 9, height: next ? 11 : 9)
                    .position(x: pointX[i], y: pointY[i])
            }
            Circle().fill(Color.white.opacity(0.25)).frame(width: 34, height: 34).position(here)
            Circle().fill(Color.white).frame(width: 20, height: 20).position(here)
        }
        .frame(width: 740, height: 227, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
