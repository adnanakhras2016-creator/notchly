import Foundation

public enum HomeSectionID: String, CaseIterable, Sendable {
    case music, prayer, tasks, claude, calendar, clipboard
}

/// Order and visibility of the Home sections, stored as one string.
public struct HomeLayout: Equatable, Sendable {
    public private(set) var order: [HomeSectionID]
    public private(set) var hidden: Set<HomeSectionID>

    public static let `default` = HomeLayout(order: HomeSectionID.allCases, hidden: [])

    /// Drops duplicates and appends any section that is missing, so a stale
    /// stored value can never lose or double a section.
    public init(order: [HomeSectionID], hidden: Set<HomeSectionID>) {
        var seen = Set<HomeSectionID>()
        var clean = order.filter { seen.insert($0).inserted }
        for section in HomeSectionID.allCases where !seen.contains(section) { clean.append(section) }
        self.order = clean
        self.hidden = hidden
    }

    public var visible: [HomeSectionID] { order.filter { !hidden.contains($0) } }

    public func isVisible(_ section: HomeSectionID) -> Bool { !hidden.contains(section) }

    public mutating func setVisible(_ section: HomeSectionID, _ visible: Bool) {
        if visible { hidden.remove(section) } else { hidden.insert(section) }
    }

    /// Same meaning as SwiftUI's `onMove`.
    public mutating func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        let moving = source.sorted().map { order[$0] }
        let before = source.filter { $0 < destination }.count
        var rest = order.enumerated().filter { !source.contains($0.offset) }.map(\.element)
        rest.insert(contentsOf: moving, at: min(max(destination - before, 0), rest.count))
        order = rest
    }

    /// "music,prayer,...|claude" : order, then hidden.
    public var encoded: String {
        order.map(\.rawValue).joined(separator: ",") + "|" + hidden.map(\.rawValue).sorted().joined(separator: ",")
    }

    public init(encoded: String) {
        let parts = encoded.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
        let order = (parts.first ?? "").split(separator: ",").compactMap { HomeSectionID(rawValue: String($0)) }
        let hidden = (parts.count > 1 ? parts[1] : "").split(separator: ",").compactMap { HomeSectionID(rawValue: String($0)) }
        self.init(order: order, hidden: Set(hidden))
    }
}
