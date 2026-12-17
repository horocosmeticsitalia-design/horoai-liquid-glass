import SwiftUI

/// "In posa ora" in Oggi: una card per ogni posa, aggiornata ogni secondo.
struct PosaSection: View {
    @Environment(TimersModel.self) private var timers
    @Environment(ClientsModel.self) private var clients

    var body: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.m) {
            SectionTitle("In posa ora")
            if timers.timers.isEmpty {
                EmptyStateCard(
                    systemImage: "timer",
                    title: "Nessun timer attivo",
                    message: "Quando avvii una posa, qui vedi il tempo che manca."
                )
            } else {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    VStack(spacing: HoroSpacing.m) {
                        ForEach(timers.sortedTimers(at: context.date)) { timer in
                            PosaTimerCard(
                                timer: timer,
                                clientName: timer.clientID.flatMap(clients.client(id:))?.fullName,
                                now: context.date
                            )
                        }
                    }
                }
            }
        }
    }
}

/// Card di una posa: anello d'avanzamento, chi è, tempo che manca e comandi.
struct PosaTimerCard: View {
    let timer: PosaTimer
    let clientName: String?
    let now: Date

    @Environment(TimersModel.self) private var timers

    private var remaining: Int { timer.remaining(at: now) }
    private var isFinished: Bool { remaining == 0 }
    private var title: String { clientName ?? String(localized: "Servizio libero") }
    /// Riga sotto il nome: la formula, oppure "Senza cliente" per non ripetere "Servizio libero".
    private var subtitle: String { title == timer.label ? String(localized: "Senza cliente") : timer.label }

    private var status: String {
        if isFinished { return String(localized: "Posa finita") }
        if timer.isPaused { return String(localized: "In pausa") }
        return String(localized: "Mancano")
    }

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: HoroSpacing.m) {
                HStack(spacing: HoroSpacing.m) {
                    PosaRing(progress: timer.progress(at: now), isFinished: isFinished, isPaused: timer.isPaused)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(HoroFont.rowTitle)
                            .foregroundStyle(HoroColor.ink)
                            .lineLimit(1)
                        Text(subtitle)
                            .font(HoroFont.caption)
                            .monospacedDigit()
                            .foregroundStyle(HoroColor.ink2)
                            .lineLimit(1)
                    }
                    Spacer(minLength: HoroSpacing.s)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(status)
                            .font(HoroFont.label)
                            .foregroundStyle(isFinished ? HoroColor.statusGoodText : HoroColor.ink2)
                        Text(verbatim: PosaTimer.clock(remaining))
                            .font(HoroFont.metric)
                            .tracking(HoroFont.Tracking.metric)
                            .foregroundStyle(HoroColor.ink)
                            .contentTransition(.numericText(countsDown: true))
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityText)

                HStack(spacing: HoroSpacing.s) {
                    if isFinished {
                        Button("Fatto") { timers.finish(timer) }
                            .buttonStyle(PosaControlStyle(prominent: true))
                            .accessibilityLabel("Chiudi la posa di \(title)")
                    } else if timer.isPaused {
                        Button("Riprendi", systemImage: "play.fill") { timers.resume(timer) }
                            .buttonStyle(PosaControlStyle())
                    } else {
                        Button("Pausa", systemImage: "pause.fill") { timers.pause(timer) }
                            .buttonStyle(PosaControlStyle())
                    }
                    Button("+5 min") { timers.addFiveMinutes(timer) }
                        .buttonStyle(PosaControlStyle())
                        .accessibilityLabel("Aggiungi 5 minuti a \(title)")
                    if !isFinished {
                        Button("Termina", systemImage: "stop.fill") { timers.finish(timer) }
                            .labelStyle(.iconOnly)
                            .buttonStyle(PosaControlStyle(compact: true))
                            .accessibilityLabel("Termina la posa di \(title)")
                    }
                }
            }
        }
        .sensoryFeedback(.success, trigger: isFinished) { _, finished in finished }
    }

    private var accessibilityText: String {
        let minutes = (remaining + 59) / 60
        if isFinished { return String(localized: "\(title), \(subtitle): posa finita") }
        if timer.isPaused { return String(localized: "\(title), \(subtitle): in pausa, mancano \(minutes) minuti") }
        return String(localized: "\(title), \(subtitle): mancano \(minutes) minuti")
    }
}

/// Anello oro che si riempie con il passare del tempo.
private struct PosaRing: View {
    let progress: Double
    let isFinished: Bool
    let isPaused: Bool

