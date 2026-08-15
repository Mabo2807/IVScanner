import Foundation

/// Ein abgeschlossener Scan, wie er in der App-Historie angezeigt wird.
struct ScanResult: Codable, Identifiable, Equatable {
    var id = UUID()
    let date: Date
    let name: String
    let cp: Int
    let hp: Int?
    let percentMin: Int
    let percentMax: Int
    let bestCombo: String?     // z.B. "15/14/14 · Lvl 30"
    let comboCount: Int

    var percentText: String {
        percentMin == percentMax ? "\(percentMax) %" : "\(percentMin)–\(percentMax) %"
    }
}

/// Kleiner Store auf Basis der App Group – Extension schreibt, App liest.
enum ScanStore {
    private static let key = "scanResults"

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: AppConstants.appGroup)
    }

    static func load() -> [ScanResult] {
        guard let data = defaults?.data(forKey: key),
              let results = try? JSONDecoder().decode([ScanResult].self, from: data)
        else { return [] }
        return results
    }

    static func append(_ result: ScanResult) {
        var all = load()
        all.insert(result, at: 0)
        if all.count > 30 { all = Array(all.prefix(30)) }
        if let data = try? JSONEncoder().encode(all) {
            defaults?.set(data, forKey: key)
        }
    }

    static func clear() {
        defaults?.removeObject(forKey: key)
    }
}
