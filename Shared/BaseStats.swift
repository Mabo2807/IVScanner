import Foundation

/// Basiswerte einer Spezies aus dem Game Master.
struct BaseStats: Codable {
    let id: Int
    let de: String
    let en: String
    let atk: Int
    let def: Int
    let sta: Int
}

private struct BaseStatsFile: Codable {
    let entries: [BaseStats]
}

/// Lädt BaseStats.json aus dem Bundle und erlaubt fehlertolerante Suche
/// nach dem per OCR gelesenen (deutschen) Namen.
final class BaseStatsDB {
    static let shared = BaseStatsDB()

    private var byName: [String: BaseStats] = [:]

    private init() {
        guard let url = Bundle.main.url(forResource: "BaseStats", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(BaseStatsFile.self, from: data)
        else { return }

        for e in file.entries {
            byName[Self.normalize(e.de)] = e
            byName[Self.normalize(e.en)] = e
        }
    }

    /// Entfernt Geschlechtssymbole, Satzzeichen etc. und lowercased.
    static func normalize(_ raw: String) -> String {
        raw.lowercased()
            .replacingOccurrences(of: "♂", with: "")
            .replacingOccurrences(of: "♀", with: "")
            .filter { $0.isLetter }
    }

    /// Exakter Treffer, sonst kleinste Levenshtein-Distanz (max. 2 Fehler).
    /// Fängt typische OCR-Verleser ab (z.B. "Dragorau" statt "Dragoran").
    func lookup(_ ocrName: String) -> BaseStats? {
        let n = Self.normalize(ocrName)
        guard n.count >= 3 else { return nil }
        if let hit = byName[n] { return hit }

        var best: (BaseStats, Int)? = nil
        for (key, stats) in byName {
            guard abs(key.count - n.count) <= 2 else { continue }
            let d = Self.levenshtein(key, n)
            if d <= 2, d < (best?.1 ?? Int.max) {
                best = (stats, d)
            }
        }
        return best?.0
    }

    private static func levenshtein(_ a: String, _ b: String) -> Int {
        let aa = Array(a), bb = Array(b)
        var prev = Array(0...bb.count)
        var cur = [Int](repeating: 0, count: bb.count + 1)
        for i in 1...max(aa.count, 1) where !aa.isEmpty {
            cur[0] = i
            for j in 1...bb.count {
                let cost = aa[i - 1] == bb[j - 1] ? 0 : 1
                cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
            }
            swap(&prev, &cur)
        }
        return bb.isEmpty ? aa.count : prev[bb.count]
    }
}
