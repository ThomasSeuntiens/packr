import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: TripStore
    @EnvironmentObject private var pro: ProStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appearance") private var appearance = Appearance.system.rawValue
    @AppStorage("theme") private var theme = PackrTheme.deepBlack.rawValue
    @State private var proRequest: ProFeature?
    @State private var showPaywall = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if pro.isPro {
                        Label("Packr Pro is actief", systemImage: "checkmark.seal.fill").foregroundStyle(Packr.orange)
                    } else {
                        Button { showPaywall = true } label: {
                            Label("Ontgrendel Pro – \(pro.displayPrice)", systemImage: "star.circle.fill")
                        }
                        Button("Aankopen herstellen") { Task { await pro.restore() } }
                    }
                }

                Section("Weergave") {
                    Picker("Modus", selection: $appearance) {
                        ForEach(Appearance.allCases) { Text($0.title).tag($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    Picker("Thema", selection: Binding(get: { theme }, set: { new in
                        if pro.isPro || new == PackrTheme.deepBlack.rawValue { theme = new } else { proRequest = .themes }
                    })) {
                        ForEach(PackrTheme.allCases) { t in
                            Text(t.title + (pro.isPro || t == .deepBlack ? "" : " (Pro)")).tag(t.rawValue)
                        }
                    }
                }

                Section("Interesses voor tips") {
                    ForEach(Interest.allCases) { interest in
                        Toggle(isOn: Binding(get: { store.interests.contains(interest) },
                                             set: { on in if on { store.interests.insert(interest) } else { store.interests.remove(interest) } })) {
                            Label(interest.title, systemImage: interest.symbol)
                        }
                    }
                }

                Section {
                    ForEach(store.customCategories) { Label($0.name, systemImage: $0.symbol) }
                        .onDelete { store.customCategories.remove(atOffsets: $0) }
                    if store.customCategories.isEmpty { Text("Voeg categorieën toe via een item bewerken.").foregroundStyle(.secondary) }
                } header: { Text("Eigen categorieën") }

                Section {
                    ForEach(store.templates) { Text($0.name) }
                        .onDelete { store.templates.remove(atOffsets: $0) }
                    if store.templates.isEmpty { Text("Bewaar een lijst als sjabloon via het menu op de inpaklijst.").foregroundStyle(.secondary) }
                } header: { Text("Sjablonen") }

                Section {
                    Toggle("Synchroniseer via iCloud", isOn: $store.iCloudSyncEnabled)
                } header: { Text("Synchronisatie") } footer: {
                    Text("Synchroniseert tussen iPhone en iPad zodra iCloud bij publicatie gekoppeld is. Foto's blijven altijd alleen op dit apparaat. Zonder iCloud werkt Packr volledig lokaal.")
                }

                Section("Privacy") {
                    Label("Geen account, geen tracking", systemImage: "hand.raised.fill")
                    Label("Kofferscans gebeuren op je iPhone", systemImage: "iphone")
                    Link(destination: URL(string: "https://example.com/packr/privacy")!) {
                        Label("Privacybeleid", systemImage: "doc.text")
                    }
                }

                Section {
                    LabeledContent("Versie", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                    Link("Open-source: ConfettiSwiftUI (MIT)", destination: URL(string: "https://github.com/simibac/ConfettiSwiftUI")!)
                    Link("Open-source: Pow (MIT)", destination: URL(string: "https://github.com/EmergeTools/Pow")!)
                } header: { Text("Over Packr") }
            }
            .scrollContentBackground(.hidden)
            .packrBackground()
            .navigationTitle("Instellingen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Klaar") { dismiss() } } }
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .proGate($proRequest)
        }
    }
}
