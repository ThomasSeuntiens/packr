import SwiftUI

struct PaywallView: View {
    @EnvironmentObject private var pro: ProStore
    @Environment(\.dismiss) private var dismiss
    var highlighted: ProFeature? = nil

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    ZStack {
                        Circle().fill(Packr.orange.opacity(0.18)).frame(width: 110, height: 110)
                        Image(systemName: "suitcase.rolling.fill").font(.system(size: 48)).foregroundStyle(Packr.orange)
                    }
                    .accessibilityHidden(true)
                    .padding(.top, 12)

                    Text("Pak slimmer, voor altijd").font(.largeTitle.bold()).multilineTextAlignment(.center)
                    Text("Eén keer betalen. Geen abonnement, geen account.")
                        .font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center)

                    if let highlighted {
                        Label("\(highlighted.title) hoort bij Packr Pro", systemImage: highlighted.symbol)
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Packr.orange)
                            .glassCard(padding: 12, corner: Packr.smallCorner)
                    }

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(ProFeature.allCases) { feature in
                            VStack(alignment: .leading, spacing: 6) {
                                Image(systemName: feature.symbol).font(.title3).foregroundStyle(Packr.orange)
                                Text(feature.title).font(.subheadline.bold())
                                Text(feature.subtitle).font(.caption).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .glassCard(padding: 12, corner: Packr.smallCorner)
                            .accessibilityElement(children: .combine)
                        }
                    }

                    Button {
                        Task { await pro.purchase(); if pro.isPro { dismiss() } }
                    } label: {
                        if pro.isPurchasing { ProgressView().tint(.white) } else { Text("Ontgrendel Pro – \(pro.displayPrice)") }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(pro.isPurchasing)

                    Button("Aankopen herstellen") { Task { await pro.restore(); if pro.isPro { dismiss() } } }
                        .font(.subheadline.weight(.semibold)).tint(.primary)

                    HStack(spacing: 16) {
                        Link("Privacybeleid", destination: URL(string: "https://example.com/packr/privacy")!)
                        Link("Gebruiksvoorwaarden", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                    }
                    .font(.caption).foregroundStyle(.secondary)
                }
                .padding(20)
            }
            .packrBackground()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark.circle.fill").font(.title2) }
                        .tint(.secondary).accessibilityLabel("Sluiten")
                }
            }
            .alert("Packr Pro", isPresented: Binding(get: { pro.errorMessage != nil }, set: { if !$0 { pro.errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(pro.errorMessage ?? "") }
        }
    }
}

/// Toont het uitlegscherm als een gratis gebruiker een Pro-functie probeert.
struct ProGate: ViewModifier {
    @EnvironmentObject private var pro: ProStore
    @Binding var requested: ProFeature?

    func body(content: Content) -> some View {
        content.sheet(item: $requested) { feature in
            PaywallView(highlighted: feature).environmentObject(pro)
        }
    }
}

extension View {
    func proGate(_ requested: Binding<ProFeature?>) -> some View { modifier(ProGate(requested: requested)) }
}
