import SwiftUI

enum MusicLook: String, CaseIterable {
    case coverAndWave, title, waveOnly, hidden
}

struct MusicPage: View {
    @AppStorage(Preferences.Key.musicLook) private var look = Preferences.Default.musicLook
    @AppStorage(Preferences.Key.musicDuration) private var duration = Preferences.Default.musicDuration
    @AppStorage(Preferences.Key.musicHideOnPause) private var hideOnPause = true
    @AppStorage(Preferences.Key.musicTintWave) private var tintWave = true

    var body: some View {
        SettingsPageLayout(title: "settings.page.music") {
            VStack(alignment: .leading, spacing: 8) {
                Text("music.section.look")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tokens.secondaryText)
                    .padding(.horizontal, 4)
                // Order as drawn: cover and wave on the right, song title next to it.
                Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                    GridRow {
                        LookCard(look: .coverAndWave, selection: $look)
                        LookCard(look: .title, selection: $look)
                    }
                    GridRow {
                        LookCard(look: .waveOnly, selection: $look)
                        LookCard(look: .hidden, selection: $look)
                    }
                }
            }
            SettingsSection {
                PickerRow(title: "music.duration", selection: $duration, options: [
                    PillOption(value: "always", title: "music.duration.always"),
                    PillOption(value: "ten", title: "music.duration.ten"),
                    PillOption(value: "five", title: "music.duration.five"),
                ])
                RowDivider()
                ToggleRow(title: "music.hideOnPause", isOn: $hideOnPause)
                RowDivider()
                ToggleRow(title: "music.tintWave", isOn: $tintWave)
            }
        }
    }
}

private struct LookCard: View {
    let look: MusicLook
    @Binding var selection: String

    private var selected: Bool { selection == look.rawValue }

    var body: some View {
        Button { selection = look.rawValue } label: {
            VStack(spacing: 12) {
                MiniNotch(look: look)
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(LocalizedStringKey("music.look." + look.rawValue))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Tokens.text)
                        Text(LocalizedStringKey("music.look." + look.rawValue + ".hint"))
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.secondaryText)
                    }
                    Spacer(minLength: 0)
                    ZStack {
                        Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1.5)
                            .opacity(selected ? 0 : 1)
                        Circle().fill(Tokens.blue).opacity(selected ? 1 : 0)
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                            .opacity(selected ? 1 : 0)
                    }
                    .frame(width: 20, height: 20)
                }
            }
            .padding(8)
            .padding(.bottom, 4)
            .cardBackground(radius: 20)
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Tokens.blue, lineWidth: 2)
                    .opacity(selected ? 1 : 0)
            )
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A tiny drawing of the closed notch for each look.
private struct MiniNotch: View {
    let look: MusicLook

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                colors: [Color(hex: 0xFF8A4C), Color(hex: 0xFFB070), Color(hex: 0x4D9BFF), Color(hex: 0x1340E0)],
                startPoint: .leading, endPoint: .trailing
            )
            ZStack {
                NotchShape(width: look == .hidden ? 96 : 168, height: look == .hidden ? 28 : 26, radius: 12, ear: 8)
                    .fill(Color.black)
                content
            }
        }
        .frame(height: 66)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityHidden(true)
    }

    @ViewBuilder private var content: some View {
        switch look {
        case .coverAndWave:
            HStack {
                cover
                Spacer()
                bars
            }
            .padding(.horizontal, 42)
            .frame(maxHeight: .infinity, alignment: .top).padding(.top, 5)
        case .title:
            HStack {
                cover
                Spacer()
                Text("music.preview.title").font(.system(size: 9)).foregroundStyle(.white)
            }
            .padding(.horizontal, 36)
            .frame(maxHeight: .infinity, alignment: .top).padding(.top, 5)
        case .waveOnly:
            bars.frame(maxHeight: .infinity, alignment: .top).padding(.top, 8)
        case .hidden:
            EmptyView()
        }
    }

    private var cover: some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(LinearGradient(colors: [Color(hex: 0xE8603C), Color(hex: 0x7A2A3E)], startPoint: .top, endPoint: .bottom))
            .frame(width: 16, height: 16)
    }

    /// Decorative bars. They do not analyze sound.
    private var bars: some View {
        HStack(spacing: 2) {
            ForEach([6.0, 11, 14, 9, 5], id: \.self) { h in
                Capsule().fill(Tokens.orange).frame(width: 2.5, height: h)
            }
        }
    }
}
