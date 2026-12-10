import Foundation

/// Gedeelde gegevens tussen app en widget via de App Group.
struct WidgetSnapshot: Codable {
    var destination: String
    var startDate: Date
    var packed: Int
    var total: Int

    var progress: Double { total == 0 ? 0 : Double(packed) / Double(total) }

    static let appGroup = "group.nl.packr.shared"
    static let key = "widgetSnapshot"

    static func load() -> WidgetSnapshot? {
        guard let data = UserDefaults(suiteName: appGroup)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults(suiteName: Self.appGroup)?.set(data, forKey: Self.key)
    }

    static func clear() {
        UserDefaults(suiteName: appGroup)?.removeObject(forKey: key)
    }
}
