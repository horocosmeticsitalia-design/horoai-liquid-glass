import SwiftUI

/// Clienti: ricerca, filtro e righe scorrevoli, come nella grafica approvata.
struct ClientsView: View {
    @Environment(ClientsModel.self) private var model

    @State private var path: [String] = []
    @State private var query = ""
    @State private var filter: ClientsModel.Filter = .all
    @State private var openRowID: String?
    @State private var isAdding = false

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: HoroSpacing.l) {
                    header
                    SearchField(text: $query)

                    Picker("Filtra", selection: $filter) {
                        ForEach(ClientsModel.Filter.allCases, id: \.self) { filter in
                            Text(filter.title).tag(filter)
                        }
                    }
                    .pickerStyle(.segmented)

                    content
                }
                .padding(.horizontal, HoroSpacing.screen)
                .padding(.bottom, HoroSpacing.section)
            }
            .scrollDismissesKeyboard(.immediately)
            .background { HaloBackground() }
            .navigationTitle("Clienti")
            // Titolo e "+" sulla stessa riga, come nella grafica: la barra di sistema resta per le schede aperte da qui.
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: String.self) { clientID in
                ClientDetailView(clientID: clientID)
            }
            .sheet(isPresented: $isAdding) {
                NewClientSheet { newID in
                    path.append(newID)
                }
            }
            .onChange(of: filter) { openRowID = nil }
            #if DEBUG
            .onAppear(perform: openScreenForScreenshots)
            #endif
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: HoroSpacing.m) {
            Text("Clienti")
                .font(HoroFont.greeting)
                .tracking(HoroFont.Tracking.greeting)
                .foregroundStyle(HoroColor.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            Button {
                isAdding = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(HoroColor.ink)
                    .frame(width: HoroSize.touchMin, height: HoroSize.touchMin)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.tint(.white.opacity(0.5)).interactive(), in: .circle)
            .accessibilityLabel("Nuovo cliente")
        }
        .padding(.top, HoroSpacing.m)
    }

    @ViewBuilder
    private var content: some View {
        let clients = model.clients(matching: query, filter: filter)
        if model.isLoading {
            ProgressView("Caricamento delle clienti")
                .font(HoroFont.caption)
                .foregroundStyle(HoroColor.ink2)
                .frame(maxWidth: .infinity)
                .padding(.vertical, HoroSpacing.section)
        } else if let error = model.loadError, model.clients.isEmpty {
            FormMessage(text: error.message)
        } else if model.clients.isEmpty {
            EmptyStateCard(
                systemImage: "person.2",
                title: "Ancora nessuna cliente",
                message: "Tocca + per creare la prima scheda: tono, salute del capello e note."
            )
        } else if clients.isEmpty {
            Text(emptyMessage)
                .font(HoroFont.bodySmall)
                .foregroundStyle(HoroColor.ink2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, HoroSpacing.section - 4)
                .padding(.horizontal, HoroSpacing.l)
                .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.list))
        } else {
            VStack(spacing: 0) {
                ForEach(Array(clients.enumerated()), id: \.element.id) { index, client in
                    SwipeableClientRow(
                        client: client,
                        showsSeparator: index > 0,
                        openRowID: $openRowID,
                        onOpen: { path.append(client.id) },
                        onToggleRecall: { model.setRecall(!client.recall, for: client) }
                    )
                }
            }
            .clipShape(.rect(cornerRadius: HoroRadius.list))
            .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.list))

            Text("Scorri una riga verso sinistra per metterla tra le clienti da richiamare.")
                .font(HoroFont.caption)
                .foregroundStyle(HoroColor.ink2)
                .padding(.horizontal, HoroSpacing.xs)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    #if DEBUG
    private func openScreenForScreenshots() {
        guard let screen = UITestSession.screen, path.isEmpty, !isAdding else { return }
        if screen == "newClient" {
            isAdding = true
        } else if screen.hasPrefix("client:") {
            path = [String(screen.dropFirst("client:".count))]
        }
    }
    #endif

    private var emptyMessage: LocalizedStringKey {
        switch filter {
        case .all: "Nessuna cliente trovata. Controlla il nome o aggiungila con +."
        case .today: "Nessuna cliente con un servizio oggi."
        case .recall: "Nessuna cliente da richiamare."
        }
    }
}

