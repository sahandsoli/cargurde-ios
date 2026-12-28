import Foundation
import CoreLocation

struct CarTelemetry: Equatable {
    var powerOn: Bool
    var remoteLocked: Bool
    var antiTheftEnabled: Bool
    var hasFix: Bool
    var lat: Double
    var lng: Double
    var speedKmh: Double
    var satellites: Int
    var wifiSsid: String?
    var onBackupBattery: Bool = false
    var backupBatteryPercent: Int = -1
    var backupBatteryVolts: Double = 0.0
    var batteryCutTime: String?
}

struct BatteryAlertEvent: Equatable {
    var isCut: Bool
    var timeStr: String
    var backupPercent: Int
    var backupVolts: Double
}

enum TelemetryParser {

    /// تبدیل ارقام فارسی و عربی به انگلیسی
    static func normalizeDigits(_ input: String) -> String {
        var result = String()
        result.reserveCapacity(input.count)
        for scalar in input.unicodeScalars {
            if scalar.value >= 0x06F0 && scalar.value <= 0x06F9 {
                let d = scalar.value - 0x06F0
                result.append(Character(UnicodeScalar(0x30 + d)!))
            } else if scalar.value >= 0x0660 && scalar.value <= 0x0669 {
                let d = scalar.value - 0x0660
                result.append(Character(UnicodeScalar(0x30 + d)!))
            } else {
                result.unicodeScalars.append(scalar)
            }
        }
        return result
    }

    static func parseTelemetry(_ rawText: String) -> CarTelemetry? {
        let text = normalizeDigits(rawText)
        let lines = text.components(separatedBy: .newlines)

        // ۱. فرمت استاندارد CAR_DATA|...
        if let dataLine = lines.first(where: { $0.contains("CAR_DATA|") }),
           let range = dataLine.range(of: "CAR_DATA|") {
            let clean = String(dataLine[range.upperBound...])
            var map: [String: String] = [:]
            for part in clean.split(separator: "|") {
                let kv = part.split(separator: ":", maxSplits: 1)
                if kv.count == 2 {
                    let k = kv[0].trimmingCharacters(in: .whitespaces).uppercased()
                    let v = kv[1].trimmingCharacters(in: .whitespaces)
                    map[k] = v
                }
            }

            var lat = Double(map["LAT"]?.replacingOccurrences(of: ",", with: ".") ?? "") ?? 0.0
            var lng = Double(map["LNG"]?.replacingOccurrences(of: ",", with: ".") ?? "") ?? 0.0

            if abs(lat) < 0.0001 && abs(lng) < 0.0001, let fallback = extractAnyCoordinates(text) {
                lat = fallback.latitude
                lng = fallback.longitude
            }

            let validCoords = abs(lat) > 0.0001 || abs(lng) > 0.0001
            let antiTheftOn = map["AT"].map { $0 != "0" } ?? true

            return CarTelemetry(
                powerOn: map["PWR"] == "1",
                remoteLocked: map["LCK"] == "1",
                antiTheftEnabled: antiTheftOn,
                hasFix: (map["FIX"] == "1") || validCoords,
                lat: lat,
                lng: lng,
                speedKmh: Double(map["SPD"]?.replacingOccurrences(of: ",", with: ".") ?? "") ?? 0.0,
                satellites: Int(map["SAT"] ?? "") ?? (validCoords ? 4 : 0),
                wifiSsid: map["WIFI"],
                onBackupBattery: (map["BKP"] == "1") || text.localizedCaseInsensitiveContains("CAR BATTERY DISCONNECTED"),
                backupBatteryPercent: Int(map["BP"] ?? "") ?? -1,
                backupBatteryVolts: Double(map["BV"]?.replacingOccurrences(of: ",", with: ".") ?? "") ?? 0.0,
                batteryCutTime: map["BT"]
            )
        }

        // ۲. استخراج از لینک گوگل‌مپ یا جفت مختصات جغرافیایی
        if let coord = extractAnyCoordinates(text) {
            let antiTheftOff = text.contains("AT:0") || text.contains("ضدسرقت خاموش") || text.localizedCaseInsensitiveContains("BYPASS")
            let isOff = text.contains("PWR:0") || text.contains("قطع") || text.localizedCaseInsensitiveContains("CAR:OFF")
            return CarTelemetry(
                powerOn: antiTheftOff || !isOff,
                remoteLocked: text.contains("LCK:1") || text.contains("ضدسرقت فعال") || text.localizedCaseInsensitiveContains("LOCKED"),
                antiTheftEnabled: !antiTheftOff,
                hasFix: true,
                lat: coord.latitude,
                lng: coord.longitude,
                speedKmh: 0.0,
                satellites: 5
            )
        }
        return nil
    }

