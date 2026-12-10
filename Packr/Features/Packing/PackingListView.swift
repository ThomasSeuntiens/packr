import SwiftUI
import ConfettiSwiftUI
import Pow

struct PackingTab: View {
    @EnvironmentObject private var store: TripStore
    @EnvironmentObject private var router: AppRouter
    @State private var showNewTrip = false

    var body: some View {
        PackrScreen(title: "Inpaklijst") {
            if let id = router.selectedTripID, let trip = store.binding(for: id) {
                PackingListView(trip: trip)
            } else {
                EmptyStateView(symbol: "checklist", title: "Geen reis gekozen",
                               message: "Maak een reis om je slimme inpaklijst te zien.") { showNewTrip = true }
                    .frame(maxHeight: .infinity)
            }
        }
        .sheet(isPresented: $showNewTrip) { NewTripView() }
    }
}

struct PackingListView: View {
    @Binding var trip: Trip
    @EnvironmentObject private var store: TripStore
    @EnvironmentObject private var pro: ProStore
    @EnvironmentObject private var challenges: ChallengeEngine
    @StateObject private var voice = VoiceCommandService()

    @State private var newItemName = ""
    @State private var editingItem: PackItem?
    @State private var timerStart: Date?
    @State private var confetti = 0
    @State private var proRequest: ProFeature?
    @State private var showForgetCheck = false
    @State private var showBudget = false
    @State private var showReminder = false
    @State private var shareItem: ShareURL?
    @State private var toast: String?
    @State private var showResetConfirm = false
    @FocusState private var addFieldFocused: Bool

