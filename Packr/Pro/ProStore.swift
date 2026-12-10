import Foundation
import StoreKit

/// Packr Pro: eenmalige aankoop (non-consumable) via StoreKit 2.
/// Het product-ID moet in App Store Connect identiek worden aangemaakt (prijsniveau €5,99).
@MainActor
final class ProStore: ObservableObject {
    static let productID = "nl.packr.app.pro"

    @Published private(set) var isPro = false
    @Published private(set) var product: Product?
    @Published var isPurchasing = false
    @Published var errorMessage: String?

    private var updates: Task<Void, Never>?

    init() {
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    await self?.refreshEntitlements()
                }
            }
        }
        Task { await load() }
    }

    var displayPrice: String { product?.displayPrice ?? "€ 5,99" }

    func load() async {
        do {
            product = try await Product.products(for: [Self.productID]).first
        } catch {
            errorMessage = "Kon de App Store niet bereiken."
        }
        await refreshEntitlements()
    }

    func refreshEntitlements() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, t.productID == Self.productID, t.revocationDate == nil { owned = true }
        }
        isPro = owned
        UserDefaults(suiteName: WidgetSnapshot.appGroup)?.set(owned, forKey: "isPro")
    }

    func purchase() async {
        guard let product else { errorMessage = "Product niet beschikbaar."; return }
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    await refreshEntitlements()
                } else {
                    errorMessage = "Aankoop kon niet worden geverifieerd."
                }
            case .pending: errorMessage = "Aankoop wacht op goedkeuring."
            case .userCancelled: break
            @unknown default: break
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func restore() async {
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            if !isPro { errorMessage = "Geen eerdere aankoop gevonden." }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

enum ProFeature: String, CaseIterable, Identifiable {
    case pdf, suitcases, categories, reminders, templates, share, widget, themes, photos, trips
    var id: String { rawValue }
    var title: String {
        switch self {
        case .pdf: "PDF-export"; case .suitcases: "Meerdere koffers"; case .categories: "Eigen categorieën"
        case .reminders: "Herinneringen"; case .templates: "Sjablonen"; case .share: "Deellink"
        case .widget: "Widget"; case .themes: "Thema's"; case .photos: "Meerdere foto's"; case .trips: "Onbeperkt reizen"
        }
    }
    var subtitle: String {
        switch self {
        case .pdf: "Print of deel je lijst"; case .suitcases: "Verdeel over koffers"; case .categories: "Jouw indeling"
        case .reminders: "Nooit te laat inpakken"; case .templates: "Hergebruik lijsten"; case .share: "Pak samen in"
        case .widget: "Voortgang op je beginscherm"; case .themes: "Kies je sfeer"; case .photos: "Meer koffer-foto's"
        case .trips: "Sla alle reizen op"
        }
    }
    var symbol: String {
        switch self {
        case .pdf: "doc.richtext.fill"; case .suitcases: "suitcase.rolling.fill"; case .categories: "square.grid.2x2.fill"
        case .reminders: "bell.badge.fill"; case .templates: "doc.on.doc.fill"; case .share: "link"
        case .widget: "rectangle.3.group.fill"; case .themes: "paintbrush.fill"; case .photos: "photo.stack.fill"
        case .trips: "airplane"
        }
    }
}
