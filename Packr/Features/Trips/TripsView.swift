import SwiftUI
import MapKit

struct TripsView: View {
    @EnvironmentObject private var store: TripStore
    @EnvironmentObject private var pro: ProStore
    @EnvironmentObject private var router: AppRouter
    @State private var showNewTrip = false
    @State private var proRequest: ProFeature?
    @State private var tripToDelete: Trip?
    @State private var shareItem: ShareURL?

    var body: some View {
        PackrScreen(title: "Reizen op de kaart") {
            List {
                Section {
                    WorldMapCard(trips: store.trips) { trip in
                        router.selectedTripID = trip.id
                        router.tab = .list
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Je hebt").font(.caption).foregroundStyle(.secondary)
                            Text("\(countries) \(countries == 1 ? "land" : "landen") bezocht").font(.headline)
                        }
                        Spacer()
                        Button { newTrip() } label: {
                            Label("Nieuwe reis", systemImage: "plus")
                                .font(.subheadline.bold()).foregroundStyle(.white)
                                .padding(.horizontal, 14).padding(.vertical, 10)
                                .background(Capsule().fill(Packr.orange))
                        }
                        .buttonStyle(.plain)
                    }
                    .glassCard(padding: 14, corner: Packr.smallCorner)
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)

                Section {
                    if store.trips.isEmpty {
                        EmptyStateView(symbol: "airplane.departure", title: "Nog geen reizen",
                                       message: "Maak je eerste reis en Packr stelt direct een slimme inpaklijst samen.",
                                       action: newTrip)
                    }
                    ForEach(store.trips) { trip in
                        TripRow(trip: trip)
                            .contentShape(Rectangle())
                            .onTapGesture { router.selectedTripID = trip.id; router.tab = .list }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) { tripToDelete = trip } label: { Label("Verwijder", systemImage: "trash.fill") }
                                Button { duplicate(trip) } label: { Label("Dupliceer", systemImage: "plus.square.on.square") }
                                    .tint(.gray)
                            }
                            .swipeActions(edge: .leading) {
                                Button { share(trip) } label: { Label("Deel", systemImage: "square.and.arrow.up") }
                                    .tint(Packr.orange)
                            }
                            .accessibilityHint("Veeg om te delen of te verwijderen")
                    }
                } header: {
                    Text("Reizen").font(.title3.bold()).foregroundStyle(.primary).textCase(nil)
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .sheet(isPresented: $showNewTrip) { NewTripView() }
        .sheet(item: $shareItem) { item in ShareSheet(items: [item.url]) }
        .proGate($proRequest)
        .confirmationDialog("Reis verwijderen?", isPresented: Binding(get: { tripToDelete != nil }, set: { if !$0 { tripToDelete = nil } }),
                            titleVisibility: .visible) {
            Button("Verwijder reis en foto's", role: .destructive) {
                if let trip = tripToDelete { withAnimation { store.delete(trip) } }
                tripToDelete = nil
            }
        } message: {
            Text("De inpaklijst en alle foto's van deze reis worden van je apparaat gewist.")
        }
    }

    private var countries: Int {
        Set(store.trips.map { $0.country.isEmpty ? $0.destination : $0.country }).count
    }

    private func newTrip() {
        if store.canAddTrip(isPro: pro.isPro) { showNewTrip = true } else { proRequest = .trips }
    }

    private func duplicate(_ trip: Trip) {
        guard store.canAddTrip(isPro: pro.isPro) else { proRequest = .trips; return }
        var copy = trip
        copy.id = UUID()
        copy.destination += " (kopie)"
        copy.items = copy.items.map { var i = $0; i.id = UUID(); i.isPacked = false; return i }
        copy.suitcases = copy.suitcases.map { var s = $0; s.id = UUID(); s.photoFiles = []; return s }
        copy.items = copy.items.map { var i = $0; i.suitcaseID = nil; return i }
        copy.packSeconds = 0
        store.addTrip(copy)
    }