/// Campo di ricerca in vetro, sempre visibile sotto il titolo.
/// Campo di ricerca in vetro per nome.
struct SearchField: View {
    @Binding var text: String

    var body: some View {
        HStack(spacing: HoroSpacing.s) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(HoroColor.ink2)
                .accessibilityHidden(true)
            TextField("Cerca per nome", text: $text)
                .font(HoroFont.input)
                .foregroundStyle(HoroColor.ink)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .accessibilityLabel("Cerca una cliente")
            if !text.isEmpty {
                Button("Cancella la ricerca", systemImage: "xmark.circle.fill") {
                    text = ""
                }
                .labelStyle(.iconOnly)
                .foregroundStyle(HoroColor.ink2)
                .frame(width: HoroSize.touchMin, height: HoroSize.touchMin)
            }
        }
        .padding(.leading, HoroSpacing.l)
        .padding(.trailing, text.isEmpty ? HoroSpacing.l : HoroSpacing.xs)
        .frame(height: 46)
        .glassEffect(.regular.tint(.white.opacity(0.35)).interactive(), in: .capsule)
    }
}

/// Riga cliente: si apre con un tocco, si scorre a sinistra per "Richiama".
private struct SwipeableClientRow: View {
    let client: Client
    let showsSeparator: Bool
    @Binding var openRowID: String?
    let onOpen: () -> Void
    let onToggleRecall: () -> Void

    @State private var dragOffset: CGFloat?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let actionWidth: CGFloat = 96
    private static let rowHeight: CGFloat = 72

    private var restingOffset: CGFloat {
        openRowID == client.id ? -Self.actionWidth : 0
    }

    private var offset: CGFloat {
        dragOffset ?? restingOffset
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            Button(action: {
                close()
                onToggleRecall()
            }) {
                VStack(spacing: HoroSpacing.xs) {
                    Image(systemName: client.recall ? "checkmark" : "phone.arrow.up.right")
                        .font(.system(size: 17, weight: .semibold))
                    Text(client.recall ? "Fatto" : "Richiama")
                        .font(HoroFont.caption.weight(.semibold))
                }
                .foregroundStyle(HoroColor.onInk)
                .frame(width: max(0, -offset), height: Self.rowHeight)
                .clipped()
            }
            .background(HoroColor.goldText)
            .accessibilityHidden(true)

            Button(action: rowTapped) {
                ClientRowLabel(client: client)
                    .padding(.horizontal, HoroSpacing.l)
                    .frame(height: Self.rowHeight)
                    .frame(maxWidth: .infinity)
                    .background(HoroColor.row)
                    .overlay(alignment: .top) {
                        if showsSeparator {
                            Rectangle()
                                .fill(HoroColor.fill1)
                                .frame(height: 1)
                                .padding(.leading, 72)
                        }
                    }
                    .contentShape(.rect)
            }
            .buttonStyle(RowPressStyle())
            .offset(x: offset)
            .gesture(HorizontalPan(onChanged: dragChanged, onEnded: dragEnded))
            .accessibilityAction(named: client.recall ? "Togli da Da richiamare" : "Metti tra le clienti da richiamare") {
                onToggleRecall()
            }
        }
        .frame(height: Self.rowHeight)
        .clipped()
    }

    private func rowTapped() {
        if openRowID == client.id {
            close()
        } else {
            openRowID = nil
            onOpen()
        }
    }

    private func dragChanged(_ translation: CGFloat) {
        if openRowID != nil, openRowID != client.id {
            withAnimation(.spring(duration: 0.3, bounce: 0)) { openRowID = nil }
        }
        let proposed = restingOffset + translation
        // Oltre i limiti la riga resiste invece di fermarsi di colpo.
        dragOffset = Self.rubberBand(proposed, min: -Self.actionWidth, max: 0)
    }

    private func dragEnded(_ translation: CGFloat, _ velocity: CGFloat) {
        // Si sceglie in base a dove il gesto stava andando, non a dove si è fermato.
        let projected = restingOffset + translation + velocity * 0.12
        let opens = projected < -Self.actionWidth / 2
        let animation: Animation? = reduceMotion
            ? nil
            : .spring(duration: 0.3, bounce: abs(velocity) > 400 ? 0.15 : 0)
        withAnimation(animation) {
            openRowID = opens ? client.id : (openRowID == client.id ? nil : openRowID)
            dragOffset = nil
        }
        if opens {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    private func close() {
        withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0)) {
            if openRowID == client.id { openRowID = nil }
        }
    }

    static func rubberBand(_ value: CGFloat, min lower: CGFloat, max upper: CGFloat) -> CGFloat {
        func damp(_ overshoot: CGFloat) -> CGFloat {
            let dimension: CGFloat = 390
            let constant: CGFloat = 0.55
            return (overshoot * dimension * constant) / (dimension + constant * abs(overshoot))
        }
        if value < lower { return lower - damp(lower - value) }
        if value > upper { return upper + damp(value - upper) }
        return value
    }
}

