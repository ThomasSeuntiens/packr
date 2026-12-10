import Foundation
import SwiftUI
import UIKit
import WidgetKit

/// Lokale opslag van alle gegevens als JSON in de Documents-map. Geen account nodig.
@MainActor
final class TripStore: ObservableObject {
    @Published var trips: [Trip] = [] { didSet { save() } }
    @Published var customCategories: [PackCategory] = [] { didSet { save() } }
    @Published var templates: [TripTemplate] = [] { didSet { save() } }
    @Published var interests: Set<Interest> = [.food, .walking] { didSet { save() } }
    @Published var completedChallenges: Set<String> = [] { didSet { save() } }
    @Published var iCloudSyncEnabled: Bool = false { didSet { save(); if iCloudSyncEnabled { pushToCloud() } } }

    private var isLoading = false
    private let fileURL: URL = {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("packr.json")
    }()

    private struct Snapshot: Codable {
        var trips: [Trip]
        var customCategories: [PackCategory]
        var templates: [TripTemplate]
        var interests: Set<Interest>
        var completedChallenges: Set<String>
        var iCloudSyncEnabled: Bool?
    }

    static let freeTripLimit = 1

    init() {
        load()
        NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                                               object: NSUbiquitousKeyValueStore.default, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.pullFromCloud() }
        }
    }

    var allCategories: [PackCategory] { PackCategory.builtIn + customCategories }

    func category(for id: String) -> PackCategory {
        allCategories.first { $0.id == id } ?? .other
    }

    func canAddTrip(isPro: Bool) -> Bool { isPro || trips.count < Self.freeTripLimit }

    // MARK: - Reizen

    @discardableResult
    func addTrip(_ trip: Trip) -> Trip {
        trips.insert(trip, at: 0)
        return trip
    }

    func update(_ trip: Trip) {
        guard let index = trips.firstIndex(where: { $0.id == trip.id }) else { return }
        trips[index] = trip
    }

    /// Verwijdert de reis én alle bijbehorende foto's van het apparaat.
    func delete(_ trip: Trip) {
        for suitcase in trip.suitcases { suitcase.photoFiles.forEach(PhotoStore.delete) }
        trips.removeAll { $0.id == trip.id }
    }

    func binding(for id: UUID) -> Binding<Trip>? {
        guard trips.contains(where: { $0.id == id }) else { return nil }
        return Binding(
            get: { self.trips.first { $0.id == id } ?? Trip(destination: "") },
            set: { self.update($0) }
        )
    }

    var upcomingTrip: Trip? {
        trips.filter { !$0.isPast }.min { $0.startDate < $1.startDate } ?? trips.first
    }

    // MARK: - Persistentie

    private func load() {
        isLoading = true
        defer { isLoading = false }
        guard let data = try? Data(contentsOf: fileURL),
              let snapshot = try? JSONDecoder.packr.decode(Snapshot.self, from: data) else { return }
        apply(snapshot)
    }

    private func apply(_ snapshot: Snapshot) {
        trips = snapshot.trips
        customCategories = snapshot.customCategories
        templates = snapshot.templates
        interests = snapshot.interests
        completedChallenges = snapshot.completedChallenges
        iCloudSyncEnabled = snapshot.iCloudSyncEnabled ?? false
    }

    private func currentSnapshot() -> Snapshot {
        Snapshot(trips: trips, customCategories: customCategories, templates: templates,
                 interests: interests, completedChallenges: completedChallenges, iCloudSyncEnabled: iCloudSyncEnabled)
    }

    private func save() {
        guard !isLoading else { return }
        do {
            let data = try JSONEncoder.packr.encode(currentSnapshot())
            try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
        } catch {
            print("Packr: opslaan mislukt: \(error)")
        }
        updateWidget()
        if iCloudSyncEnabled { pushToCloud() }
    }

    private func updateWidget() {
        if let trip = upcomingTrip {
            WidgetSnapshot(destination: trip.destination, startDate: trip.startDate,
                           packed: trip.packedCount, total: trip.items.count).save()
        } else {
            WidgetSnapshot.clear()
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - iCloud (werkt pas met iCloud-capability bij publicatie; anders blijft alles lokaal)

    private let cloudKey = "packr.snapshot"

    private func pushToCloud() {
        guard let data = try? JSONEncoder.packr.encode(currentSnapshot()), data.count < 900_000 else { return }
        NSUbiquitousKeyValueStore.default.set(data, forKey: cloudKey)
        NSUbiquitousKeyValueStore.default.synchronize()
    }

    func pullFromCloud() {
        guard iCloudSyncEnabled,
              let data = NSUbiquitousKeyValueStore.default.data(forKey: cloudKey),
              let snapshot = try? JSONDecoder.packr.decode(Snapshot.self, from: data) else { return }
        isLoading = true
        apply(snapshot)
        isLoading = false
        save()
    }

    // MARK: - Delen via link (geen server nodig: de reis zit gecomprimeerd in de link)

    func shareURL(for trip: Trip) -> URL? {
        var copy = trip
        copy.suitcases = copy.suitcases.map { var s = $0; s.photoFiles = []; return s }
        guard let data = try? JSONEncoder.packr.encode(copy),
              let compressed = try? (data as NSData).compressed(using: .zlib) as Data else { return nil }
        let encoded = compressed.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return URL(string: "packr://import?d=\(encoded)")
    }

    func importTrip(from url: URL) -> Trip? {
        guard url.scheme == "packr",
              let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "d" })?.value else { return nil }
        var base64 = value.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while base64.count % 4 != 0 { base64 += "=" }
        guard let compressed = Data(base64Encoded: base64),
              let data = try? (compressed as NSData).decompressed(using: .zlib) as Data,
              var trip = try? JSONDecoder.packr.decode(Trip.self, from: data) else { return nil }
        trip.id = UUID()
        trip.items = trip.items.map { var i = $0; i.id = UUID(); i.isPacked = false; return i }
        return trip
    }
}

extension JSONEncoder {
    static let packr: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()
}

extension JSONDecoder {
    static let packr: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}

/// Foto's blijven uitsluitend op het apparaat (Application Support, niet in iCloud-backup).
enum PhotoStore {
    private static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Photos", isDirectory: true)
        if !FileManager.default.fileExists(atPath: base.path) {
            try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
            var url = base
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? url.setResourceValues(values)
        }
        return base
    }

    static func save(_ image: UIImage) -> String? {
        guard let data = image.jpegData(compressionQuality: 0.8) else { return nil }
        let name = UUID().uuidString + ".jpg"
        do {
            try data.write(to: directory.appendingPathComponent(name), options: [.atomic, .completeFileProtection])
            return name
        } catch { return nil }
    }

    static func load(_ name: String) -> UIImage? {
        UIImage(contentsOfFile: directory.appendingPathComponent(name).path)
    }

    static func delete(_ name: String) {
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
    }
}
