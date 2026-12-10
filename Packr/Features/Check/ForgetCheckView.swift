import SwiftUI

/// Laatste check voor vertrek: de 10 dingen die het vaakst vergeten worden.
struct ForgetCheckView: View {
    @Binding var trip: Trip
    @EnvironmentObject private var challenges: ChallengeEngine
    @EnvironmentObject private var store: TripStore
    @Environment(\.dismiss) private var dismiss
    @State private var checked: Set<String> = []

    struct CheckItem: Identifiable { let name: String; let symbol: String; var id: String { name } }

    static let items: [CheckItem] = [
        .init(name: "Paspoort", symbol: "person.text.rectangle.fill"), .init(name: "Oplader", symbol: "powerplug.fill"),
        .init(name: "Medicijnen", symbol: "pills.fill"), .init(name: "Deur op slot", symbol: "lock.fill"),
        .init(name: "Geld", symbol: "banknote.fill"), .init(name: "Telefoon", symbol: "iphone"),
        .init(name: "Sleutels", symbol: "key.fill"), .init(name: "Bril", symbol: "eyeglasses"),
        .init(name: "Hoofdtelefoon", symbol: "headphones"), .init(name: "Tandenborstel", symbol: "mouth.fill"),
    ]

    private var allDone: Bool { checked.count == Self.items.count }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    Text("Laatste check voordat je vertrekt.").font(.subheadline).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(Self.items) { item in
                        let name = item.name, symbol = item.symbol
                        Button {
                            if checked.contains(name) { checked.remove(name) } else { checked.insert(name) }
                            Haptics.check(checked.contains(name))
                            if allDone { finish() }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: symbol).frame(width: 28).foregroundStyle(Packr.orange)
                                Text(name)
                                Spacer()
                                Image(systemName: checked.contains(name) ? "checkmark.square.fill" : "square")
                                    .font(.title3)
                                    .foregroundStyle(checked.contains(name) ? Packr.success : .secondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .glassCard(padding: 12, corner: 14)
                        .accessibilityValue(checked.contains(name) ? "gecheckt" : "niet gecheckt")
                    }
                    if allDone {
                        VStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill").font(.system(size: 64)).foregroundStyle(Packr.success)
                                .symbolEffect(.bounce, value: allDone)
                            Text("Alles gecheckt").font(.headline)
                        }
                        .padding(.top, 12)
                        .transition(.scale.combined(with: .opacity))
                    }
                }
                .padding(16)
                .animation(.spring, value: allDone)
            }
            .packrBackground()
            .navigationTitle("Vergeetcheck")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Klaar") { dismiss() } } }
        }
    }

    private func finish() {
        trip.forgetCheckDone = true
        Haptics.success()
        challenges.evaluate(store: store)
    }
}
