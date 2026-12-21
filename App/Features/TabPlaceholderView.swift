import SwiftUI

/// Empty tab body for milestone 1.
struct TabPlaceholderView: View {
    let tab: NotchTab

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: tab.symbol)
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(Tokens.secondaryText)
            Text(tab.titleKey)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Tokens.text)
            Text("placeholder.body")
                .font(.system(size: 13))
                .foregroundStyle(Tokens.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 24)
    }
}
