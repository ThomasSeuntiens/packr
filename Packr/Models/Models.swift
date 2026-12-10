import Foundation
import CoreLocation

enum Weather: String, Codable, CaseIterable, Identifiable {
    case warm, mild, cold, rain
    var id: String { rawValue }
    var title: String {
        switch self { case .warm: "Warm"; case .mild: "Zonnig"; case .cold: "Koud"; case .rain: "Nat" }
    }
    var symbol: String {
        switch self { case .warm: "sun.max.fill"; case .mild: "cloud.sun.fill"; case .cold: "snowflake"; case .rain: "cloud.rain.fill" }
    }
}

enum Activity: String, Codable, CaseIterable, Identifiable {
    case beach, hiking, business, sport, cityTrip, nightlife, photography, ski
    var id: String { rawValue }
    var title: String {
        switch self {
        case .beach: "Strand"; case .hiking: "Wandelen"; case .business: "Zakelijk"; case .sport: "Sport"
        case .cityTrip: "Citytrip"; case .nightlife: "Uitgaan"; case .photography: "Fotografie"; case .ski: "Skiën"
        }
    }
    var symbol: String {
        switch self {
        case .beach: "beach.umbrella.fill"; case .hiking: "figure.hiking"; case .business: "briefcase.fill"
        case .sport: "figure.run"; case .cityTrip: "building.2.fill"; case .nightlife: "moon.stars.fill"
        case .photography: "camera.fill"; case .ski: "figure.skiing.downhill"
        }
    }
}

/// Interesses die de gebruiker zelf kiest voor tips.
enum Interest: String, Codable, CaseIterable, Identifiable {
    case food, art, walking, nightlife, photography
    var id: String { rawValue }
    var title: String {
        switch self { case .food: "Eten"; case .art: "Kunst"; case .walking: "Wandelen"; case .nightlife: "Nachtleven"; case .photography: "Fotografie" }
    }
    var symbol: String {
        switch self { case .food: "fork.knife"; case .art: "paintpalette.fill"; case .walking: "figure.walk"; case .nightlife: "moon.stars.fill"; case .photography: "camera.fill" }
    }
}

struct PackCategory: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var symbol: String
    var isCustom: Bool = false

    static let documents = PackCategory(id: "documents", name: "Documenten", symbol: "doc.text.fill")
    static let clothing = PackCategory(id: "clothing", name: "Kleding", symbol: "tshirt.fill")
    static let toiletries = PackCategory(id: "toiletries", name: "Toilettas", symbol: "drop.fill")
    static let electronics = PackCategory(id: "electronics", name: "Elektronica", symbol: "bolt.fill")
    static let health = PackCategory(id: "health", name: "Gezondheid", symbol: "cross.case.fill")
    static let activity = PackCategory(id: "activity", name: "Activiteiten", symbol: "figure.hiking")
    static let other = PackCategory(id: "other", name: "Overig", symbol: "shippingbox.fill")

    static let builtIn: [PackCategory] = [.documents, .clothing, .toiletries, .electronics, .health, .activity, .other]
}

struct PackItem: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var quantity: Int = 1
    var categoryID: String
    var isPacked: Bool = false
    var isStarred: Bool = false
    var weightGrams: Int = 0
    var suitcaseID: UUID? = nil
}

struct Suitcase: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String = "Koffer"
    var limitKg: Double = 23
    var emptyWeightKg: Double = 3.5
    var manualWeightKg: Double? = nil
    var photoFiles: [String] = []
    var scan: SuitcaseScanResult? = nil
}

struct SuitcaseScanResult: Codable, Hashable {
    var brand: String?
    var model: String?
    var sizeClass: String          // "Handbagage", "Middel", "Groot"
    var dimensionsCm: String       // bv. "55 × 40 × 20"
    var volumeLiters: Int
    var estimatedEmptyKg: Double
    var isOpen: Bool
    var confidence: Double
    var detectedItems: [String] = []
}

struct Trip: Codable, Hashable, Identifiable {
    var id = UUID()
    var destination: String
    var country: String = ""
    var latitude: Double? = nil
    var longitude: Double? = nil
    var startDate: Date = .now
    var days: Int = 7
    var weather: Weather = .mild
    var activities: Set<Activity> = []
    var flying: Bool = true
    var items: [PackItem] = []
    var suitcases: [Suitcase] = [Suitcase()]
    var packSeconds: Int = 0
    var createdAt: Date = .now
    var reminderDate: Date? = nil
    var forgetCheckDone: Bool = false

    var endDate: Date { Calendar.current.date(byAdding: .day, value: max(days - 1, 0), to: startDate) ?? startDate }
    var progress: Double { items.isEmpty ? 0 : Double(items.filter(\.isPacked).count) / Double(items.count) }
    var packedCount: Int { items.filter(\.isPacked).count }
    var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
    var isPast: Bool { endDate < Calendar.current.startOfDay(for: .now) }

    func estimatedWeightKg(for suitcase: Suitcase) -> Double {
        if let manual = suitcase.manualWeightKg { return manual }
        // Items zonder koffer tellen mee bij de eerste koffer.
        let isFirst = suitcase.id == suitcases.first?.id
        let grams = items.filter { $0.isPacked && ($0.suitcaseID == suitcase.id || ($0.suitcaseID == nil && isFirst)) }
            .reduce(0) { $0 + $1.weightGrams * $1.quantity }
        return suitcase.emptyWeightKg + Double(grams) / 1000
    }
}

struct TripTemplate: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var items: [PackItem]
}
