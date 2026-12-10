import SwiftUI

struct TipsView: View {
    @EnvironmentObject private var store: TripStore
    @EnvironmentObject private var router: AppRouter
    @State private var destination = ""
    @State private var saved: Set<String> = []

    private var currentDestination: String {
        destination.isEmpty ? (store.trips.first { $0.id == router.selectedTripID }?.destination ?? "Lissabon") : destination
    }

    var body: some View {
        PackrScreen(title: "Tips voor jou") {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Menu {
                        ForEach(Destinations.all, id: \.name) { city in
                            Button(city.name) { destination = city.name }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "mappin.circle.fill").foregroundStyle(Packr.orange)
                            Text(currentDestination).font(.headline)
                            Image(systemName: "chevron.down").font(.caption.bold())
                        }
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(Capsule().fill(.ultraThinMaterial))
                    }
                    .accessibilityLabel("Bestemming: \(currentDestination)")

                    Text("Kies je interesses").font(.caption.bold()).foregroundStyle(.secondary)
                    FlowLayout(spacing: 8) {
                        ForEach(Interest.allCases) { interest in
                            Chip(title: interest.title, systemImage: interest.symbol, selected: store.interests.contains(interest)) {
                                if store.interests.contains(interest) { store.interests.remove(interest) } else { store.interests.insert(interest) }
                                Haptics.tap()
                            }
                        }
                    }

                    if Destinations.find(currentDestination) == nil {
                        Label("Voor \(currentDestination) hebben we nog geen stadstips; dit zijn algemene tips.", systemImage: "info.circle")
                            .font(.footnote).foregroundStyle(.secondary)
                    }

                    ForEach(Destinations.tips(for: currentDestination, interests: store.interests)) { tip in
                        TipCard(tip: tip, isSaved: saved.contains(tip.title)) {
                            if saved.contains(tip.title) { saved.remove(tip.title) } else { saved.insert(tip.title) }
                            Haptics.tap()
                        }
                    }

                    Text("Ingebouwde richtwaarden, geen live data.")
                        .font(.caption).foregroundStyle(.tertiary).frame(maxWidth: .infinity)
                }
                .padding(16)
            }
        }
    }
}

struct TipCard: View {
    let tip: DestinationTip
    let isSaved: Bool
    let onSave: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LinearGradient(colors: [Packr.orange.opacity(0.45), Packr.orange.opacity(0.08)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: tip.symbol).font(.title2).foregroundStyle(.white)
            }
            .frame(width: 64, height: 64)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(tip.title).font(.headline)
                Text(tip.body).font(.subheadline).foregroundStyle(.secondary)
                Text(tip.interest.title).font(.caption.bold()).foregroundStyle(Packr.orange)
            }
            Spacer(minLength: 0)
            Button(action: onSave) {
                Image(systemName: isSaved ? "heart.fill" : "heart").foregroundStyle(isSaved ? Packr.orange : .secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isSaved ? "Verwijder uit bewaard" : "Bewaar tip")
        }
        .glassCard(padding: 12, corner: Packr.smallCorner)
    }
}
