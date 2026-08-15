import Foundation

/// Eine mögliche IV-Kombination.
struct IVCombo {
    let level: Double
    let atk: Int
    let def: Int
    let sta: Int

    var percent: Int {
        Int((Double(atk + def + sta) / 45.0 * 100).rounded())
    }
    var short: String { "\(atk)/\(def)/\(sta)" }
    var levelText: String {
        level == level.rounded() ? String(Int(level)) : String(format: "%.1f", level)
    }
}

enum IVCalculator {

    // MARK: CPM-Tabelle (Combat Power Multiplier), Level 1.0 bis 40.0 in 0.5-Schritten.
    // Community-bekannte Werte aus dem Game Master.
    private static let cpmBase: [Double] = [
        0.094, 0.1351374318, 0.16639787, 0.192650919, 0.21573247, 0.2365726613,
        0.25572005, 0.2735303812, 0.29024988, 0.3060573775, 0.3210876, 0.3354450362,
        0.34921268, 0.3624577511, 0.3752356, 0.3875924064, 0.39956728, 0.4111935514,
        0.4225, 0.4329264091, 0.44310755, 0.4530599591, 0.4627984, 0.472336093,
        0.48168495, 0.4903764871, 0.49985844, 0.508701765, 0.51739395, 0.5259425113,
        0.5343543, 0.5426357375, 0.5507927, 0.5588305862, 0.5667545, 0.5745691333,
        0.5822789, 0.5898879072, 0.5974, 0.6048236651, 0.6121573, 0.6194041216,
        0.6265671, 0.6336491432, 0.64065295, 0.6475809666, 0.65443563, 0.6612192524,
        0.667934, 0.6745818959, 0.6811649, 0.6876849038, 0.69414365, 0.700538673,
        0.7068842, 0.7131691091, 0.7193991, 0.7255756136, 0.7317, 0.7347410093,
        0.7377695, 0.7407855938, 0.74378943, 0.7467812109, 0.74976104, 0.7527290867,
        0.75568551, 0.7586303683, 0.76156384, 0.7644860647, 0.76739717, 0.7702972656,
        0.7731865, 0.7760649616, 0.77893275, 0.7817900548, 0.784637, 0.7874736075,
        0.7903
    ]

    /// CPM inkl. Level > 40 (ab 41: +0.0025 pro halbem Level, bis 51).
    private static let cpmTable: [Double] = {
        var t = cpmBase                 // Index 0 = Level 1.0 ... Index 78 = Level 40.0
        t.append(0.792803968)           // 40.5
        var v = 0.79530001              // 41.0
        while t.count < 101 {           // bis Level 51.0
            t.append(v)
            v += 0.0025
        }
        return t
    }()

    static func cpm(for level: Double) -> Double {
        let idx = Int(((level - 1.0) * 2.0).rounded())
        guard idx >= 0, idx < cpmTable.count else { return cpmTable.last! }
        return cpmTable[idx]
    }

    // MARK: Sternenstaub-Kosten → mögliche Levelbereiche
    private static let dustTiers: [Int: ClosedRange<Double>] = [
        200: 1...2.5, 400: 3...4.5, 600: 5...6.5, 800: 7...8.5,
        1000: 9...10.5, 1300: 11...12.5, 1600: 13...14.5, 1900: 15...16.5,
        2200: 17...18.5, 2500: 19...20.5, 3000: 21...22.5, 3500: 23...24.5,
        4000: 25...26.5, 4500: 27...28.5, 5000: 29...30.5, 6000: 31...32.5,
        7000: 33...34.5, 8000: 35...36.5, 9000: 37...38.5, 10000: 39...40
    ]

    static let knownDustValues = Set(dustTiers.keys)

    private static func levels(in range: ClosedRange<Double>) -> [Double] {
        stride(from: range.lowerBound, through: range.upperBound, by: 0.5).map { $0 }
    }

    // MARK: Kernformeln
    private static func computedCP(base: BaseStats, a: Int, d: Int, s: Int, m: Double) -> Int {
        let raw = Double(base.atk + a)
            * (Double(base.def + d)).squareRoot()
            * (Double(base.sta + s)).squareRoot()
            * m * m / 10.0
        return max(10, Int(raw.rounded(.down)))
    }

    private static func computedHP(base: BaseStats, s: Int, m: Double) -> Int {
        max(10, Int((Double(base.sta + s) * m).rounded(.down)))
    }

    // MARK: Öffentliche API

    /// Löst WP + KP (+ optional Sternenstaub) zu allen passenden IV-Kombis auf.
    /// Ohne Staub werden alle Level 1–40 geprüft (dauert <100 ms).
    static func solve(cp: Int, hp: Int, dust: Int?, base: BaseStats) -> [IVCombo] {
        let candidateLevels: [Double]
        if let dust, let range = dustTiers[dust] {
            candidateLevels = levels(in: range)
        } else {
            candidateLevels = levels(in: 1...40)
        }

        var result: [IVCombo] = []
        for lvl in candidateLevels {
            let m = cpm(for: lvl)
            for s in 0...15 {
                guard computedHP(base: base, s: s, m: m) == hp else { continue }
                for a in 0...15 {
                    for d in 0...15 where computedCP(base: base, a: a, d: d, s: s, m: m) == cp {
                        result.append(IVCombo(level: lvl, atk: a, def: d, sta: s))
                    }
                }
            }
        }
        return result
    }

    /// Fasst Kombis zu min/max-Prozent + bester Kombi zusammen.
    static func summarize(_ combos: [IVCombo]) -> (min: Int, max: Int, best: IVCombo)? {
        guard let best = combos.max(by: { $0.percent < $1.percent }) else { return nil }
        let pcts = combos.map(\.percent)
        return (pcts.min()!, pcts.max()!, best)
    }
}
