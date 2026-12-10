import Foundation

/// Genereert een inpaklijst op basis van dagen, weer en activiteiten.
enum PackingGenerator {
    /// Kledingformules: schaalt met het aantal dagen, met een plafond (je kunt wassen).
    static func clothing(days: Int, weather: Weather) -> [PackItem] {
        let d = max(days, 1)
        var list: [(String, Int, Int)] = [
            ("Ondergoed", min(d + 1, 10), 60),
            ("Sokken", min(d + 1, 10), 50),
            ("T-shirts", min(d, 7), 180),
            ("Broeken", max(1, min(d / 3 + 1, 4)), 450),
            ("Pyjama", 1, 250),
            ("Schoenen extra paar", d > 4 ? 1 : 0, 800),
        ]
        switch weather {
        case .warm:
            list += [("Korte broeken", max(1, min(d / 2, 4)), 200), ("Zonnebril", 1, 40), ("Petje", 1, 80), ("Slippers", 1, 250)]
        case .mild:
            list += [("Trui of vest", 1, 450), ("Lichte jas", 1, 600)]
        case .cold:
            list += [("Warme jas", 1, 1400), ("Truien", max(1, min(d / 2, 3)), 500), ("Muts", 1, 80), ("Handschoenen", 1, 100), ("Thermokleding", 2, 200)]
        case .rain:
            list += [("Regenjas", 1, 500), ("Paraplu", 1, 350), ("Waterdichte schoenen", 1, 900), ("Trui of vest", 1, 450)]
        }
        return list.filter { $0.1 > 0 }.map {
            PackItem(name: $0.0, quantity: $0.1, categoryID: PackCategory.clothing.id, weightGrams: $0.2)
        }
    }

    static func essentials(flying: Bool) -> [PackItem] {
        var items: [PackItem] = [
            .init(name: "Paspoort of ID", categoryID: "documents", isStarred: true, weightGrams: 40),
            .init(name: "Bankpas en wat contant", categoryID: "documents", isStarred: true, weightGrams: 20),
            .init(name: "Reisverzekering", categoryID: "documents", weightGrams: 0),
            .init(name: "Telefoon + oplader", categoryID: "electronics", isStarred: true, weightGrams: 120),
            .init(name: "Powerbank", categoryID: "electronics", weightGrams: 250),
            .init(name: "Wereldstekker", categoryID: "electronics", weightGrams: 100),
            .init(name: "Koptelefoon", categoryID: "electronics", weightGrams: 250),
            .init(name: "Tandenborstel + tandpasta", categoryID: "toiletries", weightGrams: 120),
            .init(name: "Deodorant", categoryID: "toiletries", weightGrams: 150),
            .init(name: "Shampoo (reisformaat)", categoryID: "toiletries", weightGrams: 120),
            .init(name: "Medicijnen", categoryID: "health", isStarred: true, weightGrams: 100),
            .init(name: "Pleisters", categoryID: "health", weightGrams: 30),
            .init(name: "Sleutels", categoryID: "other", weightGrams: 60),
        ]
        if flying {
            items += [.init(name: "Instapkaart", categoryID: "documents", weightGrams: 0),
                      .init(name: "Liquids-zakje (100 ml)", categoryID: "toiletries", weightGrams: 20),
                      .init(name: "Nekkussen", categoryID: "other", weightGrams: 300)]
        }
        return items
    }

    static func weatherItems(_ weather: Weather) -> [PackItem] {
        switch weather {
        case .warm: [.init(name: "Zonnebrand SPF 30+", categoryID: "toiletries", weightGrams: 200),
                     .init(name: "Aftersun", categoryID: "toiletries", weightGrams: 200),
                     .init(name: "Waterfles", categoryID: "other", weightGrams: 150)]
        case .mild: [.init(name: "Zonnebrand SPF 30", categoryID: "toiletries", weightGrams: 200)]
        case .cold: [.init(name: "Lippenbalsem", categoryID: "toiletries", weightGrams: 10),
                     .init(name: "Handcrème", categoryID: "toiletries", weightGrams: 60)]
        case .rain: [.init(name: "Waterdichte hoes telefoon", categoryID: "electronics", weightGrams: 30)]
        }
    }

