import SwiftUI

struct MeetingClockView: View {
    @EnvironmentObject var clock: MeetingClockStore
    @EnvironmentObject var clipboard: ClipboardManager
    @State private var showCities = false
    @State private var copied = false
    @State private var now = Date()

    private let ticker = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    private var moment: Date { clock.moment(from: now) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(offsetLabel).font(.caption.bold()).foregroundColor(.secondary)
                Spacer()
                Button(showCities ? "Done" : "Cities") { showCities.toggle() }
                    .buttonStyle(.borderless).font(.caption)
                    .padding(4)
                    .contentShape(Rectangle())
                Button(copied ? "Copied!" : "Copy Times") { copyTimes() }
                    .buttonStyle(.borderless).font(.caption)
                    .padding(4)
                    .contentShape(Rectangle())
            }

            Slider(value: $clock.offsetHours, in: -12...12, step: 0.5)
            HStack {
                Text("-12h").font(.caption2).foregroundColor(.secondary)
                Spacer()
                Text("Now").font(.caption2).foregroundColor(.secondary)
                Spacer()
                Text("+12h").font(.caption2).foregroundColor(.secondary)
            }

            if showCities {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(MeetingClockStore.catalog) { city in
                            Toggle(city.name, isOn: Binding(
                                get: { clock.selectedIDs.contains(city.id) },
                                set: { _ in clock.toggle(city) }
                            ))
                            .toggleStyle(.checkbox)
                            .font(.caption)
                        }
                    }
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(clock.selectedCities) { city in
                            cityRow(city)
                        }
                    }
                }
            }
        }
        .padding(12)
        .onReceive(ticker) { now = $0 }
    }

    private var offsetLabel: String {
        if clock.offsetHours == 0 { return "Current local times" }
        let sign = clock.offsetHours > 0 ? "+" : ""
        let value = clock.offsetHours == clock.offsetHours.rounded() ? String(Int(clock.offsetHours)) : String(clock.offsetHours)
        return "Offset \(sign)\(value)h"
    }

    private func cityRow(_ city: WorldCity) -> some View {
        let open = clock.isBusinessHours(for: city, at: moment)
        return HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(city.name).font(.system(size: 12, weight: .medium))
                Text(clock.localTime(for: city, at: moment))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.secondary)
            }
            Spacer()
            Text(open ? "Open" : "Closed")
                .font(.caption2)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background((open ? Color.green : Color.secondary).opacity(0.16))
                .cornerRadius(4)
        }
        .padding(8)
        .background(Color.secondary.opacity(0.07))
        .cornerRadius(6)
    }

    private func copyTimes() {
        clipboard.setClipboard(clock.formattedCopy(at: moment))
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
    }
}
