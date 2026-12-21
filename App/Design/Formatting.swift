import Foundation

/// Arabic text with Western digits, 12-hour times without a suffix.
enum Formatting {
    static var locale: Locale { AppLanguage.locale }

    /// "6:46", "12:28": no am/pm, as drawn.
    static func time(_ date: Date, in zone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let hour = (parts.hour! % 12 == 0) ? 12 : parts.hour! % 12
        return String(format: "%d:%02d", hour, parts.minute!)
    }

    /// Levantine month names from the string catalog.
    static func month(_ number: Int) -> String {
        string("month.\(number)")
    }

    /// Catalog lookup for keys built at run time.
    static func string(_ key: String) -> String {
        Bundle.main.localizedString(forKey: key, value: nil, table: nil)
    }

    static func weekday(_ date: Date, in zone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = AppLanguage.locale
        formatter.timeZone = zone
        formatter.dateFormat = "EEEE"
        return formatter.string(from: date)
    }

    /// "ساعة واحدة", "ساعتان", "30 دقيقة", "ساعة و30 دقيقة".
    static func duration(minutes total: Int) -> String {
        let hours = total / 60, minutes = total % 60
        let h = String(localized: "duration.hours \(hours)", locale: locale)
        let m = String(localized: "duration.minutes \(minutes)", locale: locale)
        if hours == 0 { return m }
        if minutes == 0 { return h }
        return String(localized: "duration.join \(h) \(m)", locale: locale)
    }
}
