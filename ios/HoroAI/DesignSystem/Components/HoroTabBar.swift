import SwiftUI

/// Barra in basso del design system: capsula in vetro con quattro voci
/// e, accanto, il pulsante rotondo di Horo AI con la scintilla oro.
struct HoroTabBar: View {
    @Binding var selection: AppTab
    let openAssistant: () -> Void

    @Namespace private var pill
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let barHeight: CGFloat = 66
    private let itemHeight: CGFloat = 56

    var body: some View {
        GlassEffectContainer(spacing: HoroSpacing.s + 2) {
            HStack(spacing: HoroSpacing.s + 2) {
                tabs
                assistantButton
            }
        }
        .padding(.horizontal, HoroSpacing.l)
        .padding(.bottom, HoroSpacing.xs)
    }

    private var tabs: some View {
        HStack(spacing: HoroSpacing.xxs) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                tabButton(tab)
            }
        }
        .padding(5)
        .frame(height: barHeight)
        .glassEffect(.regular.tint(.white.opacity(0.35)).interactive(), in: .capsule)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Navigazione principale")
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isSelected = selection == tab
        return Button {
            withAnimation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.2)) {
                selection = tab
            }
        } label: {
            VStack(spacing: HoroSpacing.xxs) {
                Image(systemName: tab.systemImage)
                    .font(.system(size: 20, weight: .regular))
                    .frame(height: 24)
                Text(tab.title)
                    .font(.caption2.weight(isSelected ? .semibold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(isSelected ? HoroColor.ink : HoroColor.ink2)
            .frame(maxWidth: .infinity, minHeight: itemHeight)
            .background {
                if isSelected {
                    Capsule()
                        .fill(HoroColor.fill1)
                        .matchedGeometryEffect(id: "pill", in: pill)
                }
            }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var assistantButton: some View {
        Button(action: openAssistant) {
            Sparkle()
                .fill(HoroColor.goldIcon)
                .frame(width: 28, height: 28)
                .frame(width: barHeight, height: barHeight)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(.white.opacity(0.35)).interactive(), in: .circle)
        .accessibilityLabel("Chiedi a Horo AI")
    }
}

/// La scintilla di Horo AI: stella a quattro punte con i lati curvi.
nonisolated struct Sparkle: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x / 24 * w, y: rect.minY + y / 24 * h)
        }
        var path = Path()
        path.move(to: p(12, 2))
        path.addCurve(to: p(22, 12), control1: p(12.8, 7.6), control2: p(16.4, 11.2))
        path.addCurve(to: p(12, 22), control1: p(16.4, 12.8), control2: p(12.8, 16.4))
        path.addCurve(to: p(2, 12), control1: p(11.2, 16.4), control2: p(7.6, 12.8))
        path.addCurve(to: p(12, 2), control1: p(7.6, 11.2), control2: p(11.2, 7.6))
        path.closeSubpath()
        return path
    }
}

#Preview {
    @Previewable @State var selection: AppTab = .today
    ZStack(alignment: .bottom) {
        HaloBackground()
        HoroTabBar(selection: $selection) {}
    }
}
