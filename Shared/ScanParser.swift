import Foundation
import CoreGraphics

/// Ein erkanntes Textstück mit normalisierter Position.
/// Achtung Vision-Koordinaten: Ursprung unten links, y=1 ist OBEN.
struct OCRToken {
    let text: String
    let box: CGRect
}

/// Was auf dem Bildschirm erkannt wurde.
enum ScreenReading {
    /// Wilde Begegnung: nur WP sichtbar, Spezies unbekannt (Bilderkennung = Ausbaustufe).
    case encounter(cp: Int)
    /// Status-Screen eines gefangenen Pokémon: hier ist alles da.
    case detail(rawName: String, cp: Int, hpMax: Int, dust: Int?)
}

enum ScanParser {

    static func parse(_ tokens: [OCRToken]) -> ScreenReading? {
        // 1) WP im oberen Bildschirmbereich finden ("WP2387", "WP 2.387", OCR liest
        //    das kleine WP gern auch als VP/MP)
        var cp: Int?
        for t in tokens where t.box.midY > 0.70 {
            if let value = firstNumber(after: "[WVM]P", in: t.text) {
                cp = value
                break
            }
        }
        guard let cpValue = cp, cpValue >= 10, cpValue <= 9999 else { return nil }

        // 2) KP-Zeile suchen ("KP 156/156") – nur auf dem Status-Screen vorhanden
        var hpMax: Int?
        for t in tokens {
            if let m = match(t.text, pattern: "KP\\s*([0-9]+)\\s*/\\s*([0-9]+)") {
                hpMax = Int(m[1])   // Maximal-KP verwenden
                break
            }
        }

        guard let hp = hpMax else {
            return .encounter(cp: cpValue)
        }

        // 3) Sternenstaub: Zahl im unteren Drittel, die exakt einer Staub-Stufe entspricht.
        //    (Filtert die Bonbon-Anzahl daneben automatisch raus.)
        var dust: Int?
        for t in tokens where t.box.midY < 0.38 {
            let digits = Int(t.text.filter(\.isNumber)) ?? -1
            if IVCalculator.knownDustValues.contains(digits) {
                dust = digits
                break
            }
        }

        // 4) Name: größter Buchstaben-Token im mittleren Band (unter dem Bild, über KP)
        var name = ""
        var bestHeight: CGFloat = 0
        for t in tokens where t.box.midY > 0.40 && t.box.midY < 0.68 {
            let letters = t.text.filter { $0.isLetter || $0 == " " }
                .trimmingCharacters(in: .whitespaces)
            guard letters.count >= 3, !letters.uppercased().hasPrefix("KP") else { continue }
            if t.box.height > bestHeight {
                bestHeight = t.box.height
                name = letters
            }
        }

        return .detail(rawName: name, cp: cpValue, hpMax: hp, dust: dust)
    }

    // MARK: - Regex-Helfer

    /// Findet z.B. in "WP2.387" die Zahl 2387.
    private static func firstNumber(after prefix: String, in text: String) -> Int? {
        guard let m = match(text.uppercased(), pattern: prefix + "\\s*([0-9][0-9.,]*)")
        else { return nil }
        return Int(m[1].filter(\.isNumber))
    }

    /// NSRegularExpression-Wrapper: liefert [Gesamttreffer, Gruppe1, Gruppe2, ...]
    private static func match(_ text: String, pattern: String) -> [String]? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))
        else { return nil }
        return (0..<m.numberOfRanges).compactMap { i in
            Range(m.range(at: i), in: text).map { String(text[$0]) }
        }
    }
}
