import UIKit
import Vision
import CoreML

/// Herkent een koffer op een foto met Apple Vision, volledig op het apparaat.
///
/// Wat het doet:
/// - **Koffer of niet**: `VNClassifyImageRequest` (Apple's ingebouwde beeldclassificatie).
/// - **Merk en model**: `VNRecognizeTextRequest` leest het logo/label (bv. "Samsonite", "Rimowa Essential")
///   en koppelt dat aan een ingebouwde catalogus met afmetingen en leeggewicht.
/// - **Open of dicht**: kledinglabels in de classificatie + vorm van het object (open koffers liggen plat en breed).
/// - **Grootte**: uit de catalogus als het model herkend is; anders via een persoon in beeld als referentie
///   (`VNDetectHumanRectanglesRequest`), anders via de verhouding. Altijd een schatting.
/// - Optioneel: voeg een eigen Create ML-model `SuitcaseClassifier.mlmodel` toe aan het project
///   (labels: open, closed, cabin, medium, large). Dan wordt dat automatisch gebruikt.
enum SuitcaseScanner {
    struct Output {
        var result: SuitcaseScanResult
        /// Genormaliseerde bounding box (Vision-coÃ¶rdinaten, oorsprong linksonder).
        var boundingBox: CGRect?
        var isSuitcase: Bool
    }

    struct CatalogModel {
        let brand: String
        let model: String
        let keywords: [String]
        let sizeClass: String
        let dimensions: String
        let liters: Int
        let emptyKg: Double
    }

    static let brands = ["Samsonite", "Rimowa", "American Tourister", "Delsey", "Travelpro", "Away", "Tumi", "Eastpak",
                         "Decent", "Princess Traveller", "Titan", "Victorinox", "Antler", "Horizn", "Monos", "Carlton", "Kipling", "Bric's"]

    static let catalog: [CatalogModel] = [
        .init(brand: "Rimowa", model: "Essential Cabin", keywords: ["essential", "cabin"], sizeClass: "Handbagage", dimensions: "55 Ã— 39 Ã— 23", liters: 36, emptyKg: 3.2),
        .init(brand: "Rimowa", model: "Original Check-In M", keywords: ["original"], sizeClass: "Middel", dimensions: "68 Ã— 46 Ã— 26", liters: 60, emptyKg: 5.4),
        .init(brand: "Rimowa", model: "Essential Check-In L", keywords: ["essential", "check-in", "large"], sizeClass: "Groot", dimensions: "79 Ã— 52 Ã— 28", liters: 86, emptyKg: 4.9),
        .init(brand: "Samsonite", model: "Proxis Spinner 55", keywords: ["proxis"], sizeClass: "Handbagage", dimensions: "55 Ã— 40 Ã— 20", liters: 38, emptyKg: 2.1),
        .init(brand: "Samsonite", model: "S'Cure Spinner 69", keywords: ["s'cure", "scure", "s cure"], sizeClass: "Middel", dimensions: "69 Ã— 50 Ã— 29", liters: 79, emptyKg: 4.2),
        .init(brand: "Samsonite", model: "C-Lite Spinner 75", keywords: ["c-lite", "clite", "c lite"], sizeClass: "Groot", dimensions: "75 Ã— 51 Ã— 31", liters: 94, emptyKg: 2.9),
        .init(brand: "American Tourister", model: "Soundbox 67", keywords: ["soundbox"], sizeClass: "Middel", dimensions: "67 Ã— 46.5 Ã— 29", liters: 81, emptyKg: 3.7),
        .init(brand: "Delsey", model: "Chatelet Air 2.0", keywords: ["chatelet", "chÃ¢telet"], sizeClass: "Middel", dimensions: "66 Ã— 46 Ã— 28", liters: 70, emptyKg: 4.4),
        .init(brand: "Away", model: "The Carry-On", keywords: ["carry-on", "carry on"], sizeClass: "Handbagage", dimensions: "55 Ã— 35 Ã— 23", liters: 39, emptyKg: 3.4),
        .init(brand: "Tumi", model: "19 Degree Short Trip", keywords: ["19 degree"], sizeClass: "Middel", dimensions: "66 Ã— 49 Ã— 28", liters: 70, emptyKg: 4.6),
    ]

    static let sizeDefaults: [String: (dims: String, liters: Int, kg: Double)] = [
        "Handbagage": ("55 Ã— 40 Ã— 20", 38, 2.8),
        "Middel": ("68 Ã— 46 Ã— 27", 70, 3.8),
        "Groot": ("77 Ã— 52 Ã— 30", 100, 4.6),
    ]

    private static let luggageWords = ["suitcase", "luggage", "baggage", "trolley", "bag", "backpack", "briefcase"]
    private static let contentWords = ["clothing", "shirt", "t_shirt", "jeans", "sweater", "textile", "shoes", "footwear",
                                       "sock", "dress", "jacket", "towel", "underwear", "fabric", "shorts", "hat"]

    static func analyze(_ image: UIImage) async -> Output {
        await Task.detached(priority: .userInitiated) { run(image) }.value
    }

    private static func run(_ image: UIImage) -> Output {
        guard let cgImage = image.cgImage else {
            return Output(result: fallback(sizeClass: "Middel", isOpen: false, confidence: 0), boundingBox: nil, isSuitcase: false)
        }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation)

        let classify = VNClassifyImageRequest()
        let text = VNRecognizeTextRequest()
        text.recognitionLevel = .accurate
        text.usesLanguageCorrection = false
        let saliency = VNGenerateObjectnessBasedSaliencyImageRequest()
        let humans = VNDetectHumanRectanglesRequest()
        humans.upperBodyOnly = false
        var requests: [VNRequest] = [classify, text, saliency, humans]

