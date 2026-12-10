import Foundation
import UserNotifications

enum ReminderService {
    static func schedule(for trip: Trip, at date: Date) async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) == true else { return false }
        center.removePendingNotificationRequests(withIdentifiers: [trip.id.uuidString])
        let content = UNMutableNotificationContent()
        content.title = "Tijd om in te pakken"
        let remaining = trip.items.count - trip.packedCount
        content.body = "\(trip.destination): nog \(remaining) items te gaan."
        content.sound = .default
        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let request = UNNotificationRequest(identifier: trip.id.uuidString, content: content,
                                            trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
        do { try await center.add(request); return true } catch { return false }
    }

    static func cancel(for trip: Trip) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [trip.id.uuidString])
    }
}
