import SwiftUI

struct ProfileView: View {
    @Environment(AppSession.self) private var session

    var body: some View {
        ScreenScaffold(title: "Profilo") {
            if let user = session.user {
                GlassCard {
                    VStack(alignment: .leading, spacing: HoroSpacing.xs + 2) {
                        Text(user.displayName.isEmpty ? user.email : user.displayName)
                            .font(HoroFont.cardTitle)
                            .foregroundStyle(HoroColor.ink)
                        Text(user.email)
                            .font(HoroFont.bodySmall)
                            .foregroundStyle(HoroColor.ink2)
                    }
                }
                .accessibilityElement(children: .combine)
            }

            EmptyStateCard(
                systemImage: "person.crop.circle",
                title: "Il tuo salone",
                message: "Collaboratori, Face ID e privacy delle clienti."
            )

            Button("Esci") { session.signOut() }
                .buttonStyle(.horoInk)
                .accessibilityLabel("Esci dall'account")
        }
    }
}

#if DEBUG
#Preview {
    ProfileView()
        .environment(AppSession.preview())
}
#endif