/// Contenuto della riga: avatar, nome, ultimo servizio, stato e tono.
struct ClientRowLabel: View {
    let client: Client

    var body: some View {
        HStack(spacing: HoroSpacing.m) {
            ClientAvatar(initials: client.initials, seed: client.id)
            VStack(alignment: .leading, spacing: HoroSpacing.xxs) {
                Text(client.fullName)
                    .font(HoroFont.listTitle)
                    .foregroundStyle(HoroColor.ink)
                    .lineLimit(1)
                Text(ClientFormat.lastService(client))
                    .font(HoroFont.bodySmall)
                    .foregroundStyle(HoroColor.ink2)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if client.recall {
                Text("Da richiamare")
                    .font(HoroFont.label)
                    .foregroundStyle(HoroColor.statusWarnText)
                    .padding(.vertical, HoroSpacing.xs)
                    .padding(.horizontal, 10)
                    .background(HoroColor.statusWarn.opacity(0.16), in: .capsule)
                    .fixedSize()
            }

            HStack(spacing: 6) {
                ToneSwatch(code: client.tone, size: 20)
                Text(client.tone)
                    .font(HoroFont.bodyStrong)
                    .monospacedDigit()
                    .foregroundStyle(HoroColor.ink)
            }
            .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ClientFormat.accessibilityLabel(client))
    }
}

/// Testi ricavati dalla scheda.
enum ClientFormat {
    static func lastService(_ client: Client, now: Date = .now) -> String {
        guard let date = client.lastServiceAt else {
            return String(localized: "Nessun servizio registrato")
        }
        if client.hadServiceToday(now: now) {
            return String(localized: "Servizio di oggi")
        }
        let day = date.formatted(.dateTime.day().month(.wide))
        return String(localized: "Ultimo servizio \(day)")
    }

    /// "Cliente dal 2022 · ultimo servizio 12 ottobre"
    static func since(_ client: Client, now: Date = .now) -> String {
        let service = lastService(client, now: now).lowercased()
        guard let createdAt = client.createdAt else {
            return String(localized: "Nuova cliente · \(service)")
        }
        let year = createdAt.formatted(.dateTime.year())
        return String(localized: "Cliente dal \(year) · \(service)")
    }

    static func accessibilityLabel(_ client: Client) -> String {
        var parts = [client.fullName, String(localized: "tono \(client.tone)"), lastService(client)]
        if client.recall { parts.append(String(localized: "da richiamare")) }
        return parts.joined(separator: ", ")
    }
}

/// Pressione della riga: leggero scurimento immediato, al tocco e non al rilascio.
private struct RowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay(HoroColor.ink.opacity(configuration.isPressed ? 0.04 : 0))
    }
}

/// Trascinamento solo orizzontale: lo scorrimento verticale della pagina resta libero.
private struct HorizontalPan: UIGestureRecognizerRepresentable {
    let onChanged: (CGFloat) -> Void
    let onEnded: (CGFloat, CGFloat) -> Void

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let recognizer = UIPanGestureRecognizer()
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let translation = recognizer.translation(in: recognizer.view).x
        switch recognizer.state {
        case .changed:
            onChanged(translation)
        case .ended, .cancelled, .failed:
            onEnded(translation, recognizer.velocity(in: recognizer.view).x)
        default:
            break
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y) * 1.2
        }
    }
}

#if DEBUG
#Preview {
    ClientsView()
        .environment(ClientsModel.preview())
        .environment(ChromeState())
}
#endif
