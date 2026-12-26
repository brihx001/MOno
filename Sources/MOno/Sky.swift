import Foundation

struct Place: Equatable {
    var latitude: Double
    var longitude: Double

    /// Accepts "48.11, -1.68", "48,11 -1,68" or "48,11° N, 1,68° O".
    /// O means west (Ouest, Oeste, Ovest), except in German (Ost).
    init?(_ text: String, germanEast: Bool = false) {
        let pattern = #/([-+−]?\d+(?:[.,]\d+)?)\s*°?\s*([NSEWO])?/#.ignoresCase()
        // "48,1.68": with decimal points around, a lone comma is the separator.
        let text = text.contains(".") ? text.replacingOccurrences(of: ",", with: " ") : text
        let values = text.matches(of: pattern).compactMap { m -> Double? in
            let digits = m.1.replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: "−", with: "-")
            guard let v = Double(digits) else { return nil }
            let letter = m.2?.uppercased() ?? ""
            let negative = letter == "S" || letter == "W" || (letter == "O" && !germanEast)
            return negative ? -v : v
        }
        guard values.count == 2, abs(values[0]) <= 90, abs(values[1]) <= 180 else { return nil }
        (latitude, longitude) = (values[0], values[1])
    }

    init(latitude: Double, longitude: Double) {
        (self.latitude, self.longitude) = (latitude, longitude)
    }

    private static var cache: [String: Place?] = [:]

    /// Reference city of the time zone, from the table shipped with the system.
    static func reference(for timeZone: TimeZone) -> Place? {
        if let known = cache[timeZone.identifier] { return known }
        let table = (try? String(contentsOfFile: "/usr/share/zoneinfo/zone.tab", encoding: .utf8)) ?? ""
        var found: Place?
        for line in table.split(separator: "\n") where !line.hasPrefix("#") {
            let f = line.split(separator: "\t")
            guard f.count >= 3, f[2] == timeZone.identifier else { continue }
            // ISO 6709: +-DDMM+-DDDMM, with optional seconds.
            if let m = f[1].wholeMatch(of: #/([+-])(\d\d)(\d\d)(\d\d)?([+-])(\d\d\d)(\d\d)(\d\d)?/#) {
                func degrees(_ sign: Substring, _ d: Substring, _ m: Substring, _ s: Substring?) -> Double {
                    (sign == "-" ? -1 : 1) * (Double(d)! + Double(m)! / 60 + (s.flatMap { Double($0) } ?? 0) / 3600)
                }
                found = Place(latitude: degrees(m.1, m.2, m.3, m.4), longitude: degrees(m.5, m.6, m.7, m.8))
            }
            break
        }
        cache[timeZone.identifier] = .some(found)
        return found
    }
}

private func sind(_ d: Double) -> Double { sin(d * .pi / 180) }
private func cosd(_ d: Double) -> Double { cos(d * .pi / 180) }

/// Apparent path of the sun for one civil day (sunrise equation, accurate to a
/// minute or two).
struct Sun {
    enum Day: Equatable {
        case normal(rise: Date, set: Date)
        case alwaysUp, alwaysDown
    }

    /// Altitude of the center when the upper limb touches the horizon,
    /// refraction included.
    static let horizon = -0.833

    private let transit: Date
    private let latitude: Double
    private let sinDecl: Double
    private var cosDecl: Double { (1 - sinDecl * sinDecl).squareRoot() }

    /// Civil day containing `date`.
    init(on date: Date, at place: Place, in timeZone: TimeZone) {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = timeZone
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        var c = local.dateComponents([.year, .month, .day], from: date)
        c.hour = 12
        let j2000 = 946_728_000.0  // January 1, 2000, 12:00 UTC
        let n = ((utc.date(from: c)!.timeIntervalSince1970 - j2000) / 86_400).rounded()

        let mean = n - place.longitude / 360
        let m = 357.5291 + 0.98560028 * mean
        let center = 1.9148 * sind(m) + 0.02 * sind(2 * m) + 0.0003 * sind(3 * m)
        let lambda = m + center + 180 + 102.9372
        let days = mean + 0.0053 * sind(m) - 0.0069 * sind(2 * lambda)
        transit = Date(timeIntervalSince1970: j2000 + days * 86_400)
        latitude = place.latitude
        sinDecl = sind(lambda) * sind(23.44)
    }