    private func share(_ trip: Trip) {
        guard pro.isPro else { proRequest = .share; return }
        if let url = store.shareURL(for: trip) { shareItem = ShareURL(url: url) }
    }
}

struct ShareURL: Identifiable { let id = UUID(); let url: URL }

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

struct TripRow: View {
    let trip: Trip

    var body: some View {
        HStack(spacing: 12) {
            thumbnail
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(trip.destination).font(.headline)
                Text(dateText).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(Int(trip.progress * 100))%")
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(trip.progress >= 1 ? Packr.success : Packr.orange)
            Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
        }
        .glassCard(padding: 12, corner: Packr.smallCorner)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(trip.destination), \(dateText), \(Int(trip.progress * 100)) procent ingepakt")
    }

    private var dateText: String {
        let f = Date.FormatStyle().day().month(.abbreviated)
        return "\(trip.startDate.formatted(f)) – \(trip.endDate.formatted(f.year()))"
    }

    @ViewBuilder private var thumbnail: some View {
        if let file = trip.suitcases.first?.photoFiles.first, let image = PhotoStore.load(file) {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            ZStack {
                LinearGradient(colors: [Packr.orange.opacity(0.35), Packr.orange.opacity(0.1)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: trip.activities.first?.symbol ?? "airplane").font(.title3).foregroundStyle(.white)
            }
        }
    }
}

/// Donkere wereldkaart met al je reizen en lijnen vanaf thuis.
struct WorldMapCard: View {
    let trips: [Trip]
    var onSelect: (Trip) -> Void
    @Environment(\.colorScheme) private var scheme
    @State private var position: MapCameraPosition = .automatic

    private let home = CLLocationCoordinate2D(latitude: 52.37, longitude: 4.90)
    private var mapped: [Trip] { trips.filter { $0.coordinate != nil } }

    var body: some View {
        Map(position: $position) {
            ForEach(mapped) { trip in
                if let c = trip.coordinate {
                    MapPolyline(coordinates: [home, c], contourStyle: .geodesic)
                        .stroke(Packr.orange.opacity(0.8), style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
                    Annotation(trip.destination, coordinate: c) {
                        Button { onSelect(trip) } label: {
                            Circle().fill(Packr.orange).frame(width: 14, height: 14)
                                .overlay(Circle().stroke(.white, lineWidth: 2))
                                .shadow(color: Packr.orange, radius: 6)
                        }
                        .accessibilityLabel("Reis naar \(trip.destination)")
                    }
                }
            }
            Annotation("Thuis", coordinate: home) {
                Image(systemName: "house.fill").font(.caption2).foregroundStyle(.white)
                    .padding(5).background(Circle().fill(.black.opacity(0.7)))
            }
        }
        .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll, showsTraffic: false))
        .environment(\.colorScheme, .dark)
        .frame(height: 230)
        .clipShape(RoundedRectangle(cornerRadius: Packr.corner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Packr.corner, style: .continuous).strokeBorder(.white.opacity(0.12)))
        .onAppear { fit() }
        .onChange(of: trips.count) { _, _ in fit() }
    }

    private func fit() {
        let coords = mapped.compactMap(\.coordinate) + [home]
        guard coords.count > 1 else {
            position = .region(MKCoordinateRegion(center: home, span: .init(latitudeDelta: 60, longitudeDelta: 90)))
            return
        }
        let lats = coords.map(\.latitude), lons = coords.map(\.longitude)
        let center = CLLocationCoordinate2D(latitude: (lats.min()! + lats.max()!) / 2, longitude: (lons.min()! + lons.max()!) / 2)
        let span = MKCoordinateSpan(latitudeDelta: min(170, (lats.max()! - lats.min()!) * 1.5 + 10),
                                    longitudeDelta: min(360, (lons.max()! - lons.min()!) * 1.5 + 10))
        position = .region(MKCoordinateRegion(center: center, span: span))
    }
}
