import SwiftUI
import NotchCore

/// Clipboard tab, as in Clipboard.png: filters and search on top, cards below.
struct ClipboardTabView: View {
    let state: NotchState
    @Bindable private var store = ClipboardStore.shared
    @State private var searching = false
    @FocusState private var searchFocused: Bool

    private let filters: [(ClipFilter, LocalizedStringKey)] = [
        (.all, "clip.filter.all"), (.links, "clip.filter.links"),
        (.code, "clip.filter.code"), (.colors, "clip.filter.colors"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            header.frame(height: 32).padding(.top, 14)
            content.padding(.top, 14)
        }
        .frame(width: 740, height: 227, alignment: .top)
        .environment(\.layoutDirection, AppLanguage.direction)
        .onDisappear { endSearch() }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 8) {
            ForEach(filters, id: \.0) { filter, title in
                let selected = store.filter == filter
                Button { store.filter = filter } label: {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(selected ? Color.black : Tokens.text)
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .background(Capsule().fill(selected ? Color.white : Tokens.controlFill))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            Spacer(minLength: 12)
            searchField
        }
        .padding(.horizontal, 25)
    }

    @ViewBuilder private var searchField: some View {
        if searching {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").font(.system(size: 12))
                TextField("clip.search", text: $store.query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .focused($searchFocused)
                    .frame(width: 130)
                    .onSubmit { endSearch() }
                    .onExitCommand { endSearch(clear: true) }
                Button { endSearch(clear: true) } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("common.cancel"))
            }
            .foregroundStyle(Tokens.text)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(Capsule().fill(Tokens.controlFill))
        } else {
            Button(action: beginSearch) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").font(.system(size: 12))
                    Text("clip.search").font(.system(size: 14))
                }
                .foregroundStyle(Tokens.secondaryText)
                .frame(height: 32)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func beginSearch() {
        searching = true
        state.isBusy = true
        state.onKeyboardRequest?(true)
        DispatchQueue.main.async { searchFocused = true }
    }

    private func endSearch(clear: Bool = false) {
        guard searching else { return }
        searching = false
        searchFocused = false
        if clear { store.query = "" }
        state.isBusy = false
        state.onKeyboardRequest?(false)
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        if store.access == .denied {
            message("clip.denied", hint: "clip.denied.hint", button: ("clip.denied.button", { store.openPasteboardSettings() }))
        } else if store.visible.isEmpty {
            message(store.history.items.isEmpty ? "clip.empty" : "clip.noResults",
                    hint: store.history.items.isEmpty ? "clip.empty.hint" : nil, button: nil)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(store.visible) { item in
                        ClipCard(item: item, current: item.id == store.history.items.first?.id)
                    }
                }
                .padding(.horizontal, 25)
                .padding(.vertical, 3)
            }
            .frame(height: 151)
        }
    }

    private func message(_ title: LocalizedStringKey, hint: LocalizedStringKey?, button: (LocalizedStringKey, () -> Void)?) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "list.clipboard").font(.system(size: 26, weight: .light)).foregroundStyle(Tokens.secondaryText)
            Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Tokens.text)
            if let hint {
                Text(hint).font(.system(size: 13)).foregroundStyle(Tokens.secondaryText).multilineTextAlignment(.center)
            }
            if let button { PillButton(title: button.0, kind: .primary, action: button.1) }
        }
        .frame(width: 740, height: 140)
    }
}

/// One history card: type and icon, the content, and how long ago.
private struct ClipCard: View {
    let item: ClipItem
    let current: Bool
    private let store = ClipboardStore.shared
    @State private var hovering = false
    @State private var copied = false

