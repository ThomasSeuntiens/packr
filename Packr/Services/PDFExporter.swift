import UIKit

/// Maakt een A4-PDF van de inpaklijst (Pro).
enum PDFExporter {
    @MainActor
    static func export(_ trip: Trip, categories: (String) -> PackCategory) -> URL? {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Packr-\(trip.destination.replacingOccurrences(of: "/", with: "-")).pdf")
        let orange = UIColor(red: 1, green: 0.45, blue: 0, alpha: 1)
        let titleAttrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 26, weight: .bold)]
        let headAttrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 14, weight: .semibold), .foregroundColor: orange]
        let bodyAttrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 12)]
        let subAttrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.gray]

        do {
            try renderer.writePDF(to: url) { ctx in
                var y: CGFloat = 0
                func newPage() { ctx.beginPage(); y = 48 }
                func ensure(_ h: CGFloat) { if y + h > page.height - 48 { newPage() } }
                newPage()
                (("Packr – " + trip.destination) as NSString).draw(at: CGPoint(x: 48, y: y), withAttributes: titleAttrs); y += 36
                let date = trip.startDate.formatted(date: .long, time: .omitted)
                ("\(date) · \(trip.days) dagen · \(trip.packedCount)/\(trip.items.count) ingepakt" as NSString)
                    .draw(at: CGPoint(x: 48, y: y), withAttributes: subAttrs); y += 28
                let grouped = Dictionary(grouping: trip.items, by: \.categoryID)
                for key in grouped.keys.sorted() {
                    ensure(40)
                    (categories(key).name.uppercased() as NSString).draw(at: CGPoint(x: 48, y: y), withAttributes: headAttrs); y += 22
                    for item in grouped[key] ?? [] {
                        ensure(20)
                        let box = CGRect(x: 48, y: y + 2, width: 11, height: 11)
                        let path = UIBezierPath(roundedRect: box, cornerRadius: 3)
                        UIColor.gray.setStroke(); path.stroke()
                        if item.isPacked { orange.setFill(); path.fill() }
                        let text = item.quantity > 1 ? "\(item.name) ×\(item.quantity)" : item.name
                        (text as NSString).draw(at: CGPoint(x: 68, y: y), withAttributes: bodyAttrs); y += 18
                    }
                    y += 8
                }
            }
            return url
        } catch { return nil }
    }
}
