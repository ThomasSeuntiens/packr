import SwiftUI

struct ItemEditor: View {
    @State var item: PackItem
    let suitcases: [Suitcase]
    var onSave: (PackItem) -> Void
    var onRequestPro: (ProFeature) -> Void

    @EnvironmentObject private var store: TripStore
    @EnvironmentObject private var pro: ProStore
    @Environment(\.dismiss) private var dismiss
    @State private var newCategory = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Item") {
                    TextField("Naam", text: $item.name)
                    Stepper("Aantal: \(item.quantity)", value: $item.quantity, in: 1...50)
                    Stepper("Gewicht per stuk: \(item.weightGrams) g", value: $item.weightGrams, in: 0...10_000, step: 50)
                    Toggle("Belangrijk", isOn: $item.isStarred)
                }
                Section("Categorie") {
                    Picker("Categorie", selection: $item.categoryID) {
                        ForEach(store.allCategories) { Label($0.name, systemImage: $0.symbol).tag($0.id) }
                    }
                    HStack {
                        TextField("Nieuwe categorie", text: $newCategory)
                        Button("Voeg toe") { addCategory() }
                            .disabled(newCategory.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                if suitcases.count > 1 {
                    Section("Koffer") {
                        Picker("Koffer", selection: $item.suitcaseID) {
                            Text("Automatisch").tag(UUID?.none)
                            ForEach(suitcases) { Text($0.name).tag(UUID?.some($0.id)) }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .packrBackground()
            .navigationTitle("Bewerk item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuleer") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bewaar") { onSave(item); dismiss() }.disabled(item.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func addCategory() {
        guard pro.isPro else { dismiss(); onRequestPro(.categories); return }
        let name = newCategory.trimmingCharacters(in: .whitespaces)
        let category = PackCategory(id: "custom-" + UUID().uuidString, name: name, symbol: "tag.fill", isCustom: true)
        store.customCategories.append(category)
        item.categoryID = category.id
        newCategory = ""
    }
}

struct BudgetView: View {
    let trip: Trip
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let budget = Destinations.budget(for: trip)
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Geschat budget").font(.subheadline).foregroundStyle(.secondary)
                    Text("€ \(budget.low) – € \(budget.high)")
                        .font(.system(size: 36, weight: .bold, design: .rounded)).foregroundStyle(Packr.orange)
                    Text("\(trip.days) dagen in \(trip.destination), \(trip.activities.count) activiteiten")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard()

                VStack(spacing: 10) {
                    ForEach(budget.breakdown) { row in
                        HStack { Text(row.title); Spacer(); Text("€ \(row.amount)").monospacedDigit().bold() }
                    }
                }
                .glassCard()

                Label("Ingebouwde richtwaarden voor populaire steden, geen live prijzen. Vertrek vanaf Amsterdam.",
                      systemImage: "info.circle")
                    .font(.footnote).foregroundStyle(.secondary)
                Spacer()
            }
            .padding(20)
            .packrBackground()
            .navigationTitle("Reisbudget")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Klaar") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

struct ReminderSheet: View {
    @Binding var trip: Trip
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date.now.addingTimeInterval(3600)
    @State private var failed = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                DatePicker("Herinner me op", selection: $date, in: Date.now..., displayedComponents: [.date, .hourAndMinute])
                    .datePickerStyle(.graphical)
                    .glassCard()
                Button("Zet herinnering") {
                    Task {
                        if await ReminderService.schedule(for: trip, at: date) {
                            trip.reminderDate = date
                            Haptics.success()
                            dismiss()
                        } else { failed = true }
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                if trip.reminderDate != nil {
                    Button("Verwijder herinnering", role: .destructive) {
                        ReminderService.cancel(for: trip); trip.reminderDate = nil; dismiss()
                    }
                }
                Spacer()
            }
            .padding(20)
            .packrBackground()
            .navigationTitle("Herinnering")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuleer") { dismiss() } } }
            .alert("Meldingen staan uit", isPresented: $failed) { Button("OK", role: .cancel) {} } message: {
                Text("Zet meldingen voor Packr aan in Instellingen.")
            }
        }
    }
}