    var body: some View {
        List {
            Section {
                header
                timerCard
                if !recommendations.isEmpty { recommendationCard }
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))

            ForEach(groupedCategories, id: \.id) { category in
                Section {
                    ForEach(items(in: category)) { item in
                        ItemRow(item: item) { toggle(item) }
                            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                Button { toggle(item) } label: {
                                    Label(item.isPacked ? "Uitvinken" : "Inpakken", systemImage: item.isPacked ? "arrow.uturn.backward" : "checkmark")
                                }
                                .tint(Packr.orange)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) { remove(item) } label: { Label("Verwijder", systemImage: "trash.fill") }
                                Button { toggleStar(item) } label: { Label("Belangrijk", systemImage: item.isStarred ? "star.slash.fill" : "star.fill") }
                                    .tint(.yellow)
                                Button { editingItem = item } label: { Label("Bewerk", systemImage: "pencil") }
                                    .tint(.gray)
                            }
                    }
                } header: {
                    Label(category.name, systemImage: category.symbol)
                        .font(.caption.bold()).foregroundStyle(.secondary).textCase(.uppercase)
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 3, leading: 16, bottom: 3, trailing: 16))
            }

            Section {
                addRow
                Button { showResetConfirm = true } label: {
                    Label("Alles weer afvinken", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(trip.packedCount == 0)
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 24, trailing: 16))
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .confettiCannon(counter: $confetti, num: 40, colors: [Packr.orange, .white, .orange, .yellow], radius: 400)
        .safeAreaInset(edge: .top) { HStack { TripPicker(); Spacer() }.padding(.horizontal) }
        .overlay(alignment: .bottom) { toastView }
        .overlay(alignment: .bottomTrailing) { micButton }
        .sheet(item: $editingItem) { item in
            ItemEditor(item: item, suitcases: trip.suitcases) { updated in
                if let i = trip.items.firstIndex(where: { $0.id == updated.id }) { trip.items[i] = updated }
            } onRequestPro: { proRequest = $0 }
        }
        .sheet(isPresented: $showForgetCheck) { ForgetCheckView(trip: $trip) }
        .sheet(isPresented: $showBudget) { BudgetView(trip: trip) }
        .sheet(isPresented: $showReminder) { ReminderSheet(trip: $trip) }
        .sheet(item: $shareItem) { ShareSheet(items: [$0.url]) }
        .proGate($proRequest)
        .confirmationDialog("Alles weer afvinken?", isPresented: $showResetConfirm, titleVisibility: .visible) {
            Button("Alles uitvinken", role: .destructive) {
                for i in trip.items.indices { trip.items[i].isPacked = false }
                trip.packSeconds = 0
                timerStart = nil
                Haptics.warning()
            }
        }
        .onChange(of: voice.isListening) { _, listening in
            if !listening, !voice.transcript.isEmpty { handleVoice(voice.transcript) }
        }
        .alert("Spraak", isPresented: Binding(get: { voice.errorMessage != nil }, set: { if !$0 { voice.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(voice.errorMessage ?? "") }
        .onDisappear { pauseTimer() }
        .toolbar { ToolbarItem(placement: .topBarTrailing) { moreMenu } }
    }

    // MARK: - Onderdelen

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(trip.destination).font(.title2.bold())
                    Text(trip.startDate.formatted(date: .abbreviated, time: .omitted) + " · \(trip.days) dagen")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: trip.weather.symbol).font(.title2).foregroundStyle(Packr.orange)
                    .accessibilityLabel(trip.weather.title)
            }
            HStack(alignment: .firstTextBaseline) {
                Text("\(Int(trip.progress * 100))%")
                    .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(Packr.orange)
                    .contentTransition(.numericText())
                    .changeEffect(.shine, value: trip.packedCount)
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Label("\(trip.packedCount) van \(trip.items.count) items", systemImage: "checkmark.circle")
                    Label(daysUntilText, systemImage: "calendar")
                }
                .font(.caption).foregroundStyle(.secondary)
            }
            ProgressBar(value: trip.progress, tint: trip.progress >= 1 ? Packr.success : Packr.orange)
        }
        .glassCard()
        .accessibilityElement(children: .combine)
    }

    private var daysUntilText: String {
        let d = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: .now),
                                                to: Calendar.current.startOfDay(for: trip.startDate)).day ?? 0
        return d > 1 ? "nog \(d) dagen" : d == 1 ? "morgen" : d == 0 ? "vandaag" : "onderweg"
    }

    private var timerCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "stopwatch.fill").font(.title3).foregroundStyle(Packr.orange)
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let seconds = trip.packSeconds + Int(timerStart.map { context.date.timeIntervalSince($0) } ?? 0)
                VStack(alignment: .leading, spacing: 0) {
                    Text(String(format: "%02d:%02d", seconds / 60, seconds % 60))
                        .font(.title3.bold().monospacedDigit())
                    Text("Inpaktimer").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button { timerStart == nil ? startTimer() : pauseTimer() } label: {
                Image(systemName: timerStart == nil ? "play.fill" : "pause.fill")
                    .font(.headline).foregroundStyle(.white)
                    .frame(width: 44, height: 44).background(Circle().fill(Packr.orange))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(timerStart == nil ? "Start inpaktimer" : "Pauzeer inpaktimer")
        }
        .glassCard(padding: 12, corner: Packr.smallCorner)
    }

    private var recommendations: [String] { ForgottenAdvisor.recommendations(from: store.trips, for: trip, limit: 3) }

    private var recommendationCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Vaak vergeten bij eerdere reizen", systemImage: "sparkles").font(.subheadline.bold())
            FlowLayout(spacing: 8) {
                ForEach(recommendations, id: \.self) { name in
                    Chip(title: name, systemImage: "plus", selected: false) { add(name) }
                }
            }
        }
        .glassCard(padding: 12, corner: Packr.smallCorner)
    }

    private var addRow: some View {
        HStack {
            Image(systemName: "plus.circle.fill").foregroundStyle(Packr.orange)
            TextField("Item toevoegen", text: $newItemName)
                .focused($addFieldFocused)
                .submitLabel(.done)
                .onSubmit { add(newItemName); newItemName = "" }
        }
        .glassCard(padding: 14, corner: Packr.smallCorner)
    }

    private var micButton: some View {
        Button {
            if voice.isListening { voice.stop() } else { Task { await voice.start() } }
        } label: {
            Image(systemName: voice.isListening ? "waveform" : "mic.fill")
                .font(.title2).foregroundStyle(.white)
                .frame(width: 58, height: 58)
                .background(Circle().fill(Packr.orange).shadow(color: Packr.orange.opacity(0.5), radius: 12))
                .symbolEffect(.variableColor.iterative, isActive: voice.isListening)
        }
        .padding(20)
        .accessibilityLabel(voice.isListening ? "Stop met luisteren" : "Stemcommando, bijvoorbeeld voeg paspoort toe")
    }

    @ViewBuilder private var toastView: some View {
        if let text = voice.isListening ? (voice.transcript.isEmpty ? "Zeg bijv. \"voeg paspoort toe\"" : voice.transcript) : toast {
            Text(text)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(Capsule().fill(.ultraThinMaterial))
                .padding(.bottom, 90)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private var moreMenu: some View {
        Menu {
            Button { showForgetCheck = true } label: { Label("Vergeetcheck", systemImage: "checkmark.shield") }
            Button { showBudget = true } label: { Label("Reisbudget", systemImage: "eurosign.circle") }
            Divider()
            Button { if pro.isPro { exportPDF() } else { proRequest = .pdf } } label: { Label("Exporteer als PDF", systemImage: "doc.richtext") }
            Button { if pro.isPro { showReminder = true } else { proRequest = .reminders } } label: { Label("Herinnering", systemImage: "bell") }
            Button { if pro.isPro { saveTemplate() } else { proRequest = .templates } } label: { Label("Opslaan als sjabloon", systemImage: "doc.on.doc") }
            Button { if pro.isPro { share() } else { proRequest = .share } } label: { Label("Deel via link", systemImage: "link") }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("Meer opties")
    }

    // MARK: - Data

    private var groupedCategories: [PackCategory] {
        let known = Set(store.allCategories.map(\.id))
        let ids = Set(trip.items.map { known.contains($0.categoryID) ? $0.categoryID : PackCategory.other.id })
        return store.allCategories.filter { ids.contains($0.id) }
    }

    private func items(in category: PackCategory) -> [PackItem] {
        let known = Set(store.allCategories.map(\.id))
        return trip.items
            .filter { $0.categoryID == category.id || (category.id == PackCategory.other.id && !known.contains($0.categoryID)) }
            .sorted { ($0.isPacked ? 1 : 0, $0.isStarred ? 0 : 1, $0.name) < ($1.isPacked ? 1 : 0, $1.isStarred ? 0 : 1, $1.name) }
    }

    // MARK: - Acties

    private func toggle(_ item: PackItem) {
        guard let i = trip.items.firstIndex(where: { $0.id == item.id }) else { return }
        withAnimation(.snappy) { trip.items[i].isPacked.toggle() }
        Haptics.check(trip.items[i].isPacked)
        if trip.items[i].isPacked, timerStart == nil, trip.packedCount == 1 { startTimer() }
        if trip.progress >= 1 {
            pauseTimer()
            confetti += 1
            Haptics.success()
            challenges.recordFinished(trip: trip, store: store)
        }
    }

    private func toggleStar(_ item: PackItem) {
        guard let i = trip.items.firstIndex(where: { $0.id == item.id }) else { return }
        trip.items[i].isStarred.toggle()
        Haptics.tap()
    }

    private func remove(_ item: PackItem) {
        withAnimation { trip.items.removeAll { $0.id == item.id } }
    }

    private func add(_ raw: String) {
        let name = raw.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        if trip.items.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            show("\(name) staat al op je lijst"); return
        }
        withAnimation {
            trip.items.append(PackItem(name: name, categoryID: PackCategory.other.id, weightGrams: PackingGenerator.guessWeight(for: name)))
        }
        Haptics.tap()
    }

    private func handleVoice(_ text: String) {
        guard let command = VoiceCommandService.parse(text) else { return }
        switch command {
        case .add(let name):
            add(name); show("\(name) toegevoegd")
        case .check(let name):
            if let item = trip.items.first(where: { $0.name.localizedCaseInsensitiveContains(name) }) {
                if !item.isPacked { toggle(item) }
                show("\(item.name) afgevinkt")
            } else { show("\(name) niet gevonden") }
        case .remove(let name):
            if let item = trip.items.first(where: { $0.name.localizedCaseInsensitiveContains(name) }) {
                remove(item); show("\(item.name) verwijderd")
            } else { show("\(name) niet gevonden") }
        }
    }

    private func show(_ text: String) {
        withAnimation { toast = text }
        Task { try? await Task.sleep(for: .seconds(2)); withAnimation { if toast == text { toast = nil } } }
    }

    private func startTimer() { timerStart = .now; Haptics.tap() }

    private func pauseTimer() {
        guard let start = timerStart else { return }
        trip.packSeconds += Int(Date.now.timeIntervalSince(start))
        timerStart = nil
    }

    private func exportPDF() {
        if let url = PDFExporter.export(trip, categories: store.category(for:)) { shareItem = ShareURL(url: url) }
    }

    private func saveTemplate() {
        store.templates.append(TripTemplate(name: "\(trip.destination) (\(trip.days) d)", items: trip.items))
        show("Sjabloon opgeslagen")
    }

    private func share() {
        if let url = store.shareURL(for: trip) { shareItem = ShareURL(url: url) }
    }
}

struct ItemRow: View {
    let item: PackItem
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(item.isPacked ? Packr.orange : .clear)
                        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(item.isPacked ? Packr.orange : Color.secondary.opacity(0.5), lineWidth: 2))
                        .frame(width: 24, height: 24)
                    if item.isPacked {
                        Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                Text(item.quantity > 1 ? "\(item.name) (\(item.quantity))" : item.name)
                    .strikethrough(item.isPacked, color: .secondary)
                    .foregroundStyle(item.isPacked ? .secondary : .primary)
                Spacer()
                if item.isStarred { Image(systemName: "star.fill").font(.caption).foregroundStyle(.yellow) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassCard(padding: 12, corner: 14)
        .accessibilityLabel(item.quantity > 1 ? "\(item.name), \(item.quantity) stuks" : item.name)
        .accessibilityValue(item.isPacked ? "ingepakt" : "niet ingepakt")
        .accessibilityHint("Dubbeltik om af te vinken. Veeg voor meer acties.")
    }
}