    var body: some View {
        ZStack {
            Circle().stroke(HoroColor.fill2, lineWidth: 6)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(isFinished ? HoroColor.statusGood : HoroColor.gold, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: progress)
            Image(systemName: isFinished ? "checkmark" : isPaused ? "pause.fill" : "timer")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(isFinished ? HoroColor.statusGoodText : HoroColor.goldIcon)
        }
        .frame(width: 52, height: 52)
        .accessibilityHidden(true)
    }
}

/// Comandi della posa: capsule in vetro, oppure ink per "Fatto".
private struct PosaControlStyle: ButtonStyle {
    var prominent = false
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(HoroFont.bodyStrong)
            .foregroundStyle(prominent ? HoroColor.onInk : HoroColor.ink)
            .lineLimit(1)
            .padding(.horizontal, compact ? 0 : HoroSpacing.l)
            .frame(minWidth: HoroSize.touchMin, minHeight: HoroSize.touchMin)
            .frame(maxWidth: compact ? nil : .infinity)
            .background(prominent ? HoroColor.ink : HoroColor.ink.opacity(0.06), in: .capsule)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(duration: 0.2, bounce: 0), value: configuration.isPressed)
    }
}

/// Foglio "Servizio libero": un timer senza formula, con o senza cliente.
struct FreeServiceSheet: View {
    @Environment(TimersModel.self) private var timers
    @Environment(ClientsModel.self) private var clients
    @Environment(\.dismiss) private var dismiss
    @State private var minutes = 30
    @State private var clientID: String?
    @State private var saveError: String?

    private static let presets = [10, 15, 20, 25, 30, 35, 40, 45]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Durata")
                            .font(HoroFont.cardTitle)
                            .foregroundStyle(HoroColor.ink)
                            .accessibilityAddTraits(.isHeader)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: HoroSpacing.s), count: 4), spacing: HoroSpacing.s) {
                            ForEach(Self.presets, id: \.self) { value in
                                MinutesChip(minutes: value, isSelected: minutes == value) { minutes = value }
                            }
                        }
                        Stepper(value: $minutes, in: 1...120) {
                            Text("\(minutes) minuti")
                                .font(HoroFont.input)
                                .monospacedDigit()
                                .foregroundStyle(HoroColor.ink)
                        }
                        .padding(.horizontal, HoroSpacing.l)
                        .padding(.vertical, HoroSpacing.s)
                        .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.list))
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Cliente")
                            .font(HoroFont.cardTitle)
                            .foregroundStyle(HoroColor.ink)
                            .accessibilityAddTraits(.isHeader)
                        Picker("Cliente", selection: $clientID) {
                            Text("Nessuna cliente").tag(String?.none)
                            ForEach(clients.clients(matching: "", filter: .all)) { client in
                                Text(client.fullName).tag(String?.some(client.id))
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(HoroColor.ink)
                        .frame(maxWidth: .infinity, minHeight: HoroSize.touchMin, alignment: .leading)
                        .padding(.horizontal, HoroSpacing.s)
                        .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.list))
                        Text("Sulla notifica compare solo «Servizio libero», mai il nome della cliente.")
                            .font(HoroFont.caption)
                            .foregroundStyle(HoroColor.ink2)
                    }

                    if let saveError {
                        Text(saveError)
                            .font(HoroFont.bodyStrong)
                            .foregroundStyle(HoroColor.statusBadText)
                    }
                }
                .padding(.horizontal, HoroSpacing.screen)
                .padding(.top, HoroSpacing.s)
                .padding(.bottom, HoroSpacing.section)
            }
            .background(HoroColor.page)
            .navigationTitle("Servizio libero")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla", systemImage: "xmark") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button("Avvia posa · \(minutes) min", action: start)
                    .buttonStyle(.horoGold)
                    .padding(.horizontal, HoroSpacing.screen)
                    .padding(.vertical, HoroSpacing.s)
            }
        }
        .presentationBackground(HoroColor.page)
    }

    private func start() {
        do throws(DataError) {
            try timers.startPosa(label: String(localized: "Servizio libero"), minutes: minutes, clientID: clientID)
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            dismiss()
        } catch {
            saveError = error.message
        }
    }
}

private struct MinutesChip: View {
    let minutes: Int
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(verbatim: "\(minutes)′")
                .font(HoroFont.bodyStrong)
                .monospacedDigit()
                .foregroundStyle(HoroColor.ink)
                .frame(maxWidth: .infinity, minHeight: HoroSize.touchMin)
                .background(isSelected ? Color.white : HoroColor.ink.opacity(0.05), in: .capsule)
                .overlay { Capsule().strokeBorder(isSelected ? HoroColor.ink : .clear, lineWidth: 2) }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(minutes) minuti")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#if DEBUG
#Preview {
    ScrollView {
        PosaSection().padding()
    }
    .background { HaloBackground() }
    .environment(TimersModel.preview())
    .environment(ClientsModel.preview())
}
#endif
