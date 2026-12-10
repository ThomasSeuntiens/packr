import UIKit

enum Haptics {
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func check(_ packed: Bool) {
        if packed { UIImpactFeedbackGenerator(style: .medium).impactOccurred() } else { UISelectionFeedbackGenerator().selectionChanged() }
    }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
}
