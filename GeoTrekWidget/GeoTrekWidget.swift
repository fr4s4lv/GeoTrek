import WidgetKit
import SwiftUI

// Widget "GeoTrek": mostra quota, pressione, direzione e luogo dell'ultima volta che l'app è stata aperta.
// Da inserire nel target Widget Extension (vedi LEGGIMI-Widget-e-Test.md).
// Il file SharedSnapshot.swift (cartella GeoTrek) va aggiunto anche a questo target.

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: SharedSnapshot?
}

struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: .now, snapshot: SharedSnapshot(altitude: 1240, pressure: 1016, heading: 45, place: "Luogo", updated: .now))
    }
    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(SnapshotEntry(date: .now, snapshot: SharedSnapshot.load() ?? placeholder(in: context).snapshot))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let entry = SnapshotEntry(date: .now, snapshot: SharedSnapshot.load())
        completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(30 * 60))))
    }
}

struct GeoTrekWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotEntry

    private func cardinal(_ d: Double) -> String {
        let names = ["N", "NE", "E", "SE", "S", "SO", "O", "NO"]
        return names[Int(((d.truncatingRemainder(dividingBy: 360) + 360 + 22.5).truncatingRemainder(dividingBy: 360)) / 45) % 8]
    }

    var body: some View {
        if let s = entry.snapshot {
            switch family {
            #if os(iOS) && !targetEnvironment(macCatalyst)
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.place ?? "GeoTrek").font(.headline).lineLimit(1)
                    if let a = s.altitude { Label("\(Int(a.rounded())) m", systemImage: "mountain.2") }
                    if let p = s.pressure { Label("\(Int(p.rounded())) hPa", systemImage: "gauge") }
                }
            #endif
            case .systemMedium:
                HStack(spacing: 18) {
                    block("Quota", s.altitude.map { "\(Int($0.rounded())) m" }, "mountain.2")
                    block("Pressione", s.pressure.map { "\(Int($0.rounded())) hPa" }, "gauge")
                    block("Direzione", s.heading.map { "\(Int($0.rounded()))° \(cardinal($0))" }, "location.north.line")
                }
                .overlay(alignment: .bottomLeading) { footer(s) }
            default:
                VStack(alignment: .leading, spacing: 6) {
                    Text(s.place ?? "GeoTrek").font(.headline).lineLimit(1)
                    Spacer(minLength: 0)
                    if let a = s.altitude { Text("\(Int(a.rounded())) m").font(.title.bold()) }
                    if let p = s.pressure { Label("\(Int(p.rounded())) hPa", systemImage: "gauge").font(.caption) }
                    Text(s.updated, style: .time).font(.caption2).foregroundStyle(.secondary)
                }
            }
        } else {
            Text("Apri GeoTrek per aggiornare").font(.footnote).multilineTextAlignment(.center)
        }
    }

    private func block(_ title: String, _ value: String?, _ symbol: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol)
            Text(value ?? "–").font(.title3.bold()).minimumScaleFactor(0.6).lineLimit(1)
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func footer(_ s: SharedSnapshot) -> some View {
        Text("\(s.place ?? "") · \(s.updated.formatted(date: .omitted, time: .shortened))")
            .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
    }
}

struct GeoTrekWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GeoTrekWidget", provider: SnapshotProvider()) { entry in
            GeoTrekWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("GeoTrek")
        .description("Quota, pressione e luogo dell'ultima rilevazione.")
        #if !os(iOS) || targetEnvironment(macCatalyst)
        .supportedFamilies([.systemSmall, .systemMedium])
        #else
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
        #endif
    }
}

@main
struct GeoTrekWidgetBundle: WidgetBundle {
    var body: some Widget { GeoTrekWidget() }
}
