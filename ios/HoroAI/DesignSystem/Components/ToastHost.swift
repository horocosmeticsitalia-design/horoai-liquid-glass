import SwiftUI

/// Avviso breve in vetro, in basso. Sparisce da solo dopo qualche secondo
/// e, se l'azione si può annullare, offre "Annulla".
struct ToastHost: View {
    @Binding var toast: Toast?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let toast {
                HStack(spacing: HoroSpacing.m) {
                    Text(toast.text)
                        .font(HoroFont.bodySmall)
                        .foregroundStyle(HoroColor.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if let undo = toast.undo {
                        Button("Annulla") {
                            undo()
                            self.toast = nil
                        }
                        .font(HoroFont.bodyStrong)
                        .foregroundStyle(HoroColor.goldText)
                        .frame(minHeight: HoroSize.touchMin)
                    }
                }
                .padding(.leading, HoroSpacing.l + 2)
                .padding(.trailing, HoroSpacing.m)
                .padding(.vertical, HoroSpacing.xs)
                .frame(minHeight: 52)
                .glassEffect(.regular.tint(.white.opacity(0.5)), in: .capsule)
                .padding(.horizontal, HoroSpacing.screen)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: toast.id) {
                    AccessibilityNotification.Announcement(toast.text).post()
                    try? await Task.sleep(for: .seconds(toast.undo == nil ? 3.4 : 5))
                    guard !Task.isCancelled, self.toast?.id == toast.id else { return }
                    self.toast = nil
                }
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0), value: toast?.id)
    }
}
