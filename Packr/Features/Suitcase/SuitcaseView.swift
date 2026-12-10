import SwiftUI
import PhotosUI

struct SuitcaseTab: View {
    @EnvironmentObject private var store: TripStore
    @EnvironmentObject private var router: AppRouter
    @State private var showNewTrip = false

    var body: some View {
        PackrScreen(title: "Koffer") {
            if let id = router.selectedTripID, let trip = store.binding(for: id) {
                SuitcaseView(trip: trip)
            } else {
                EmptyStateView(symbol: "suitcase.rolling", title: "Geen reis gekozen",
                               message: "Maak een reis om je koffer te wegen en te scannen.") { showNewTrip = true }
                    .frame(maxHeight: .infinity)
            }
        }
        .sheet(isPresented: $showNewTrip) { NewTripView() }
    }
}

struct SuitcaseView: View {
    @Binding var trip: Trip
    @EnvironmentObject private var pro: ProStore
    @EnvironmentObject private var challenges: ChallengeEngine
    @EnvironmentObject private var store: TripStore

    @State private var selectedIndex = 0
    @State private var showCamera = false
    @State private var photoItem: PhotosPickerItem?
    @State private var showPhotoPicker = false
    @State private var isScanning = false
    @State private var scanOutput: SuitcaseScanner.Output?
    @State private var scanImage: UIImage?
    @State private var proRequest: ProFeature?
    @State private var showScanResult = false

