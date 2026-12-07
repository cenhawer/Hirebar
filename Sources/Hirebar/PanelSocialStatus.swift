import SwiftUI

extension PanelView {
    @ViewBuilder
    var socialButton: some View {
        if model.telegramReady {
            Button {
                model.editChannel()
            } label: {
                Image(systemName: "megaphone.fill")
                    .foregroundStyle(model.telegramSocialConnected ? Color.pink : Color.secondary)
            }
            .buttonStyle(.borderless)
            .font(.caption)
            .help(model.telegramSocial)
        }
    }
}
