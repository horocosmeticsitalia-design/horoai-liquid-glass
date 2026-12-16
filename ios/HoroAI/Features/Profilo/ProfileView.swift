import SwiftUI

struct ProfileView: View {
    var body: some View {
        ScreenScaffold(title: "Profilo") {
            EmptyStateCard(
                systemImage: "person.crop.circle",
                title: "Il tuo salone",
                message: "Accesso, collaboratori e privacy delle clienti."
            )
        }
    }
}

#Preview {
    ProfileView()
}