    private var index: Int { min(selectedIndex, max(trip.suitcases.count - 1, 0)) }
    private var suitcase: Suitcase { trip.suitcases.indices.contains(index) ? trip.suitcases[index] : Suitcase() }
    private var weight: Double { trip.estimatedWeightKg(for: suitcase) }
    private var ratio: Double { weight / max(suitcase.limitKg, 1) }
    private var barColor: Color { ratio > 1 ? Packr.danger : Packr.orange }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack { TripPicker(); Spacer() }
                if trip.suitcases.count > 1 || pro.isPro { suitcasePicker }
                photoCard
                weightCard
                remainingCard
                Button { showCamera = true } label: { Label("Scan je koffer", systemImage: "camera.viewfinder") }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))
                Button { addPhotoFromLibrary() } label: { Label("Kies foto uit bibliotheek", systemImage: "photo.on.rectangle") }
                    .font(.subheadline.weight(.semibold))
                Text("Gewicht en afmetingen zijn een schatting. Weeg je koffer voor vertrek altijd even na.")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .padding(16)
        }
        .sheet(isPresented: $showCamera) {
            CameraPicker { image in Task { await scan(image) } }.ignoresSafeArea()
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) { await scan(image) }
                photoItem = nil
            }
        }
        .sheet(isPresented: $showScanResult) {
            if let scanOutput {
                ScanResultView(output: scanOutput, image: scanImage) { apply(scanOutput.result) }
            }
        }
        .proGate($proRequest)
        .onAppear { if trip.suitcases.isEmpty { trip.suitcases = [Suitcase()] } }
    }

    private var suitcasePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(trip.suitcases.enumerated()), id: \.element.id) { i, s in
                    Chip(title: s.name, systemImage: "suitcase.fill", selected: i == index) { selectedIndex = i }
                }
                Chip(title: "Koffer", systemImage: "plus", selected: false) {
                    guard pro.isPro else { proRequest = .suitcases; return }
                    trip.suitcases.append(Suitcase(name: "Koffer \(trip.suitcases.count + 1)"))
                    selectedIndex = trip.suitcases.count - 1
                }
            }
        }
    }

    private var photoCard: some View {
        ZStack(alignment: .bottom) {
            Group {
                if let file = suitcase.photoFiles.last, let image = PhotoStore.load(file) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    ZStack {
                        Color.black.opacity(0.4)
                        Image(systemName: "suitcase.rolling.fill").font(.system(size: 80)).foregroundStyle(.white.opacity(0.25))
                    }
                }
            }
            .frame(height: 260)
            .frame(maxWidth: .infinity)
            .clipped()
            .overlay { ScanCorners().stroke(Packr.orange, style: StrokeStyle(lineWidth: 4, lineCap: .round)).padding(28) }
            .overlay { if isScanning { ProgressView("Koffer scannen…").tint(.white).foregroundStyle(.white).padding().background(.ultraThinMaterial, in: Capsule()) } }

            if let scan = suitcase.scan {
                Label("\(scan.brand ?? "Koffer") herkend · \(String(format: "%.1f", weight)) kg geschat", systemImage: "checkmark.circle.fill")
                    .font(.footnote.bold()).foregroundStyle(.white)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(Capsule().fill(.black.opacity(0.55)))
                    .padding(12)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Packr.corner, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if suitcase.photoFiles.count > 1 {
                Text("\(suitcase.photoFiles.count) foto's").font(.caption.bold()).padding(8)
                    .background(Capsule().fill(.ultraThinMaterial)).padding(12)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(suitcase.scan.map { "Foto van koffer, \($0.sizeClass), \($0.isOpen ? "open" : "dicht")" } ?? "Nog geen foto van je koffer")
    }

    private var weightCard: some View {
        VStack(spacing: 0) {
            row(symbol: "scalemass.fill", title: "Gewicht") {
                Stepper(value: Binding(get: { weight }, set: { setManual($0) }), in: 0...60, step: 0.5) {
                    Text(String(format: "%.1f kg", weight)).monospacedDigit().bold()
                }
                .fixedSize()
            }
            Divider().padding(.vertical, 6)
            row(symbol: "gauge.with.dots.needle.67percent", title: "Limiet") {
                Stepper(value: Binding(get: { suitcase.limitKg },
                                       set: { v in if trip.suitcases.indices.contains(index) { trip.suitcases[index].limitKg = v } }),
                        in: 5...50, step: 1) {
                    Text("\(Int(suitcase.limitKg)) kg").monospacedDigit().bold()
                }
                .fixedSize()
            }
            if suitcase.manualWeightKg != nil {
                Button("Automatisch berekenen") { trip.suitcases[index].manualWeightKg = nil }
                    .font(.caption.bold()).padding(.top, 6)
            }
        }
        .glassCard(padding: 14, corner: Packr.smallCorner)
    }

    private var remainingCard: some View {
        let diff = suitcase.limitKg - weight
        return VStack(alignment: .leading, spacing: 10) {
            Text(diff >= 0 ? String(format: "%.1f kg erbij", diff) : String(format: "%.1f kg te zwaar", -diff))
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(barColor)
                .contentTransition(.numericText())
            ProgressBar(value: ratio, tint: barColor, height: 12)
            Text("Leeg \(String(format: "%.1f", suitcase.emptyWeightKg)) kg + ingepakte items")
                .font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func row<C: View>(symbol: String, title: String, @ViewBuilder trailing: () -> C) -> some View {
        HStack {
            Label(title, systemImage: symbol)
            Spacer()
            trailing()
        }
    }

    private func setManual(_ value: Double) {
        trip.suitcases[index].manualWeightKg = value
        if value > suitcase.limitKg { Haptics.warning() }
    }

    private func addPhotoFromLibrary() { showPhotoPicker = true }

    private func scan(_ image: UIImage) async {
        isScanning = true
        let output = await SuitcaseScanner.analyze(image)
        isScanning = false
        // Gratis: 1 foto per koffer (vervangt de oude); Pro: meerdere foto's.
        if let name = PhotoStore.save(image) {
            if !pro.isPro { trip.suitcases[index].photoFiles.forEach(PhotoStore.delete); trip.suitcases[index].photoFiles = [] }
            trip.suitcases[index].photoFiles.append(name)
        }
        scanImage = image
        scanOutput = output
        showScanResult = true
        challenges.recordScan(store: store)
        output.isSuitcase ? Haptics.success() : Haptics.warning()
    }

    private func apply(_ result: SuitcaseScanResult) {
        trip.suitcases[index].scan = result
        trip.suitcases[index].emptyWeightKg = result.estimatedEmptyKg
        if let brand = result.brand { trip.suitcases[index].name = result.model.map { "\(brand) \($0)" } ?? brand }
        if result.sizeClass == "Handbagage" { trip.suitcases[index].limitKg = min(trip.suitcases[index].limitKg, 10) }
    }
}

/// Oranje scanhoeken zoals in een camera-zoeker.
struct ScanCorners: Shape {
    var length: CGFloat = 28
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let l = min(length, rect.width / 3, rect.height / 3)
        let corners: [(CGPoint, CGFloat, CGFloat)] = [
            (CGPoint(x: rect.minX, y: rect.minY), 1, 1), (CGPoint(x: rect.maxX, y: rect.minY), -1, 1),
            (CGPoint(x: rect.minX, y: rect.maxY), 1, -1), (CGPoint(x: rect.maxX, y: rect.maxY), -1, -1)]
        for (corner, dx, dy) in corners {
            p.move(to: CGPoint(x: corner.x, y: corner.y + dy * l))
            p.addLine(to: corner)
            p.addLine(to: CGPoint(x: corner.x + dx * l, y: corner.y))
        }
        return p
    }
}

struct ScanResultView: View {
    let output: SuitcaseScanner.Output
    let image: UIImage?
    var onApply: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let r = output.result
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if let image {
                        Image(uiImage: image).resizable().scaledToFit()
                            .overlay { GeometryReader { geo in boxOverlay(in: geo.size) } }
                            .clipShape(RoundedRectangle(cornerRadius: Packr.corner, style: .continuous))
                            .frame(maxHeight: 320)
                    }
                    if !output.isSuitcase {
                        Label("Geen koffer zeker herkend. Probeer de hele koffer in beeld te krijgen, met goed licht.",
                              systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(Packr.orange).glassCard(padding: 12, corner: Packr.smallCorner)
                    }
                    VStack(spacing: 10) {
                        info("Merk", r.brand ?? "Onbekend")
                        info("Model", r.model ?? "Niet herkend")
                        info("Formaat", r.sizeClass)
                        info("Afmetingen (ca.)", "\(r.dimensionsCm) cm")
                        info("Inhoud (ca.)", "\(r.volumeLiters) L")
                        info("Leeggewicht (ca.)", String(format: "%.1f kg", r.estimatedEmptyKg))
                        info("Status", r.isOpen ? "Open" : "Dicht")
                        if !r.detectedItems.isEmpty { info("Gezien", r.detectedItems.joined(separator: ", ")) }
                        info("Zekerheid", "\(Int(r.confidence * 100))%")
                    }
                    .glassCard()
                    Text("Herkenning gebeurt volledig op je iPhone met Apple Vision. Merk en model worden gelezen van het label; afmetingen en gewicht zijn schattingen.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Button("Gebruik voor deze koffer") { onApply(); dismiss() }.buttonStyle(PrimaryButtonStyle())
                }
                .padding(20)
            }
            .packrBackground()
            .navigationTitle("Scanresultaat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Sluit") { dismiss() } } }
        }
    }

    private func info(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value).bold().multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func boxOverlay(in size: CGSize) -> some View {
        if let box = output.boundingBox {
            // Vision gebruikt een oorsprong linksonder; SwiftUI linksboven.
            let rect = CGRect(x: box.minX * size.width, y: (1 - box.maxY) * size.height,
                              width: box.width * size.width, height: box.height * size.height)
            ScanCorners(length: 22).stroke(Packr.orange, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
        }
    }
}

/// Camera via UIImagePickerController (foto blijft op het apparaat).
struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onImage(image) }
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}
