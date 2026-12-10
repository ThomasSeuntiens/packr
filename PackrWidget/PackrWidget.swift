import WidgetKit
import SwiftUI

struct PackrEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
    let isPro: Bool
}

struct PackrProvider: TimelineProvider {
    private var isPro: Bool { UserDefaults(suiteName: WidgetSnapshot.appGroup)?.bool(forKey: "isPro") ?? false }

    func placeholder(in context: Context) -> PackrEntry {
        PackrEntry(date: .now, snapshot: WidgetSnapshot(destination: "Lissabon", startDate: .now, packed: 10, total: 24), isPro: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (PackrEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : PackrEntry(date: .now, snapshot: WidgetSnapshot.load(), isPro: isPro))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PackrEntry>) -> Void) {
        let entry = PackrEntry(date: .now, snapshot: WidgetSnapshot.load(), isPro: isPro)
        let next = Calendar.current.date(byAdding: .hour, value: 1, to: .now) ?? .now.addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct PackrWidgetView: View {
    let entry: PackrEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: "suitcase.rolling.fill").foregroundStyle(Packr.orange)
                Text("Packr").font(.caption.bold())
            }
            if !entry.isPro {
                Spacer()
                Text("Ontgrendel Pro voor de widget").font(.caption).foregroundStyle(.secondary)
            } else if let s = entry.snapshot {
                Text(s.destination).font(.headline).lineLimit(1)
                Text(s.startDate, style: .relative).font(.caption2).foregroundStyle(.secondary)
                Spacer()
                Text("\(Int(s.progress * 100))%").font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(Packr.orange)
                ProgressBar(value: s.progress, height: 6)
                Text("\(s.packed) van \(s.total) items").font(.caption2).foregroundStyle(.secondary)
            } else {
                Spacer()
                Text("Geen reis gepland").font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(for: .widget) { Color.black }
        .environment(\.colorScheme, .dark)
        .widgetURL(URL(string: "packr://open"))
    }
}

@main
struct PackrWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PackrWidget", provider: PackrProvider()) { entry in
            PackrWidgetView(entry: entry)
        }
        .configurationDisplayName("Inpakvoortgang")
        .description("Zie in één oogopslag hoe ver je bent met inpakken.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
