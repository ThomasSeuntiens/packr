import Foundation
import CoreLocation

struct DestinationTip: Identifiable, Hashable {
    let id = UUID()
    let interest: Interest
    let title: String
    let body: String
    let symbol: String
}

/// Ingebouwde richtwaarden voor populaire steden. Geen live data.
struct CityInfo {
    let name: String
    let aliases: [String]
    let country: String
    let latitude: Double
    let longitude: Double
    /// Gemiddelde dagkosten (verblijf, eten, OV) in euro, middenklasse.
    let dailyBudget: Double
    let extraItems: [String]
    let tips: [DestinationTip]

    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }
}

enum Destinations {
    static func find(_ query: String) -> CityInfo? {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return nil }
        return all.first { $0.name.lowercased() == q || $0.aliases.contains(q) }
            ?? all.first { $0.name.lowercased().hasPrefix(q) }
    }

    static func tips(for destination: String, interests: Set<Interest>) -> [DestinationTip] {
        let source = find(destination)?.tips ?? generic
        let filtered = source.filter { interests.isEmpty || interests.contains($0.interest) }
        return filtered.isEmpty ? source : filtered
    }

    // MARK: - Budget

    struct BudgetLine: Identifiable { let title: String; let amount: Int; var id: String { title } }
    struct Budget { let low: Int; let high: Int; let breakdown: [BudgetLine] }

    static func budget(for trip: Trip) -> Budget {
        let city = find(trip.destination)
        let daily = city?.dailyBudget ?? 120
        let stay = daily * Double(trip.days)
        let activities = Double(trip.activities.count) * 25 * Double(max(1, trip.days / 2))
        var travel = 0.0
        if let city {
            let home = CLLocation(latitude: 52.37, longitude: 4.90) // vertrek vanaf Amsterdam
            let km = home.distance(from: CLLocation(latitude: city.latitude, longitude: city.longitude)) / 1000
            travel = trip.flying ? max(80, km * 0.09) : max(30, km * 0.12)
        } else {
            travel = trip.flying ? 250 : 80
        }
        let total = stay + activities + travel
        return Budget(low: Int((total * 0.8).rounded()), high: Int((total * 1.25).rounded()),
                      breakdown: [BudgetLine(title: "Verblijf & eten", amount: Int(stay)),
                                 BudgetLine(title: "Activiteiten", amount: Int(activities)),
                                 BudgetLine(title: "Reizen", amount: Int(travel))])
    }

    // MARK: - Data

    private static func t(_ i: Interest, _ title: String, _ body: String) -> DestinationTip {
        DestinationTip(interest: i, title: title, body: body, symbol: i.symbol)
    }

    static let generic: [DestinationTip] = [
        t(.food, "Eet waar de locals eten", "Loop een straat verder dan de toeristische hotspots; neem een herbruikbaar bestekje mee."),
        t(.art, "Check gratis museumdagen", "Veel musea zijn één avond per week gratis. Een kleine tas mag vaak wel mee naar binnen."),
        t(.walking, "Goede schoenen > mooie schoenen", "Pak ingelopen schoenen in en blarenpleisters voor de eerste dagen."),
        t(.nightlife, "Plan je terugweg", "Check vooraf het nachtvervoer en neem een oplaadkabel mee in je jaszak."),
        t(.photography, "Gouden uur", "Sta één ochtend vroeg op; neem een extra accu mee want kou en hitte vreten stroom."),
    ]

    static let all: [CityInfo] = [
        CityInfo(name: "Lissabon", aliases: ["lisbon", "lisboa"], country: "Portugal", latitude: 38.72, longitude: -9.14, dailyBudget: 115,
                 extraItems: ["Lichte jas voor de avond"],
                 tips: [t(.walking, "Neem een jas mee voor de avond", "Overdag warm, maar de wind vanaf de Taag koelt 's avonds snel af."),
                        t(.food, "Pastel de nata bij Manteigaria", "De beroemdste custardtaartjes; vers uit de oven, met kaneel."),
                        t(.photography, "De beste uitzichten in Alfama", "Miradouro de Santa Luzia bij zonsopkomst, zonder drukte."),
                        t(.art, "MAAT en Azulejo-museum", "Moderne architectuur aan de rivier en eeuwen aan tegelkunst."),
                        t(.nightlife, "Bairro Alto", "Drankjes op straat in steile steegjes; draag schoenen met grip.")]),
        CityInfo(name: "Tokio", aliases: ["tokyo"], country: "Japan", latitude: 35.68, longitude: 139.69, dailyBudget: 160,
                 extraItems: ["Muntportemonnee", "Sokken zonder gaten (schoenen uit!)"],
                 tips: [t(.food, "Ramen bij een ticketautomaat", "Betaal vooraf met contant geld; neem muntjes mee."),
                        t(.walking, "Yanaka en Shimokitazawa", "Oude straatjes en vintage winkels, ideaal te voet."),
                        t(.art, "teamLab Planets", "Boek vooraf; je loopt blootsvoets door water, dus neem een korte broek mee."),
                        t(.nightlife, "Golden Gai", "Piepkleine bars; sommige rekenen een zitkosten-toeslag."),
                        t(.photography, "Shibuya Sky bij zonsondergang", "Statieven zijn niet toegestaan; neem een kleine gripstand mee.")]),
        CityInfo(name: "Lima", aliases: [], country: "Peru", latitude: -12.05, longitude: -77.04, dailyBudget: 85,
                 extraItems: ["Laagjes kleding (garúa-mist)"],
                 tips: [t(.food, "Ceviche voor de lunch", "Ceviche eet je in Lima traditioneel alleen overdag."),
                        t(.walking, "Malecón van Miraflores", "Wandel langs de kliffen; neem een windjack mee."),
                        t(.art, "Museo Larco", "Pre-Columbiaanse kunst in een prachtige tuin."),
                        t(.nightlife, "Barranco", "Bohemienwijk met livemuziek en bars."),
                        t(.photography, "Puente de los Suspiros", "Kleurrijke muurschilderingen in Barranco.")]),
        CityInfo(name: "Parijs", aliases: ["paris"], country: "Frankrijk", latitude: 48.86, longitude: 2.35, dailyBudget: 170,
                 extraItems: ["Paraplu"],
                 tips: [t(.food, "Boulangerie-ontbijt", "Croissant en café aan de toog is goedkoper dan op het terras."),
                        t(.art, "Musée d'Orsay op donderdagavond", "Langer open en rustiger dan overdag."),
                        t(.walking, "Canal Saint-Martin", "Wandel van République naar La Villette."),
                        t(.nightlife, "Oberkampf", "Levendige bars; neem een laagje mee voor laat."),
                        t(.photography, "Trocadéro bij zonsopkomst", "Eiffeltoren zonder massa's.")]),
        CityInfo(name: "Barcelona", aliases: [], country: "Spanje", latitude: 41.39, longitude: 2.17, dailyBudget: 140,
                 extraItems: ["Anti-zakkenrollerstasje"],
                 tips: [t(.food, "Tapas in El Born", "Vermouth op zondagmiddag is een lokale traditie."),
                        t(.art, "Sagrada Família", "Boek een tijdslot online; schouders bedekken."),
                        t(.walking, "Bunkers del Carmel", "Steile klim, beloond met uitzicht. Neem water mee."),
                        t(.nightlife, "Laat beginnen", "Clubs lopen pas na 01:00 vol."),
                        t(.photography, "Park Güell vroeg", "Eerste tijdslot voor zacht licht.")]),
        CityInfo(name: "Rome", aliases: ["roma"], country: "Italië", latitude: 41.90, longitude: 12.50, dailyBudget: 145,
                 extraItems: ["Sjaal voor kerken", "Navulbare waterfles"],
                 tips: [t(.food, "Supplì en pizza al taglio", "Goedkope lunch; vul je fles bij de nasoni-fonteinen."),
                        t(.art, "Galleria Borghese", "Alleen met reservering, maximaal 2 uur."),
                        t(.walking, "Trastevere naar Gianicolo", "Wandel omhoog voor uitzicht over de stad."),
                        t(.nightlife, "Aperitivo in Monti", "Drankje met hapjes rond 19:00."),
                        t(.photography, "Trevi om 7 uur", "Voor de drukte uit.")]),
        CityInfo(name: "Londen", aliases: ["london"], country: "Verenigd Koninkrijk", latitude: 51.51, longitude: -0.13, dailyBudget: 190,
                 extraItems: ["UK-stekker (type G)", "Paraplu"],
                 tips: [t(.food, "Borough Market", "Ga doordeweeks voor minder drukte."),
                        t(.art, "Gratis musea", "Tate Modern en British Museum zijn gratis."),
                        t(.walking, "South Bank", "Van Westminster naar Tower Bridge langs de Theems."),
                        t(.nightlife, "Shoreditch", "Bars en clubs; contactloos betalen werkt overal."),
                        t(.photography, "Sky Garden", "Gratis, maar boek vooraf.")]),
        CityInfo(name: "New York", aliases: ["nyc", "new york city"], country: "Verenigde Staten", latitude: 40.71, longitude: -74.01, dailyBudget: 230,
                 extraItems: ["US-stekker (type A/B)", "ESTA-bevestiging"],
                 tips: [t(.food, "Dollar slice en bagels", "Fooi van 18-20% in restaurants is normaal."),
                        t(.art, "The Met", "Prijs naar keuze voor inwoners van NY; anders vast tarief."),
                        t(.walking, "High Line", "Verhoogd park over een oud spoor."),
                        t(.nightlife, "Rooftop bars", "Neem een ID mee; je wordt overal gecontroleerd."),
                        t(.photography, "Brooklyn Bridge bij zonsopkomst", "Lege brug en zacht licht.")]),
        CityInfo(name: "Kopenhagen", aliases: ["copenhagen", "københavn"], country: "Denemarken", latitude: 55.68, longitude: 12.57, dailyBudget: 185,
                 extraItems: ["Windjack"],
                 tips: [t(.food, "Smørrebrød", "Open sandwiches; lunch is betaalbaarder dan diner."),
                        t(.art, "Louisiana Museum", "Aan zee, een treinritje noord."),
                        t(.walking, "Huur een fiets", "De stad is perfect te fietsen; neem een regenjas mee."),
                        t(.nightlife, "Kødbyen", "Oud slachthuisterrein vol bars."),
                        t(.photography, "Nyhavn vroeg", "Kleurrijke gevels zonder mensen.")]),
        CityInfo(name: "Bangkok", aliases: [], country: "Thailand", latitude: 13.76, longitude: 100.50, dailyBudget: 70,
                 extraItems: ["Muggenspray", "Lange broek voor tempels"],
                 tips: [t(.food, "Streetfood in Chinatown", "Yaowarat Road 's avonds; kies kraampjes met lokale rijen."),
                        t(.art, "Wat Pho", "Knieën en schouders bedekken."),
                        t(.walking, "Langs de rivier", "Neem de ferry in plaats van een taxi."),
                        t(.nightlife, "Rooftops in Sathorn", "Dresscode: geen slippers."),
                        t(.photography, "Wat Arun bij zonsondergang", "Fotografeer vanaf de overkant.")]),
        CityInfo(name: "Reykjavik", aliases: ["reykjavík"], country: "IJsland", latitude: 64.15, longitude: -21.94, dailyBudget: 220,
                 extraItems: ["Zwemkleding (hot pots)", "Waterdichte jas", "Slaapmasker"],
                 tips: [t(.food, "Hotdog bij Bæjarins Beztu", "Goedkoopste maaltijd van IJsland."),
                        t(.art, "Harpa", "Concertgebouw met prachtige glasgevel."),
                        t(.walking, "Laagjes, altijd", "Het weer verandert elk uur."),
                        t(.nightlife, "Runtur", "Kroegentocht in het weekend; bier is duur."),
                        t(.photography, "Noorderlicht", "Neem een statief en extra accu's mee.")]),
        CityInfo(name: "Marrakech", aliases: ["marrakesh"], country: "Marokko", latitude: 31.63, longitude: -8.00, dailyBudget: 80,
                 extraItems: ["Sjaal", "Contant geld"],
                 tips: [t(.food, "Jemaa el-Fnaa 's avonds", "Spreek vooraf een prijs af."),
                        t(.art, "Jardin Majorelle", "Kom vroeg; tickets online."),
                        t(.walking, "Medina", "Download een offline kaart; je verdwaalt gegarandeerd."),
                        t(.nightlife, "Rooftop-terrassen", "Thee bij zonsondergang boven de medina."),
                        t(.photography, "Le Jardin Secret", "Mooi licht en minder druk.")]),
    ]
}
