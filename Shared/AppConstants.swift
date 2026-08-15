import Foundation

/// Zentrale IDs – müssen zu project.yml passen!
enum AppConstants {
    /// App Group für Datenaustausch App <-> Extension
    static let appGroup = "group.de.maxborchers.ivscanner"          // <-- ANGEPASST

    /// Bundle-ID der Broadcast Extension.
    /// Muss die App-ID + "." als Praefix haben, sonst verweigert iOS die
    /// Installation. Identisch mit PRODUCT_BUNDLE_IDENTIFIER in project.yml.
    static let broadcastExtensionBundleId = "de.maxborchers.IVScanner.Broadcast"

    /// Mindestabstand zwischen zwei Benachrichtigungen zum selben Pokémon
    static let dedupeCooldown: TimeInterval = 25

    /// Frames pro Sekunde, die analysiert werden (1 reicht völlig)
    static let analysisInterval: TimeInterval = 1.0
}
