import SwiftUI
import SwiftData
import Charts

struct HistoryView: View {
    @Query(sort: \LogEntry.date, order: .reverse) private var entries: [LogEntry]
    @Environment(\.modelContext) private var context
    @State private var editing: LogEntry?
    @State private var confirmClear = false

    var body: some View {
        NavigationStack {
            List {
                if entries.count > 1 {
                    Section("Andamento delle quote (m)") {
                        AltitudeChart(entries: entries)
                            .frame(height: 170)
                            .padding(.vertical, 6)
                    }
                    .listRowBackground(Color.white.opacity(0.05))
                }
                if !entries.isEmpty {
                    Section("Rilevazioni") {
                        ForEach(entries) { entry in
                            Button { editing = entry } label: { row(entry) }
                                .buttonStyle(.plain)
                        }
                        .onDelete { offsets in
                            for index in offsets { context.delete(entries[index]) }
                        }
                    }
                    .listRowBackground(Color.white.opacity(0.05))
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .overlay {
                if entries.isEmpty {
                    ContentUnavailableView("Cronologia vuota",
                                           systemImage: "clock.arrow.circlepath",
                                           description: Text("Dalla Home tocca Registra per aggiungere altezza e posizione a questo elenco."))
                }
            }
            .navigationTitle("Cronologia")
            .toolbar {
                if !entries.isEmpty {
                    ToolbarItem(placement: .topBarLeading) { EditButton() }
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button("Cancella tutta la cronologia", role: .destructive) { confirmClear = true }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
            }
            .confirmationDialog("Cancellare tutte le rilevazioni?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Cancella tutto", role: .destructive) {
                    try? context.delete(model: LogEntry.self)
                }
            }
            .sheet(item: $editing) { entry in
                EditLogSheet(entry: entry)
                    .presentationDetents([.medium, .large])
            }
        }
    }

    private func row(_ e: LogEntry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(e.date.formatted(date: .abbreviated, time: .shortened)).font(.headline)
                Spacer()
                Text("\(Geo.number(e.altitude)) m").font(.headline.monospacedDigit()).foregroundStyle(Theme.brass)
            }
            Text("\(Geo.latString(e.latitude, format: 0))  \(Geo.lonString(e.longitude, format: 0))")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            if !e.note.isEmpty {
                Text(e.note).font(.caption)
            }
        }
        .contentShape(Rectangle())
    }
}

struct AltitudeChart: View {
    let entries: [LogEntry]

    var body: some View {
        let sorted = entries.sorted { $0.date < $1.date }
        Chart(sorted) { e in
            LineMark(x: .value("Data", e.date), y: .value("Altitudine", e.altitude))
                .interpolationMethod(.monotone)
                .foregroundStyle(Theme.brass)
            PointMark(x: .value("Data", e.date), y: .value("Altitudine", e.altitude))
                .foregroundStyle(Theme.brass)
        }
        .chartYScale(domain: .automatic(includesZero: false))
    }
}

struct EditLogSheet: View {
    @Bindable var entry: LogEntry
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Data e ora", selection: $entry.date)
                LabeledContent("Altitudine (m)") {
                    TextField("0", value: $entry.altitude, format: .number.precision(.fractionLength(0...1)))
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.numbersAndPunctuation)
                }
                LabeledContent("Latitudine") {
                    TextField("0", value: $entry.latitude, format: .number.precision(.fractionLength(0...6)))
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.numbersAndPunctuation)
                }
                LabeledContent("Longitudine") {
                    TextField("0", value: $entry.longitude, format: .number.precision(.fractionLength(0...6)))
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.numbersAndPunctuation)
                }
                TextField("Nota", text: $entry.note, axis: .vertical)
                    .lineLimit(1...4)
            }
            .navigationTitle("Modifica rilevazione")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
    }
}
