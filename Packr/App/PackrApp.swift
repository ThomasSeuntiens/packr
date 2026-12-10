import SwiftUI

@main
struct PackrApp: App {
    @StateObject private var store = TripStore()
    @StateObject private var pro = ProStore()
    @StateObject private var challenges = ChallengeEngine()
    @AppStorage("appearance") private var appearance = Appearance.system.rawValue

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(pro)
                .environmentObject(challenges)
                .preferredColorScheme(Appearance(rawValue: appearance)?.scheme)
                .tint(Packr.orange)
        }
    }
}

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String { switch self { case .system: "Systeem"; case .light: "Licht"; case .dark: "Donker" } }
    var scheme: ColorScheme? { switch self { case .system: nil; case .light: .light; case .dark: .dark } }
}

enum AppTab: Hashable { case trips, list, suitcase, tips }

final class AppRouter: ObservableObject {
    @Published var tab: AppTab = .trips
    @Published var selectedTripID: UUID?
}

struct RootView: View {
    @EnvironmentObject private var store: TripStore
    @EnvironmentObject private var challenges: ChallengeEngine
    @StateObject private var router = AppRouter()
    @State private var importedTrip: Trip?

    var body: some View {
        TabView(selection: $router.tab) {
            TripsView()
                .tabItem { Label("Reizen", systemImage: "map.fill") }.tag(AppTab.trips)
            PackingTab()
                .tabItem { Label("Lijst", systemImage: "checklist") }.tag(AppTab.list)
            SuitcaseTab()
                .tabItem { Label("Koffer", systemImage: "suitcase.rolling.fill") }.tag(AppTab.suitcase)
            TipsView()
                .tabItem { Label("Tips", systemImage: "lightbulb.fill") }.tag(AppTab.tips)
        }
        .environmentObject(router)
        .onAppear {
            if router.selectedTripID == nil { router.selectedTripID = store.upcomingTrip?.id }
            challenges.evaluate(store: store)
        }
        .onChange(of: store.trips) { _, _ in
            if let id = router.selectedTripID, !store.trips.contains(where: { $0.id == id }) {
                router.selectedTripID = store.upcomingTrip?.id
            }
            challenges.evaluate(store: store)
        }
        .onOpenURL { url in importedTrip = store.importTrip(from: url) }
        .alert("Gedeelde reis importeren?", isPresented: Binding(get: { importedTrip != nil }, set: { if !$0 { importedTrip = nil } })) {
            Button("Importeren") {
                if let trip = importedTrip { store.addTrip(trip); router.selectedTripID = trip.id; router.tab = .list }
                importedTrip = nil
            }
            Button("Annuleren", role: .cancel) { importedTrip = nil }
        } message: {
            Text("\(importedTrip?.destination ?? "") met \(importedTrip?.items.count ?? 0) items.")
        }
    }
}

/// Lege toestand in Packr-stijl.
struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String
    var action: (() -> Void)? = nil
    var actionTitle: String = "Nieuwe reis"

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: 44)).foregroundStyle(Packr.orange).accessibilityHidden(true)
            Text(title).font(.title3.bold())
            Text(message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            if let action {
                Button(actionTitle, action: action).buttonStyle(PrimaryButtonStyle()).padding(.top, 6)
            }
        }
        .glassCard(padding: 24)
        .padding()
    }
}

/// Gedeelde navigatiekop met het Packr-logo.
struct PackrToolbar: ToolbarContent {
    @Binding var showSettings: Bool
    @Binding var showChallenges: Bool

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            HStack(spacing: 6) {
                Image(systemName: "suitcase.rolling.fill").foregroundStyle(Packr.orange)
                Text("Packr").font(.headline)
            }
            .accessibilityElement(children: .combine)
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button { showChallenges = true } label: { Image(systemName: "trophy.fill") }
                .accessibilityLabel("Uitdagingen")
            Button { showSettings = true } label: { Image(systemName: "gearshape.fill") }
                .accessibilityLabel("Instellingen")
        }
    }
}

/// Tab-scherm dat de navigatie, instellingen en uitdagingen-sheets combineert.
struct PackrScreen<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content
    @State private var showSettings = false
    @State private var showChallenges = false

    var body: some View {
        NavigationStack {
            content()
                .packrBackground()
                .navigationTitle(title)
                .toolbar { PackrToolbar(showSettings: $showSettings, showChallenges: $showChallenges) }
                .sheet(isPresented: $showSettings) { SettingsView() }
                .sheet(isPresented: $showChallenges) { ChallengesView() }
        }
    }
}

/// Kiest de reis voor de tabs Lijst en Koffer.
struct TripPicker: View {
    @EnvironmentObject private var store: TripStore
    @EnvironmentObject private var router: AppRouter

    var body: some View {
        Menu {
            ForEach(store.trips) { trip in
                Button { router.selectedTripID = trip.id } label: {
                    Label(trip.destination, systemImage: router.selectedTripID == trip.id ? "checkmark" : "airplane")
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(currentName).font(.subheadline.weight(.semibold))
                Image(systemName: "chevron.down").font(.caption.bold())
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(Capsule().fill(.ultraThinMaterial))
        }
        .accessibilityLabel("Kies reis, huidige: \(currentName)")
    }

    private var currentName: String {
        store.trips.first { $0.id == router.selectedTripID }?.destination ?? "Kies reis"
    }
}