        let customRequest = customModelRequest()
        if let customRequest { requests.append(customRequest) }

        try? handler.perform(requests)

        // 1. Classificatie
        let labels = (classify.results ?? []).filter { $0.confidence > 0.1 }
        let luggageConfidence = labels.filter { l in luggageWords.contains { l.identifier.lowercased().contains($0) } }
            .map(\.confidence).max() ?? 0
        let contentLabels = labels.filter { l in contentWords.contains { l.identifier.lowercased().contains($0) } && l.confidence > 0.2 }

        // 2. Tekst â†’ merk/model
        let strings = (text.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        let joined = strings.joined(separator: " ").lowercased()
        let brand = brands.first { joined.contains($0.lowercased()) }
        let match = catalog.first { m in
            (brand == nil || m.brand == brand) && m.keywords.contains { joined.contains($0) }
        }

        // 3. Vorm van het hoofdobject
        let box = (saliency.results?.first?.salientObjects ?? []).max { $0.boundingBox.area < $1.boundingBox.area }?.boundingBox
        let pixelAspect = CGFloat(cgImage.width) / CGFloat(max(cgImage.height, 1))
        let imageAspect = orientation.isRotated ? 1 / pixelAspect : pixelAspect
        // Hoogte/breedte-verhouding van het object in echte beeldverhoudingen.
        let objectRatio: CGFloat = box.map { ($0.height / max($0.width, 0.01)) / imageAspect } ?? 1.4

        // 4. Open of dicht
        var custom: [String: Float] = [:]
        if let obs = customRequest?.results as? [VNClassificationObservation] {
            for o in obs { custom[o.identifier.lowercased()] = o.confidence }
        }
        let isOpen: Bool
        if let open = custom["open"], let closed = custom["closed"] {
            isOpen = open > closed
        } else {
            isOpen = !contentLabels.isEmpty || objectRatio < 0.85
        }

        // 5. Grootte
        var sizeClass: String
        if let match {
            sizeClass = match.sizeClass
        } else if let best = ["cabin": "Handbagage", "medium": "Middel", "large": "Groot"].max(by: { (custom[$0.key] ?? 0) < (custom[$1.key] ?? 0) }),
                  (custom[best.key] ?? 0) > 0.5 {
            sizeClass = best.value
        } else if let box, let person = (humans.results ?? []).max(by: { $0.boundingBox.height < $1.boundingBox.height }), !isOpen {
            // Persoon in beeld als liniaal (~170 cm).
            let personCm: CGFloat = 170
            let heightCm = box.height / max(person.boundingBox.height, 0.01) * personCm
            sizeClass = heightCm < 60 ? "Handbagage" : heightCm < 72 ? "Middel" : "Groot"
        } else {
            let frameFill = box.map { $0.width * $0.height } ?? 0.3
            sizeClass = isOpen ? (frameFill > 0.5 ? "Groot" : "Middel") : (objectRatio > 1.55 ? "Groot" : objectRatio > 1.35 ? "Middel" : "Handbagage")
        }

        var confidence = Double(max(luggageConfidence, match != nil ? 0.9 : 0))
        if match == nil { confidence *= 0.7 }

        var result = match.map {
            SuitcaseScanResult(brand: $0.brand, model: $0.model, sizeClass: $0.sizeClass, dimensionsCm: $0.dimensions,
                               volumeLiters: $0.liters, estimatedEmptyKg: $0.emptyKg, isOpen: isOpen, confidence: confidence)
        } ?? fallback(sizeClass: sizeClass, isOpen: isOpen, confidence: confidence)
        if result.brand == nil { result.brand = brand }
        result.detectedItems = contentLabels.prefix(5).map { translate($0.identifier) }

        let isSuitcase = luggageConfidence > 0.15 || brand != nil || (custom["open"] ?? 0) + (custom["closed"] ?? 0) > 0.6
        return Output(result: result, boundingBox: box, isSuitcase: isSuitcase)
    }

    private static func fallback(sizeClass: String, isOpen: Bool, confidence: Double) -> SuitcaseScanResult {
        let d = sizeDefaults[sizeClass] ?? sizeDefaults["Middel"]!
        return SuitcaseScanResult(brand: nil, model: nil, sizeClass: sizeClass, dimensionsCm: d.dims,
                                  volumeLiters: d.liters, estimatedEmptyKg: d.kg, isOpen: isOpen, confidence: confidence)
    }

    private static func customModelRequest() -> VNCoreMLRequest? {
        guard let url = Bundle.main.url(forResource: "SuitcaseClassifier", withExtension: "mlmodelc"),
              let model = try? MLModel(contentsOf: url),
              let vnModel = try? VNCoreMLModel(for: model) else { return nil }
        let request = VNCoreMLRequest(model: vnModel)
        request.imageCropAndScaleOption = .centerCrop
        return request
    }

    private static func translate(_ id: String) -> String {
        let map = ["clothing": "kleding", "shirt": "shirt", "jeans": "spijkerbroek", "sweater": "trui", "textile": "textiel",
                   "shoes": "schoenen", "footwear": "schoenen", "sock": "sokken", "dress": "jurk", "jacket": "jas",
                   "towel": "handdoek", "underwear": "ondergoed", "shorts": "korte broek", "hat": "hoed"]
        let key = id.lowercased()
        return map.first { key.contains($0.key) }?.value ?? key.replacingOccurrences(of: "_", with: " ")
    }
}

private extension CGRect {
    var area: CGFloat { width * height }
}

extension CGImagePropertyOrientation {
    init(_ o: UIImage.Orientation) {
        switch o {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }

    var isRotated: Bool { [.left, .right, .leftMirrored, .rightMirrored].contains(self) }
}
