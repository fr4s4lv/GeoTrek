import SwiftUI
import UserNotifications

// MARK: - Ricorrenze personali

struct PersonalDate: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var kind: String          // Compleanno, Anniversario, Ricorrenza
    var month: Int
    var day: Int
    var year: Int?            // anno di nascita o di inizio, se si vogliono contare gli anni

    /// Giorni da oggi alla prossima occorrenza (0 = oggi).
    func daysUntilNext(from today: Date = Date()) -> Int {
        let cal = Calendar.current
        let start = cal.startOfDay(for: today)
        let y = cal.component(.year, from: start)
        for add in 0...8 {
            // il 29 febbraio negli anni non bisestili cade il 1° marzo
            var c = DateComponents(year: y + add, month: month, day: day)
            if month == 2 && day == 29, cal.date(from: c).map({ cal.component(.month, from: $0) != 2 }) ?? true {
                c = DateComponents(year: y + add, month: 3, day: 1)
            }
            if let d = cal.date(from: c), d >= start {
                return cal.dateComponents([.day], from: start, to: d).day ?? 0
            }
        }
        return 0
    }

    /// Anni compiuti alla prossima occorrenza.
    func yearsAtNext(from today: Date = Date()) -> Int? {
        guard let y = year else { return nil }
        let cal = Calendar.current
        guard let next = cal.date(byAdding: .day, value: daysUntilNext(from: today), to: cal.startOfDay(for: today)) else { return nil }
        return cal.component(.year, from: next) - y
    }
}

enum PersonalDateStore {
    static let key = "almPersonal"

    static func decode(_ raw: String) -> [PersonalDate] {
        guard let data = raw.data(using: .utf8),
              let list = try? JSONDecoder().decode([PersonalDate].self, from: data) else { return [] }
        return list
    }

    static func encode(_ list: [PersonalDate]) -> String {
        guard let data = try? JSONEncoder().encode(list) else { return "[]" }
        return String(decoding: data, as: UTF8.self)
    }
}

struct AlmanacPersonalCard: View {
    @AppStorage(PersonalDateStore.key) private var raw = "[]"
    @State private var adding = false
    @State private var name = ""
    @State private var kind = "Compleanno"
    @State private var date = Date()
    @State private var countYears = true

    private static let months = AlmanacHistory.months

    private var list: [PersonalDate] {
        PersonalDateStore.decode(raw).sorted { $0.daysUntilNext() < $1.daysUntilNext() }
    }

    var body: some View {
        let items = list
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Ricorrenze personali").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                Button { adding.toggle() } label: {
                    Image(systemName: adding ? "xmark.circle.fill" : "plus.circle.fill").font(.title3)
                }
                .tint(Theme.brass)
            }
            if adding { form }
            if items.isEmpty && !adding {
                Text("Aggiungi compleanni e anniversari: l'Almanacco conta i giorni mancanti e può avvisarti con una notifica.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(items) { item in
                row(item)
            }
        }
        .card()
    }

    private func row(_ item: PersonalDate) -> some View {
        let days = item.daysUntilNext()
        let years = item.yearsAtNext()
        var when = days == 0 ? "oggi" : (days == 1 ? "domani" : "tra \(days) giorni")
        if days == 0 { when = "oggi!" }
        let detail = "\(item.kind) · \(item.day) \(AlmanacPersonalCard.months[max(0, min(11, item.month - 1))])"
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.subheadline.weight(.semibold))
                Text(years.map { detail + " · \($0) anni" } ?? detail)
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(when).font(.subheadline).foregroundStyle(days == 0 ? Theme.brass : .primary)
            Button(role: .destructive) {
                var all = PersonalDateStore.decode(raw)
                all.removeAll { $0.id == item.id }
                raw = PersonalDateStore.encode(all)
            } label: {
                Image(systemName: "trash").font(.footnote)
            }
            .buttonStyle(.borderless)
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Nome (es. Marco, nozze)", text: $name).textFieldStyle(.roundedBorder)
            Picker("Tipo", selection: $kind) {
                Text("Compleanno").tag("Compleanno")
                Text("Anniversario").tag("Anniversario")
                Text("Ricorrenza").tag("Ricorrenza")
            }
            .pickerStyle(.segmented)
            DatePicker("Data", selection: $date, displayedComponents: .date)
            Toggle("Conta gli anni (usa l'anno scelto)", isOn: $countYears)
            Button {
                let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
                let trimmed = name.trimmingCharacters(in: .whitespaces)
                guard !trimmed.isEmpty, let m = c.month, let d = c.day else { return }
                var all = PersonalDateStore.decode(raw)
                all.append(PersonalDate(name: trimmed, kind: kind, month: m, day: d, year: countYears ? c.year : nil))
                raw = PersonalDateStore.encode(all)
                name = ""
                adding = false
            } label: {
                Label("Aggiungi", systemImage: "checkmark.circle.fill")
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.brass)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Notifica del giorno

enum AlmanacNotifier {
    static let prefix = "alm-"

    /// Pianifica le notifiche dei prossimi giorni (santo, onomastici, ricorrenze personali).
    static func reschedule(enabled: Bool, hour: Int, minute: Int) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let old = pending.map { $0.identifier }.filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: old)
        guard enabled else { return }

        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return }

        let personal = PersonalDateStore.decode(UserDefaults.standard.string(forKey: PersonalDateStore.key) ?? "[]")
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        for offset in 0..<45 {
            guard let day = cal.date(byAdding: .day, value: offset, to: today) else { continue }
            var when = cal.dateComponents([.year, .month, .day], from: day)
            when.hour = hour
            when.minute = minute
            if let fire = cal.date(from: when), fire <= Date() { continue }
            let m = when.month ?? 1
            let d = when.day ?? 1

            var title = "Almanacco"
            var lines: [String] = []
            if let s = SaintsCalendar.day(month: m, day: d) {
                title = SaintDay.title(s.main)
                let names = s.names
                if !names.isEmpty { lines.append("Onomastico: " + names.prefix(8).joined(separator: ", ")) }
            }
            for p in personal where p.month == m && p.day == d {
                var line = "\(p.kind): \(p.name)"
                if let y = p.year, let cy = when.year { line += " (\(cy - y) anni)" }
                lines.append(line)
            }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = lines.joined(separator: "\n")
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: false)
            let id = prefix + String(format: "%04d%02d%02d", when.year ?? 0, m, d)
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }
}

struct AlmanacNotifyCard: View {
    @AppStorage("almNotify") private var enabled = false
    @AppStorage("almNotifyHour") private var hour = 8
    @AppStorage("almNotifyMinute") private var minute = 0

    private var time: Binding<Date> {
        Binding(
            get: { Calendar.current.date(from: DateComponents(hour: hour, minute: minute)) ?? Date() },
            set: {
                let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                hour = c.hour ?? 8
                minute = c.minute ?? 0
            })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Notifica del mattino").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            Toggle("Santo del giorno e ricorrenze", isOn: $enabled)
            if enabled {
                DatePicker("Ora", selection: time, displayedComponents: .hourAndMinute)
            }
            Text("Le notifiche sono preparate per i prossimi 45 giorni a ogni apertura dell'Almanacco: aprilo ogni tanto per tenerle aggiornate.")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .card()
        .onChange(of: enabled) { _, _ in refresh() }
        .onChange(of: hour) { _, _ in refresh() }
        .onChange(of: minute) { _, _ in refresh() }
        .task { refresh() }
    }

    private func refresh() {
        let e = enabled, h = hour, m = minute
        Task { await AlmanacNotifier.reschedule(enabled: e, hour: h, minute: m) }
    }
}