    static func activityItems(_ activity: Activity) -> [PackItem] {
        let c = PackCategory.activity.id
        switch activity {
        case .beach: return [.init(name: "Zwemkleding", quantity: 2, categoryID: c, weightGrams: 150),
                             .init(name: "Strandlaken", categoryID: c, weightGrams: 500)]
        case .hiking: return [.init(name: "Wandelschoenen", categoryID: c, weightGrams: 1100),
                              .init(name: "Dagrugzak", categoryID: c, weightGrams: 600),
                              .init(name: "Blarenpleisters", categoryID: "health", weightGrams: 20)]
        case .business: return [.init(name: "Pak of colbert", categoryID: c, weightGrams: 1200),
                                .init(name: "Laptop + oplader", categoryID: "electronics", weightGrams: 1800),
                                .init(name: "Nette schoenen", categoryID: c, weightGrams: 900)]
        case .sport: return [.init(name: "Sportkleding", quantity: 2, categoryID: c, weightGrams: 250),
                             .init(name: "Sportschoenen", categoryID: c, weightGrams: 700)]
        case .cityTrip: return [.init(name: "Comfortabele wandelschoenen", categoryID: c, weightGrams: 800),
                                .init(name: "Klein tasje", categoryID: c, weightGrams: 200)]
        case .nightlife: return [.init(name: "Outfit voor de avond", categoryID: c, weightGrams: 500),
                                 .init(name: "Oordopjes", categoryID: "health", weightGrams: 5)]
        case .photography: return [.init(name: "Camera", categoryID: "electronics", weightGrams: 700),
                                   .init(name: "Extra accu's + geheugenkaart", categoryID: "electronics", weightGrams: 120)]
        case .ski: return [.init(name: "Skikleding", categoryID: c, weightGrams: 2000),
                           .init(name: "Skibril", categoryID: c, weightGrams: 200),
                           .init(name: "Skisokken", quantity: 3, categoryID: c, weightGrams: 80)]
        }
    }

    static func generate(for trip: Trip) -> [PackItem] {
        var items = essentials(flying: trip.flying) + clothing(days: trip.days, weather: trip.weather) + weatherItems(trip.weather)
        for activity in trip.activities.sorted(by: { $0.rawValue < $1.rawValue }) { items += activityItems(activity) }
        if let city = Destinations.find(trip.destination) {
            items += city.extraItems.map { PackItem(name: $0, categoryID: PackCategory.other.id, weightGrams: 100) }
        }
        var seen = Set<String>()
        return items.filter { seen.insert($0.name.lowercased()).inserted }
    }

    /// Schat gewicht van een zelf toegevoegd item op naam (grof).
    static func guessWeight(for name: String) -> Int {
        let n = name.lowercased()
        let table: [(String, Int)] = [("laptop", 1800), ("jas", 1000), ("schoen", 800), ("boek", 350), ("camera", 700),
                                      ("trui", 450), ("broek", 450), ("shirt", 180), ("sok", 50), ("paspoort", 40),
                                      ("oplader", 120), ("handdoek", 500), ("fles", 300), ("föhn", 600), ("tablet", 500)]
        return table.first { n.contains($0.0) }?.1 ?? 150
    }
}

/// Lokale aanbevelingen: welke items gebruikers bij eerdere reizen vaak pas laat (of niet) afvinkten.
enum ForgottenAdvisor {
    static func recommendations(from trips: [Trip], for current: Trip, limit: Int = 5) -> [String] {
        let currentNames = Set(current.items.map { $0.name.lowercased() })
        var score: [String: Int] = [:]
        var display: [String: String] = [:]
        for trip in trips where trip.id != current.id {
            for item in trip.items {
                let key = item.name.lowercased()
                guard !currentNames.contains(key) else { continue }
                score[key, default: 0] += item.isPacked ? 1 : 2
                display[key] = item.name
            }
        }
        return score.sorted { $0.value > $1.value }.prefix(limit).compactMap { display[$0.key] }
    }
}
