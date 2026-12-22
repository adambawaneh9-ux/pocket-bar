import Foundation
import Combine

struct WorldCity: Identifiable, Hashable {
    var id: String
    var name: String
    var timeZoneID: String

    var timeZone: TimeZone { TimeZone(identifier: timeZoneID) ?? .current }
}

final class MeetingClockStore: ObservableObject {
    static let catalog: [WorldCity] = [
        WorldCity(id: "copenhagen", name: "Copenhagen", timeZoneID: "Europe/Copenhagen"),
        WorldCity(id: "london", name: "London", timeZoneID: "Europe/London"),
        WorldCity(id: "newyork", name: "New York", timeZoneID: "America/New_York"),
        WorldCity(id: "sanfrancisco", name: "San Francisco", timeZoneID: "America/Los_Angeles"),
        WorldCity(id: "tokyo", name: "Tokyo", timeZoneID: "Asia/Tokyo"),
        WorldCity(id: "paris", name: "Paris", timeZoneID: "Europe/Paris"),
        WorldCity(id: "berlin", name: "Berlin", timeZoneID: "Europe/Berlin"),
        WorldCity(id: "dubai", name: "Dubai", timeZoneID: "Asia/Dubai"),
        WorldCity(id: "mumbai", name: "Mumbai", timeZoneID: "Asia/Kolkata"),
        WorldCity(id: "singapore", name: "Singapore", timeZoneID: "Asia/Singapore"),
        WorldCity(id: "seoul", name: "Seoul", timeZoneID: "Asia/Seoul"),
        WorldCity(id: "sydney", name: "Sydney", timeZoneID: "Australia/Sydney"),
        WorldCity(id: "chicago", name: "Chicago", timeZoneID: "America/Chicago"),
        WorldCity(id: "toronto", name: "Toronto", timeZoneID: "America/Toronto"),
        WorldCity(id: "saopaulo", name: "São Paulo", timeZoneID: "America/Sao_Paulo")
    ]

    static let defaultIDs = ["copenhagen", "london", "newyork", "sanfrancisco", "tokyo"]

    @Published var selectedIDs: [String] = MeetingClockStore.defaultIDs {
        didSet { UserDefaults.standard.set(selectedIDs, forKey: key) }
    }
    @Published var offsetHours: Double = 0

    private let key = "MyPocketBar.meetingCities"

    init() {
        if let saved = UserDefaults.standard.array(forKey: key) as? [String] {
            let valid = saved.filter { id in Self.catalog.contains(where: { $0.id == id }) }
            if !valid.isEmpty { selectedIDs = valid }
        }
    }

    var selectedCities: [WorldCity] {
        selectedIDs.compactMap { id in Self.catalog.first(where: { $0.id == id }) }
    }

    func toggle(_ city: WorldCity) {
        if let i = selectedIDs.firstIndex(of: city.id) {
            if selectedIDs.count > 1 { selectedIDs.remove(at: i) }
        } else {
            selectedIDs.append(city.id)
        }
    }

    func resetCities() {
        selectedIDs = Self.defaultIDs
        offsetHours = 0
    }

    func moment(from now: Date = Date()) -> Date {
        now.addingTimeInterval(offsetHours * 3600)
    }

    func localTime(for city: WorldCity, at date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = city.timeZone
        formatter.dateFormat = "EEE h:mm a"
        return formatter.string(from: date)
    }

    func hour(for city: WorldCity, at date: Date) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = city.timeZone
        return calendar.component(.hour, from: date)
    }

    func weekday(for city: WorldCity, at date: Date) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = city.timeZone
        return calendar.component(.weekday, from: date)
    }

    func isBusinessHours(for city: WorldCity, at date: Date) -> Bool {
        let day = weekday(for: city, at: date)
        let h = hour(for: city, at: date)
        return day >= 2 && day <= 6 && h >= 9 && h < 17
    }

    func formattedCopy(at date: Date) -> String {
        selectedCities.map { city in
            let hours = isBusinessHours(for: city, at: date) ? "business hours" : "outside hours"
            return "\(city.name): \(localTime(for: city, at: date)) (\(hours))"
        }.joined(separator: "\n")
    }
}
