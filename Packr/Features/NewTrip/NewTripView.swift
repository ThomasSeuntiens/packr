import SwiftUI
import MapKit

struct NewTripView: View {
    @EnvironmentObject private var store: TripStore
    @EnvironmentObject private var router: AppRouter
    @EnvironmentObject private var pro: ProStore
    @Environment(\.dismiss) private var dismiss

    @State private var destination = ""
    @State private var startDate = Calendar.current.date(byAdding: .day, value: 7, to: .now) ?? .now
    @State private var days = 7
    @State private var weather: Weather = .mild
    @State private var activities: Set<Activity> = [.cityTrip]
    @State private var flying = true
    @State private var templateID: UUID?
    @State private var isCreating = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    section("Bestemming") {
                        HStack {
                            Image(systemName: "mappin.circle.fill").foregroundStyle(Packr.orange)
                            TextField("Bijv. Lissabon", text: $destination)
                                .textInputAutocapitalization(.words)
                                .submitLabel(.done)
                            if !destination.isEmpty {
                                Button { destination = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                                    .accessibilityLabel("Wis bestemming")
                            }
                        }
                        .glassCard(padding: 14, corner: Packr.smallCorner)
                        if let city = Destinations.find(destination), city.name.lowercased() != destination.lowercased() {
                            Button("\(city.name), \(city.country)") { destination = city.name }
                                .font(.caption.bold())
                        }
                    }

                    section("Vertrek en duur") {
                        VStack(spacing: 12) {
                            DatePicker("Vertrek", selection: $startDate, displayedComponents: .date)
                            Stepper(value: $days, in: 1...60) {
                                Text("\(days) \(days == 1 ? "dag" : "dagen")").monospacedDigit()
                            }
                        }
                        .glassCard(padding: 14, corner: Packr.smallCorner)
                    }

                    section("Weer") {
                        FlowLayout(spacing: 8) {
                            ForEach(Weather.allCases) { w in
                                Chip(title: w.title, systemImage: w.symbol, selected: weather == w) { weather = w; Haptics.tap() }
                            }
                        }
                    }

                    section("Activiteiten") {
                        FlowLayout(spacing: 8) {
                            ForEach(Activity.allCases) { a in
                                Chip(title: a.title, systemImage: a.symbol, selected: activities.contains(a)) {
                                    if activities.contains(a) { activities.remove(a) } else { activities.insert(a) }
                                    Haptics.tap()
                                }
                            }
                        }
                    }

                    Toggle(isOn: $flying) { Label("Ik vlieg", systemImage: "airplane") }
                        .glassCard(padding: 14, corner: Packr.smallCorner)

                    if pro.isPro, !store.templates.isEmpty {
                        section("Sjabloon") {
                            Picker("Sjabloon", selection: $templateID) {
                                Text("Geen").tag(UUID?.none)
                                ForEach(store.templates) { Text($0.name).tag(UUID?.some($0.id)) }
                            }
                            .pickerStyle(.menu)
                            .glassCard(padding: 10, corner: Packr.smallCorner)
                        }
                    }

                    Button { Task { await create() } } label: {
                        if isCreating { ProgressView().tint(.white) } else { Text("Maak inpaklijst") }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(destination.trimmingCharacters(in: .whitespaces).isEmpty || isCreating)
                    .padding(.top, 6)
                }
                .padding(20)
            }
            .packrBackground()
            .navigationTitle("Nieuwe reis")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuleer") { dismiss() } }
            }
        }
        .presentationDetents([.large])
        .presentationCornerRadius(32)
    }

    @ViewBuilder
    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased()).font(.caption.bold()).foregroundStyle(.secondary)
            content()
        }
    }

    private func create() async {
        isCreating = true
        defer { isCreating = false }
        let name = destination.trimmingCharacters(in: .whitespaces)
        var trip = Trip(destination: name, startDate: startDate, days: days, weather: weather, activities: activities, flying: flying)
        if let city = Destinations.find(name) {
            trip.destination = city.name
            trip.country = city.country
            trip.latitude = city.latitude
            trip.longitude = city.longitude
        } else if let placemark = try? await CLGeocoder().geocodeAddressString(name).first, let loc = placemark.location {
            trip.country = placemark.country ?? ""
            trip.latitude = loc.coordinate.latitude
            trip.longitude = loc.coordinate.longitude
        }
        if let id = templateID, let template = store.templates.first(where: { $0.id == id }) {
            trip.items = template.items.map { var i = $0; i.id = UUID(); i.isPacked = false; i.suitcaseID = nil; return i }
        } else {
            trip.items = PackingGenerator.generate(for: trip)
        }
        store.addTrip(trip)
        router.selectedTripID = trip.id
        router.tab = .list
        Haptics.success()
        dismiss()
    }
}

/// Eenvoudige flow-layout voor chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for (i, view) in subviews.enumerated() {
            let size = view.sizeThatFits(.unspecified)
            if rows[rows.count - 1].width + size.width > width, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width += (row.indices.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.indices.append(i)
            rows[rows.count - 1] = row
        }
        return rows
    }
}
