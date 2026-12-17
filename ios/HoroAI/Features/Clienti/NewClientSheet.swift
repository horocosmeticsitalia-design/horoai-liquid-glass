import SwiftUI

/// Foglio "Nuovo cliente": nome, telefono, tono, consensi e note.
/// I controlli sono quelli delle regole del database, mostrati subito sotto ai campi.
struct NewClientSheet: View {
    let onCreated: (String) -> Void

    @Environment(ClientsModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ClientDraft()
    @State private var showsErrors = false
    @State private var saveError: String?
    @FocusState private var focusedField: Field?

    private enum Field {
        case name
        case phone
        case notes
    }

    private var problems: [ClientValidation.Problem] {
        ClientValidation.problems(in: draft)
    }

    private func shows(_ problem: ClientValidation.Problem) -> Bool {
        showsErrors && problems.contains(problem)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    identityCard
                    toneSection
                    consentCard
                    notesCard
                    if let saveError {
                        FormMessage(text: saveError)
                    }
                }
                .padding(.horizontal, HoroSpacing.screen)
                .padding(.top, HoroSpacing.s)
                .padding(.bottom, HoroSpacing.section)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(HoroColor.page)
            .navigationTitle("Nuovo cliente")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla", systemImage: "xmark") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button("Salva la scheda", action: save)
                    .buttonStyle(.horoGold)
                    .opacity(problems.isEmpty ? 1 : 0.55)
                    .padding(.horizontal, HoroSpacing.screen)
                    .padding(.vertical, HoroSpacing.s)
                    .accessibilityHint(problems.isEmpty ? Text(verbatim: "") : Text("Mancano dei dati: tocca per vedere quali."))
            }
        }
        .presentationBackground(HoroColor.page)
        .interactiveDismissDisabled(!draft.fullName.isEmpty || !draft.notes.isEmpty)
    }

    // MARK: Sezioni

    private var identityCard: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.s) {
            VStack(spacing: 0) {
                FormRow(label: "Nome e cognome") {
                    TextField("Es. Laura Bruno", text: $draft.fullName)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .textContentType(nil)
                        .submitLabel(.next)
                        .focused($focusedField, equals: .name)
                        .onSubmit { focusedField = .phone }
                        .accessibilityLabel("Nome e cognome")
                }
                Rectangle().fill(HoroColor.fill1).frame(height: 1)
                FormRow(label: "Telefono (facoltativo)") {
                    TextField("+39", text: $draft.phone)
                        .keyboardType(.phonePad)
                        .textContentType(nil)
                        .focused($focusedField, equals: .phone)
                        .accessibilityLabel("Telefono, facoltativo")
                }
            }
            .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.list))
            .overlay {
                RoundedRectangle(cornerRadius: HoroRadius.list)
                    .strokeBorder(shows(.name) || shows(.phone) ? HoroColor.statusBad : .clear, lineWidth: 1.5)
            }

            if shows(.name) {
                FieldError(text: "Scrivi nome e cognome per salvare la scheda.")
            }
            if shows(.phone) {
                FieldError(text: "Scrivi il telefono solo con numeri, spazi e il + iniziale.")
            }
        }
    }

    private var toneSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Tono attuale")
                .font(HoroFont.cardTitle)
                .foregroundStyle(HoroColor.ink)
                .accessibilityAddTraits(.isHeader)
            FlowLayout(spacing: HoroSpacing.s) {
                ForEach(HairTone.catalog) { tone in
                    ToneChip(tone: tone, isSelected: draft.tone == tone.code) {
                        draft.tone = tone.code
                    }
                }
            }
        }
    }

    private var consentCard: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.s) {
            VStack(spacing: 0) {
                ConsentToggle(
                    title: "Consenso al trattamento dei dati",
                    detail: "Necessario per salvare la scheda: tono, salute del capello, note e sensibilità della cute.",
                    isOn: $draft.dataConsent
                )
                Rectangle().fill(HoroColor.fill1).frame(height: 1).padding(.leading, HoroSpacing.l)
                ConsentToggle(
                    title: "Consenso alle foto",
                    detail: "Solo per lo storico del salone, mai condivise senza chiedere.",
                    isOn: $draft.photoConsent
                )
            }
            .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.list))
            .overlay {
                RoundedRectangle(cornerRadius: HoroRadius.list)
                    .strokeBorder(shows(.dataConsent) ? HoroColor.statusBad : .clear, lineWidth: 1.5)
            }

            if shows(.dataConsent) {
                FieldError(text: "Serve il consenso della cliente al trattamento dei dati.")
            }
        }
    }

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.s) {
            FormRow(label: "Note") {
                TextField("Allergie, preferenze, sensibilità della cute", text: $draft.notes, axis: .vertical)
                    .lineLimit(3...8)
                    .focused($focusedField, equals: .notes)
                    .accessibilityLabel("Note")
            }
            .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.list))

            if shows(.notes) {
                FieldError(text: "Le note possono avere al massimo 1000 caratteri.")
            }
        }
    }

    // MARK: Salvataggio

    private func save() {
        guard problems.isEmpty else {
            showsErrors = true
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            focusedField = problems.contains(.name) ? .name : problems.contains(.phone) ? .phone : nil
            return
        }
        do throws(DataError) {
            let id = try model.add(draft)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            dismiss()
            onCreated(id)
        } catch {
            saveError = error.message
        }
    }
}

