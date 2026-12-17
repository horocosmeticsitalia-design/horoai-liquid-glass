import SwiftUI

/// "In posa ora" in Oggi: elenco compatto in vetro, come nella grafica.
/// I comandi (pausa, +5 min, fine) stanno in "Tutti i timer".
struct PosaSection: View {
    let onOpenAll: () -> Void

    @Environment(TimersModel.self) private var timers
    @Environment(ClientsModel.self) private var clients

    var body: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.m) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle("In posa ora")
                Spacer()
                Button("Tutti i timer", action: onOpenAll)
                    .font(HoroFont.body)
                    .foregroundStyle(HoroColor.ink2)
                    .frame(minHeight: HoroSize.touchMin)
            }
            VStack(spacing: 0) {
                if timers.timers.isEmpty {
                    Text("Nessuna posa in corso. Avvia un servizio libero o crea una formula.")
                        .font(HoroFont.bodySmall)
                        .foregroundStyle(HoroColor.ink2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, HoroSpacing.l)
                } else {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        let list = timers.sortedTimers(at: context.date)
                        VStack(spacing: 0) {
                            ForEach(Array(list.enumerated()), id: \.element.id) { index, timer in
                                Button(action: onOpenAll) {
                                    PosaRow(
                                        state: PosaState(timer: timer, clientName: timer.clientID.flatMap(clients.client(id:))?.fullName, now: context.date)
                                    )
                                }
                                .buttonStyle(.plain)
                                if index < list.count - 1 {
                                    Rectangle().fill(HoroColor.fill1).frame(height: 1)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, HoroSpacing.l)
            .padding(.vertical, HoroSpacing.xs)
            .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.list))
        }
    }
}

/// Stato di una posa in parole e colori, uguale in Oggi e in "Tutti i timer".
struct PosaState {
    let timer: PosaTimer
    let clientName: String?
    let now: Date

    var remaining: Int { timer.remaining(at: now) }
    var isFinished: Bool { remaining == 0 && !timer.isPaused }
    var isAlmostDone: Bool { timer.isAlmostDone(at: now) }
    var title: String { clientName ?? String(localized: "Servizio libero") }
    /// La formula, oppure "Senza cliente" per non ripetere "Servizio libero".
    var subtitle: String { title == timer.label ? String(localized: "Senza cliente") : timer.label }

    /// A posa finita il tempo continua in avanti: "+02:10".
    var time: String {
        isFinished ? "+" + PosaTimer.clock(timer.overtime(at: now)) : PosaTimer.clock(remaining)
    }

    /// Etichetta breve sotto il tempo (vuota mentre la posa scorre normale).
    var badge: String? {
        if isFinished { return String(localized: "Pronta") }
        if timer.isPaused { return String(localized: "In pausa") }
        if isAlmostDone { return String(localized: "Quasi pronta") }
        return nil
    }

    var state: String {
        if isFinished { return String(localized: "Pronta: risciacqua") }
        if timer.isPaused { return String(localized: "In pausa") }
        if isAlmostDone { return String(localized: "Quasi pronta") }
        return String(localized: "In posa")
    }

    var tint: Color {
        isFinished ? HoroColor.statusBadText : isAlmostDone ? HoroColor.goldText : HoroColor.ink
    }

    var ring: Color {
        isFinished ? HoroColor.statusBad : isAlmostDone ? HoroColor.gold : HoroColor.ink
    }

    var accessibilityText: String {
        let minutes = (remaining + 59) / 60
        if isFinished { return String(localized: "\(title), \(subtitle): pronta, risciacqua") }
        if timer.isPaused { return String(localized: "\(title), \(subtitle): in pausa, mancano \(minutes) minuti") }
        return String(localized: "\(title), \(subtitle): mancano \(minutes) minuti")
    }
}

/// Riga compatta di "In posa ora".
private struct PosaRow: View {
    let state: PosaState