    var body: some View {
        Button(action: copy) {
            VStack(alignment: .trailing, spacing: 0) {
                HStack(spacing: 6) {
                    if item.pinned { Image(systemName: "pin.fill").font(.system(size: 10)).foregroundStyle(Tokens.orange) }
                    Spacer(minLength: 0)
                    Text(kindTitle).font(.system(size: 13))
                    kindIcon
                }
                .foregroundStyle(Tokens.secondaryText)
                .frame(height: 20)
                body(for: item)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                footer
            }
            .padding(12)
            .frame(width: 129, height: 145)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.white.opacity(hovering ? 0.14 : 0.09)))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(current || copied ? Color.white : Tokens.cardLine, lineWidth: current || copied ? 2 : 1))
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .contextMenu {
            if item.kind != .password {
                Button(item.pinned ? "clip.unpin" : "clip.pin") { store.togglePin(item) }
            }
            Button("clip.delete", role: .destructive) { store.remove(item) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(kindTitle))
        .accessibilityValue(item.kind == .password ? Text("clip.password.hidden") : Text(verbatim: item.text ?? ""))
        .accessibilityHint(Text("clip.copyHint"))
        .accessibilityAddTraits(.isButton)
    }

    private func copy() {
        store.copy(item)
        copied = true
        Task { try? await Task.sleep(for: .milliseconds(700)); copied = false }
    }

    private var kindTitle: LocalizedStringKey {
        switch item.kind {
        case .link: "clip.kind.link"
        case .color: "clip.kind.color"
        case .code: "clip.kind.code"
        case .image: "clip.kind.image"
        case .file: "clip.kind.file"
        case .text: "clip.kind.text"
        case .password: "clip.kind.password"
        }
    }

    @ViewBuilder private var kindIcon: some View {
        switch item.kind {
        case .color:
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(Color(clipHex: item.text ?? "") ?? Tokens.red).frame(width: 12, height: 12)
        default:
            Image(systemName: symbol).font(.system(size: 12))
        }
    }

    private var symbol: String {
        switch item.kind {
        case .link: "link"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .image: "photo"
        case .file: "doc"
        case .password: "lock"
        default: "text.alignright"
        }
    }

    @ViewBuilder private func body(for item: ClipItem) -> some View {
        switch item.kind {
        case .password:
            Text(verbatim: "••••••••").font(.system(size: 20, weight: .bold)).foregroundStyle(Tokens.text)
        case .color:
            VStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(clipHex: item.text ?? "") ?? Tokens.red).frame(height: 38)
                Text(verbatim: (item.text ?? "").uppercased()).font(.system(size: 14, weight: .semibold))
                    .environment(\.layoutDirection, .leftToRight)
            }.foregroundStyle(Tokens.text)
        case .image:
            if let image = store.image(for: item) {
                Image(nsImage: image).resizable().scaledToFill()
                    .frame(width: 105, height: 62).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        case .code:
            Text(verbatim: item.text ?? "")
                .font(.system(size: 13, design: .monospaced)).lineLimit(3).foregroundStyle(Tokens.text)
                .environment(\.layoutDirection, .leftToRight)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .link:
            Text(verbatim: item.text ?? "")
                .font(.system(size: 15, weight: .semibold)).lineLimit(3).foregroundStyle(Tokens.text)
                .environment(\.layoutDirection, .leftToRight)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .file:
            Text(verbatim: fileNames).font(.system(size: 14, weight: .semibold)).lineLimit(3).foregroundStyle(Tokens.text)
        default:
            Text(verbatim: item.text ?? "").font(.system(size: 15, weight: .semibold)).lineLimit(3)
                .multilineTextAlignment(.trailing).foregroundStyle(Tokens.text)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var fileNames: String {
        (item.text ?? "").split(separator: "\n").map { URL(fileURLWithPath: String($0)).lastPathComponent }.joined(separator: "\n")
    }

    @ViewBuilder private var footer: some View {
        HStack {
            if item.kind == .password, let expiry = item.expiresAt {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let left = max(Int(expiry.timeIntervalSince(AppClock.shifted(context.date)).rounded(.up)), 0)
                    Text("clip.password.expires \(String(format: "%d:%02d", left / 60, left % 60))")
                        .foregroundStyle(Tokens.orange).monospacedDigit()
                }
            } else {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(ago(AppClock.shifted(context.date)))
                }
                .foregroundStyle(Tokens.secondaryText)
            }
            Spacer(minLength: 0)
        }
        .font(.system(size: 13))
        .frame(height: 20)
    }

    private func ago(_ now: Date) -> String {
        let minutes = Int(now.timeIntervalSince(item.date) / 60)
        if minutes < 1 { return Formatting.string("clip.ago.now") }
        if minutes < 60 { return String(format: Bundle.main.localizedString(forKey: "clip.ago.minutes %lld", value: nil, table: nil), minutes) }
        if minutes < 1440 { return String(format: Bundle.main.localizedString(forKey: "clip.ago.hours %lld", value: nil, table: nil), minutes / 60) }
        return String(format: Bundle.main.localizedString(forKey: "clip.ago.days %lld", value: nil, table: nil), minutes / 1440)
    }
}

extension Color {
    /// "#RGB", "#RRGGBB" or "#RRGGBBAA".
    init?(clipHex text: String) {
        var hex = text.trimmingCharacters(in: .whitespaces)
        if hex.hasPrefix("#") { hex.removeFirst() }
        if hex.count == 3 { hex = hex.map { "\($0)\($0)" }.joined() }
        if hex.count == 8 { hex = String(hex.prefix(6)) }
        guard hex.count == 6, let value = UInt32(hex, radix: 16) else { return nil }
        self.init(hex: value)
    }
}