/// Etichetta piccola sopra il campo, come nella grafica.
private struct FormRow<Field: View>: View {
    let label: LocalizedStringKey
    @ViewBuilder var field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.xxs) {
            Text(label)
                .font(HoroFont.caption.weight(.semibold))
                .foregroundStyle(HoroColor.ink2)
                .accessibilityHidden(true)
            field
                .font(HoroFont.input)
                .foregroundStyle(HoroColor.ink)
                .padding(.vertical, HoroSpacing.xs)
        }
        .padding(.horizontal, HoroSpacing.l)
        .padding(.vertical, HoroSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct FieldError: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .font(HoroFont.bodyStrong)
            .foregroundStyle(HoroColor.statusBadText)
            .padding(.horizontal, 6)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct ConsentToggle: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: HoroSpacing.xxs) {
                Text(title)
                    .font(HoroFont.button.weight(.regular))
                    .foregroundStyle(HoroColor.ink)
                Text(detail)
                    .font(HoroFont.caption)
                    .foregroundStyle(HoroColor.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(HoroColor.ink)
        .padding(.horizontal, HoroSpacing.l)
        .padding(.vertical, 10)
    }
}

/// Pillola di un tono: campione e codice. Selezionata, ha fondo bianco e bordo ink.
private struct ToneChip: View {
    let tone: HairTone
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: HoroSpacing.s) {
                ToneSwatch(code: tone.code)
                Text(tone.code)
                    .font(HoroFont.bodyStrong)
                    .monospacedDigit()
                    .foregroundStyle(HoroColor.ink)
            }
            .padding(.vertical, 5)
            .padding(.leading, 5)
            .padding(.trailing, 14)
            .frame(minHeight: HoroSize.touchMin)
            .background(isSelected ? Color.white : HoroColor.ink.opacity(0.05), in: .capsule)
            .overlay {
                Capsule().strokeBorder(isSelected ? HoroColor.ink : .clear, lineWidth: 2)
            }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(tone.code), \(tone.name)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Disposizione che va a capo quando la riga è piena.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let height = rows.last.map { $0.y + $0.height } ?? 0
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrange(subviews, width: bounds.width)
        for row in rows {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: bounds.minY + row.y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
        }
    }

    private struct Row {
        var indices: [Int] = []
        var y: CGFloat = 0
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width maxWidth: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            if !current.indices.isEmpty, needed > maxWidth {
                let nextY = current.y + current.height + spacing
                rows.append(current)
                current = Row(y: nextY)
            }
            current.width = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            current.height = max(current.height, size.height)
            current.indices.append(index)
        }
        if !current.indices.isEmpty { rows.append(current) }
        return rows
    }
}

#if DEBUG
#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            NewClientSheet { _ in }
                .environment(ClientsModel.preview())
        }
}
#endif
