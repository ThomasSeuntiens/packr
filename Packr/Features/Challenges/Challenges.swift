import SwiftUI
import ConfettiSwiftUI

struct Challenge: Codable, Identifiable, Hashable {
    let id: String
    let category: String
    let symbol: String
    let title: String
    let description: String
    let metric: String
    let target: Int
}

/// Berekent de voortgang van 130 uitdagingen lokaal uit je reizen.
@MainActor
final class ChallengeEngine: ObservableObject {
    @Published private(set) var challenges: [Challenge] = []
    @Published private(set) var progress: [String: Double] = [:]
    @Published var newlyCompleted: Challenge?

    @AppStorage("scanCount") private var scanCount = 0
    @AppStorage("finishedTripIDs") private var finishedRaw = ""

    init() {
        if let url = Bundle.main.url(forResource: "challenges", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let list = try? JSONDecoder().decode([Challenge].self, from: data) {
            challenges = list
        }
    }

    var categories: [String] {
        var seen = Set<String>()
        return challenges.map(\.category).filter { seen.insert($0).inserted }
    }

    func recordScan(store: TripStore) {
        scanCount += 1
        evaluate(store: store)
    }

    func recordFinished(trip: Trip, store: TripStore) {
        var ids = Set(finishedRaw.split(separator: ",").map(String.init))
        ids.insert(trip.id.uuidString)
        finishedRaw = ids.joined(separator: ",")
        evaluate(store: store)
    }

    func evaluate(store: TripStore) {
        let trips = store.trips
        let completed = trips.filter { $0.progress >= 1 && !$0.items.isEmpty }
        let countries = Set(trips.map { $0.country.isEmpty ? $0.destination.lowercased() : $0.country }).count
        let forgetChecks = trips.filter(\.forgetCheckDone).count

        var result: [String: Double] = [:]
        for c in challenges {
            let t = Double(max(c.target, 1))
            let value: Double
            switch c.metric {
            case "fastPack":
                value = completed.contains { $0.packSeconds > 0 && $0.packSeconds <= c.target } ? 1 : 0
            case "minimalist":
                value = completed.contains { $0.items.count <= c.target } ? 1 : 0
            case "light":
                value = completed.contains { trip in trip.suitcases.first.map { trip.estimatedWeightKg(for: $0) <= Double(c.target) } ?? false } ? 1 : 0
            case "countries": value = Double(countries) / t
            case "tripsCreated": value = Double(trips.count + finishedTripsNoLongerStored(trips)) / t
            case "tripsCompleted": value = Double(max(completed.count, finishedCount)) / t
            case "longTrip": value = completed.contains { $0.days >= c.target } ? 1 : 0
            case "forgetChecks": value = Double(forgetChecks) / t
            case "scans": value = Double(scanCount) / t
            default:
                if c.metric.hasPrefix("activity:"), let activity = Activity(rawValue: String(c.metric.dropFirst(9))) {
                    value = Double(trips.filter { $0.activities.contains(activity) }.count) / t
                } else { value = 0 }
            }
            result[c.id] = min(value, 1)
        }
        progress = result

        let done = Set(result.filter { $0.value >= 1 }.map(\.key))
        let fresh = done.subtracting(store.completedChallenges)
        if !fresh.isEmpty {
            store.completedChallenges.formUnion(fresh)
            newlyCompleted = challenges.first { fresh.contains($0.id) }
        }
    }

    private var finishedCount: Int { finishedRaw.split(separator: ",").count }

    private func finishedTripsNoLongerStored(_ trips: [Trip]) -> Int {
        let current = Set(trips.map(\.id.uuidString))
        return finishedRaw.split(separator: ",").filter { !current.contains(String($0)) }.count
    }
}

struct ChallengesView: View {
    @EnvironmentObject private var engine: ChallengeEngine
    @EnvironmentObject private var store: TripStore
    @Environment(\.dismiss) private var dismiss
    @State private var category: String?
    @State private var confetti = 0

    private var visible: [Challenge] {
        engine.challenges.filter { category == nil || $0.category == category }
    }
    private var doneCount: Int { engine.challenges.filter { (engine.progress[$0.id] ?? 0) >= 1 }.count }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Haal meer uit je reizen met leuke uitdagingen.").font(.subheadline).foregroundStyle(.secondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            Chip(title: "Alle", selected: category == nil) { category = nil }
                            ForEach(engine.categories, id: \.self) { c in
                                Chip(title: c, systemImage: engine.challenges.first { $0.category == c }?.symbol,
                                     selected: category == c) { category = c }
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(doneCount) van \(engine.challenges.count) voltooid").font(.headline)
                        ProgressBar(value: engine.challenges.isEmpty ? 0 : Double(doneCount) / Double(engine.challenges.count))
                    }
                    .glassCard()

                    Text("UITDAGINGEN").font(.caption.bold()).foregroundStyle(.secondary)
                    LazyVStack(spacing: 8) {
                        ForEach(visible) { c in ChallengeRow(challenge: c, progress: engine.progress[c.id] ?? 0) }
                    }
                }
                .padding(16)
            }
            .packrBackground()
            .navigationTitle("Uitdagingen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Klaar") { dismiss() } } }
            .confettiCannon(counter: $confetti, num: 40, colors: [Packr.orange, .white, .yellow], radius: 350)
            .onAppear { engine.evaluate(store: store); if engine.newlyCompleted != nil { confetti += 1; engine.newlyCompleted = nil } }
        }
    }
}

struct ChallengeRow: View {
    let challenge: Challenge
    let progress: Double

    var body: some View {
        let done = progress >= 1
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(done ? Packr.orange : Color.primary.opacity(0.08))
                Image(systemName: done ? "checkmark" : challenge.symbol)
                    .font(.headline).foregroundStyle(done ? .white : Packr.orange)
            }
            .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 4) {
                Text(challenge.title).font(.subheadline.bold())
                Text(challenge.description).font(.caption).foregroundStyle(.secondary)
                ProgressBar(value: progress, height: 6)
            }
            if done {
                Image(systemName: "rosette").font(.title2).foregroundStyle(Packr.orange)
                    .accessibilityLabel("Badge behaald")
            }
        }
        .glassCard(padding: 12, corner: Packr.smallCorner)
        .accessibilityElement(children: .combine)
        .accessibilityValue(done ? "voltooid" : "\(Int(progress * 100)) procent")
    }
}
