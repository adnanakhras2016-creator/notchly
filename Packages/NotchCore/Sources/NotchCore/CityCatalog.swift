import Foundation

public struct City: Equatable, Sendable, Identifiable {
    public let id: String
    public let latitude: Double
    public let longitude: Double
    public let timeZoneID: String
}

/// Small offline city list for prayer times. Names live in the app's string
/// catalog under `city.<id>`.
public enum CityCatalog {
    public static let defaultID = "aleppo"

    public static let all: [City] = [
        City(id: "aleppo", latitude: 36.2021, longitude: 37.1343, timeZoneID: "Asia/Damascus"),
        City(id: "damascus", latitude: 33.5138, longitude: 36.2765, timeZoneID: "Asia/Damascus"),
        City(id: "homs", latitude: 34.7324, longitude: 36.7137, timeZoneID: "Asia/Damascus"),
        City(id: "hama", latitude: 35.1318, longitude: 36.7578, timeZoneID: "Asia/Damascus"),
        City(id: "latakia", latitude: 35.5317, longitude: 35.7900, timeZoneID: "Asia/Damascus"),
        City(id: "beirut", latitude: 33.8938, longitude: 35.5018, timeZoneID: "Asia/Beirut"),
        City(id: "amman", latitude: 31.9454, longitude: 35.9284, timeZoneID: "Asia/Amman"),
        City(id: "jerusalem", latitude: 31.7683, longitude: 35.2137, timeZoneID: "Asia/Jerusalem"),
        City(id: "baghdad", latitude: 33.3152, longitude: 44.3661, timeZoneID: "Asia/Baghdad"),
        City(id: "cairo", latitude: 30.0444, longitude: 31.2357, timeZoneID: "Africa/Cairo"),
        City(id: "riyadh", latitude: 24.7136, longitude: 46.6753, timeZoneID: "Asia/Riyadh"),
        City(id: "mecca", latitude: 21.3891, longitude: 39.8579, timeZoneID: "Asia/Riyadh"),
        City(id: "medina", latitude: 24.5247, longitude: 39.5692, timeZoneID: "Asia/Riyadh"),
        City(id: "kuwait", latitude: 29.3759, longitude: 47.9774, timeZoneID: "Asia/Kuwait"),
        City(id: "doha", latitude: 25.2854, longitude: 51.5310, timeZoneID: "Asia/Qatar"),
        City(id: "dubai", latitude: 25.2048, longitude: 55.2708, timeZoneID: "Asia/Dubai"),
        City(id: "istanbul", latitude: 41.0082, longitude: 28.9784, timeZoneID: "Europe/Istanbul"),
        City(id: "berlin", latitude: 52.5200, longitude: 13.4050, timeZoneID: "Europe/Berlin"),
        City(id: "paris", latitude: 48.8566, longitude: 2.3522, timeZoneID: "Europe/Paris"),
        City(id: "london", latitude: 51.5074, longitude: -0.1278, timeZoneID: "Europe/London"),
        City(id: "newyork", latitude: 40.7128, longitude: -74.0060, timeZoneID: "America/New_York"),
    ]

    public static func city(id: String) -> City {
        all.first { $0.id == id } ?? all[0]
    }
}
