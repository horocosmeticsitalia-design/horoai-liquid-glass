import SwiftUI

@main
struct HoroAIApp: App {
    init() {
        HoroFont.registerBundledFonts()
        HoroFont.applyNavigationBarStyle()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .privacyShield()
        }
    }
}
