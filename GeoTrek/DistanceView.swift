import SwiftUI

struct DistanceView: View {
    @EnvironmentObject private var tracker: DistanceTracker
    @AppStorage("stepLength") private var stepLength = 0.75

    private var distanceText: String {
        let d = tracker.distance
        return d < 1000 ? "\(Int(d.rounded())) m" : "\(Geo.number(d / 1000, 2)) km"
    }

    private var timeText: String {
        let t = Int(tracker.elapsed)
        return String(format: "%d:%02d:%02d", t / 3600, (t % 3600) / 60, t % 60)
    }

    private var averageText: String {
        guard tracker.elapsed > 5, tracker.distance > 0 else { return "–" }
        return "\(Geo.number(tracker.distance / tracker.elapsed * 3.6, 1)) km/h"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("Calcola con", selection: $tracker.source) {
                    Text("GPS").tag(DistanceTracker.Source.gps)
                    Text("Contapassi").tag(DistanceTracker.Source.pedometer)
                }
                .pickerStyle(.segmented)

                VStack(spacing: 6) {
                    Text("Distanza percorsa").font(.footnote).foregroundStyle(.secondary)
                    Text(distanceText)
                        .font(.system(size: 60, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    HStack(spacing: 24) {
                        smallStat("Tempo", timeText)
                        smallStat("Velocità media", averageText)
                        if tracker.source == .pedometer {
                            smallStat("Passi", "\(tracker.steps)")
                        }
                    }
                    .padding(.top, 6)
                }
                .frame(maxWidth: .infinity)
                .card()

                HStack(spacing: 12) {
                    if tracker.running {
                        Button { tracker.pause() } label: {
                            Label("Pausa", systemImage: "pause.fill").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                    } else {
                        Button { tracker.start() } label: {
                            Label(tracker.elapsed > 0 ? "Riprendi" : "Avvia", systemImage: "play.fill").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    Button { tracker.reset() } label: {
                        Label("Azzera", systemImage: "arrow.counterclockwise").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
                .controlSize(.large)
                .tint(Theme.brass)

                VStack(alignment: .leading, spacing: 10) {
                    if tracker.source == .pedometer {
                        if tracker.stepCountingAvailable {
                            Stepper(value: $stepLength, in: 0.4...1.2, step: 0.01) {
                                Text("Lunghezza del passo: \(Int((stepLength * 100).rounded())) cm")
                                    .font(.subheadline)
                            }
                            Text("Il telefono stima la distanza dai passi; se non ha dati propri usa questa lunghezza.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("Questo dispositivo non ha il contapassi: usa il GPS.")
                                .font(.footnote)
                                .foregroundStyle(Theme.signal)
                        }
                    } else {
                        Text("Il GPS misura meglio all'aperto. Gli spostamenti molto piccoli vengono ignorati per evitare distanza \"fantasma\" quando sei fermo.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .card()
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Distanza")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func smallStat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.headline.monospacedDigit())
        }
    }
}