    static func extractAnyCoordinates(_ text: String) -> CLLocationCoordinate2D? {
        let patterns = [
            #"[?&@q=](-?\d{1,2}\.\d{3,8})\s*,\s*(-?\d{1,3}\.\d{3,8})"#,
            #"(-?\d{1,2}\.\d{2,9})\s*[,/\s]\s*(-?\d{1,3}\.\d{2,9})"#
        ]
        for pat in patterns {
            if let regex = try? NSRegularExpression(pattern: pat, options: [.caseInsensitive]),
               let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               match.numberOfRanges >= 3,
               let r1 = Range(match.range(at: 1), in: text),
               let r2 = Range(match.range(at: 2), in: text),
               let lat = Double(text[r1]),
               let lng = Double(text[r2]),
               abs(lat) <= 90.0, abs(lng) <= 180.0,
               (abs(lat) > 0.001 || abs(lng) > 0.001) {
                return CLLocationCoordinate2D(latitude: lat, longitude: lng)
            }
        }
        return nil
    }

    static func parseOccupiedSlots(_ rawText: String) -> Set<Int>? {
        let text = normalizeDigits(rawText)
        guard let line = text.components(separatedBy: .newlines).first(where: { $0.contains("CAR_SLOTS|") }),
              let range = line.range(of: "CAR_SLOTS|") else { return nil }
        let listPart = line[range.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
        if listPart.isEmpty { return [] }
        let nums = listPart.split(separator: ",")
            .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            .filter { (1...10).contains($0) }
        return Set(nums)
    }

    static func parseBatteryAlert(_ rawText: String) -> BatteryAlertEvent? {
        let text = normalizeDigits(rawText)
        if let alertLine = text.components(separatedBy: .newlines).first(where: { $0.contains("BAT_ALERT|") }),
           let range = alertLine.range(of: "BAT_ALERT|") {
            let clean = String(alertLine[range.upperBound...])
            let parts = clean.split(separator: "|").map(String.init)
            let kind = parts.first?.trimmingCharacters(in: .whitespaces).uppercased() ?? ""
            var map: [String: String] = [:]
            for p in parts.dropFirst() {
                let kv = p.split(separator: ":", maxSplits: 1)
                if kv.count == 2 {
                    map[kv[0].trimmingCharacters(in: .whitespaces).uppercased()] = kv[1].trimmingCharacters(in: .whitespaces)
                }
            }
            return BatteryAlertEvent(
                isCut: kind == "CUT",
                timeStr: map["TIME"] ?? "",
                backupPercent: Int(map["BP"] ?? "") ?? -1,
                backupVolts: Double(map["BV"]?.replacingOccurrences(of: ",", with: ".") ?? "") ?? 0.0
            )
        }

        if text.localizedCaseInsensitiveContains("CAR BATTERY DISCONNECTED") {
            let timeStr = firstGroup(in: text, pattern: #"(?i)Cut Time:\s*([0-2]?\d:[0-5]\d(?::[0-5]\d)?)"#) ?? ""
            let pct = Int(firstGroup(in: text, pattern: #"(?i)Backup(?: Battery)?:\s*(\d{1,3})\s*%"#) ?? "") ?? -1
            let volts = Double(firstGroup(in: text, pattern: #"\((\d+\.\d+)\s*V\)"#) ?? "") ?? 0.0
            return BatteryAlertEvent(isCut: true, timeStr: timeStr, backupPercent: pct, backupVolts: volts)
        }

        if text.localizedCaseInsensitiveContains("CAR BATTERY RECONNECTED") {
            let timeStr = firstGroup(in: text, pattern: #"(?i)Time:\s*([0-2]?\d:[0-5]\d(?::[0-5]\d)?)"#) ?? ""
            let pct = Int(firstGroup(in: text, pattern: #"(?i)Backup:\s*(\d{1,3})\s*%"#) ?? "") ?? -1
            return BatteryAlertEvent(isCut: false, timeStr: timeStr, backupPercent: pct, backupVolts: 0.0)
        }
        return nil
    }

    private static func firstGroup(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let m = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              m.numberOfRanges >= 2,
              let r = Range(m.range(at: 1), in: text) else { return nil }
        return String(text[r])
    }
}