    var day: Day {
        let cosHour = (sind(Self.horizon) - sind(latitude) * sinDecl) / (cosd(latitude) * cosDecl)
        if cosHour < -1 { return .alwaysUp }
        if cosHour > 1 { return .alwaysDown }
        let half = acos(cosHour) / (2 * .pi) * 86_400
        return .normal(rise: transit - half, set: transit + half)
    }

    /// Altitude of the sun's center, in degrees.
    func altitude(at date: Date) -> Double {
        let hour = date.timeIntervalSince(transit) / 86_400 * 360
        let sine = sind(latitude) * sinDecl + cosd(latitude) * cosDecl * cosd(hour)
        return asin(min(max(sine, -1), 1)) * 180 / .pi
    }
}

extension SkyDisplay {
    /// Fills in daylight and twilight. A 24-hour dial shows the whole civil day.
    /// On the 12-hour dial each position stands for two moments, so only the
    /// next twelve hours are drawn.
    mutating func addSun(at now: Date, place: Place, timeZone: TimeZone, layout: DialLayout, twilight showsTwilight: Bool) {
        func position(_ date: Date) -> Double { layout.position(dayFraction(of: date, in: timeZone)) }
        func turns(_ from: Date, _ to: Date) -> Double { to.timeIntervalSince(from) / 86_400 * layout.speed }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let today = Sun(on: now, at: place, in: timeZone)
        let start = layout == .twelve ? now : calendar.startOfDay(for: now)
        let end = start + 86_400 / layout.speed

        switch today.day {
        case .alwaysUp:
            daylight = [Arc(start: 0, length: 1)]
        case .alwaysDown:
            break
        case let .normal(rise, set) where layout != .twelve:
            daylight = [Arc(start: position(rise), length: turns(rise, set), marksStart: true, marksEnd: true)]
        case .normal:
            for offset in -1...1 {
                let other = Sun(on: now + Double(offset) * 86_400, at: place, in: timeZone)
                guard case let .normal(rise, set) = other.day else { continue }
                let from = max(rise, start), to = min(set, end)
                guard from < to else { continue }
                daylight.append(Arc(start: position(from), length: turns(from, to), marksStart: from == rise, marksEnd: to == set))
            }
        }

        guard showsTwilight else { return }
        // Down to 12 degrees below the horizon (end of nautical twilight), in
        // steps of 5 minutes.
        let step = 300.0
        for t in stride(from: start, to: end, by: step) {
            let depth = (Sun.horizon - today.altitude(at: t + step / 2)) / (12 + Sun.horizon)
            if depth > 0, depth < 1 {
                twilight.append(Glow(start: position(t), length: turns(t, t + step), strength: 1 - depth))
            }
        }
    }
}

enum Moon {
    /// 0 = new, 0.25 = first quarter, 0.5 = full, 0.75 = last quarter.
    /// Elongation with its main periodic terms (Meeus, ch. 48).
    static func phase(at date: Date) -> Double {
        let t = (date.timeIntervalSince1970 - 946_728_000) / 86_400 / 36_525
        let d = 297.8501921 + 445_267.1114034 * t
        let m = 357.5291092 + 35_999.0502909 * t
        let mp = 134.9633964 + 477_198.8675055 * t
        let elongation = d + 6.289 * sind(mp) - 2.100 * sind(m) + 1.274 * sind(2 * d - mp)
            + 0.658 * sind(2 * d) + 0.214 * sind(2 * mp) + 0.110 * sind(d)
        let turns = elongation / 360
        return turns - turns.rounded(.down)
    }

    static func illumination(_ phase: Double) -> Double { (1 - cos(phase * 2 * .pi)) / 2 }

    /// Index from 0 (new) to 7 (waning crescent). The four principal phases
    /// only last about a day.
    static func nameIndex(_ phase: Double) -> Int {
        let quarter = (phase * 4).rounded()
        if abs(phase - quarter / 4) < 0.017 { return Int(quarter) % 4 * 2 }
        return Int(phase * 4) * 2 + 1
    }
}