    var body: some View {
        HStack(spacing: 14) {
            PosaRing(progress: state.timer.progress(at: state.now), color: state.ring, size: 44, lineWidth: 5)
            VStack(alignment: .leading, spacing: 2) {
                Text(state.title)
                    .font(HoroFont.listTitle)
                    .foregroundStyle(HoroColor.ink)
                    .lineLimit(1)
                Text(state.subtitle)
                    .font(HoroFont.bodySmall)
                    .monospacedDigit()
                    .foregroundStyle(HoroColor.ink2)
                    .lineLimit(1)
            }
            Spacer(minLength: HoroSpacing.s)
            VStack(alignment: .trailing, spacing: 1) {
                Text(verbatim: state.time)
                    .font(HoroFont.metric)
                    .tracking(HoroFont.Tracking.metric)
                    .contentTransition(.numericText(countsDown: !state.isFinished))
                if let badge = state.badge {
                    Text(badge).font(HoroFont.label)
                }
            }
            .foregroundStyle(state.tint)
        }
        .padding(.vertical, HoroSpacing.m)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state.accessibilityText)
        .accessibilityHint("Apre tutti i timer")
    }
}

/// Card di una posa in "Tutti i timer": anello, chi è, tempo e comandi.
struct PosaTimerCard: View {
    let timer: PosaTimer
    let clientName: String?
    let now: Date

    @Environment(TimersModel.self) private var timers

    private var state: PosaState { PosaState(timer: timer, clientName: clientName, now: now) }

    var body: some View {
        let state = state
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    PosaRing(progress: timer.progress(at: now), color: state.ring, size: 64, lineWidth: 6)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(state.title)
                            .font(HoroFont.listTitle)
                            .foregroundStyle(HoroColor.ink)
                            .lineLimit(1)
                        Text(state.subtitle)
                            .font(HoroFont.bodySmall)
                            .monospacedDigit()
                            .foregroundStyle(HoroColor.ink2)
                            .lineLimit(1)
                        Text(state.state)
                            .font(HoroFont.label)
                            .foregroundStyle(state.tint)
                    }
                    Spacer(minLength: HoroSpacing.s)
                    Text(verbatim: state.time)
                        .font(HoroFont.timerLarge)
                        .tracking(HoroFont.Tracking.metric)
                        .foregroundStyle(state.tint)
                        .contentTransition(.numericText(countsDown: !state.isFinished))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(state.accessibilityText)

                HStack(spacing: HoroSpacing.m) {
                    if state.isFinished {
                        Button("Fatto") { timers.finish(timer) }
                            .buttonStyle(PosaControlStyle(prominent: true))
                            .accessibilityLabel("Chiudi la posa di \(state.title)")
                    } else if timer.isPaused {
                        Button("Riprendi") { timers.resume(timer) }
                            .buttonStyle(PosaControlStyle(prominent: true))
                    } else {
                        Button("Pausa") { timers.pause(timer) }
                            .buttonStyle(PosaControlStyle(prominent: true))
                    }
                    Button("+5 min") { timers.addFiveMinutes(timer) }
                        .buttonStyle(PosaControlStyle())
                        .accessibilityLabel("Aggiungi 5 minuti a \(state.title)")
                    if !state.isFinished {
                        Button("Termina", systemImage: "stop.fill") { timers.finish(timer) }
                            .labelStyle(.iconOnly)
                            .buttonStyle(PosaControlStyle(compact: true))
                            .accessibilityLabel("Termina la posa di \(state.title)")
                    }
                }
            }
        }
        .sensoryFeedback(.success, trigger: state.isFinished) { _, finished in finished }
    }
}

/// Anello che si riempie con il passare del tempo.
private struct PosaRing: View {
    let progress: Double
    let color: Color
    let size: CGFloat
    let lineWidth: CGFloat

    var body: some View {
        ZStack {
            Circle().stroke(HoroColor.fill2, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: progress)
        }
        .padding(lineWidth / 2)
        .frame(width: size, height: size)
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
            .frame(minWidth: 46, minHeight: 46)
            .frame(maxWidth: compact ? nil : .infinity)
            .background(prominent ? HoroColor.ink : HoroColor.fill1, in: .capsule)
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

    init(clientID: String? = nil) {
        _clientID = State(initialValue: clientID)
    }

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
        PosaSection(onOpenAll: {}).padding()
    }
    .background { HaloBackground() }
    .environment(TimersModel.preview())
    .environment(ClientsModel.preview())
}
#endif
