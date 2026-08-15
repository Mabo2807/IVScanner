import ReplayKit
import UserNotifications
import CoreMedia

/// Empfängt jeden Bildschirm-Frame, solange der Broadcast läuft.
/// Pipeline: Frame-Gate (1/s) → Vision-OCR → Parser → IV-Rechner → lokale Notification.
class SampleHandler: RPBroadcastSampleHandler {

    private let scanner = TextScanner()
    private var lastAnalysis = Date.distantPast
    private var lastSignature = ""
    private var lastNotified = Date.distantPast
    private var isProcessing = false

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        lastSignature = ""
    }

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer,
                                      with sampleBufferType: RPSampleBufferType) {
        guard sampleBufferType == .video else { return }

        // Nur ~1 Frame pro Sekunde anfassen – schont CPU und das 50-MB-Limit.
        let now = Date()
        guard !isProcessing,
              now.timeIntervalSince(lastAnalysis) >= AppConstants.analysisInterval,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer)
        else { return }

        lastAnalysis = now
        isProcessing = true
        defer { isProcessing = false }

        autoreleasepool {
            let orientation = TextScanner.orientation(of: sampleBuffer)
            let tokens = scanner.recognize(pixelBuffer: pixelBuffer, orientation: orientation)
            guard let reading = ScanParser.parse(tokens) else { return }
            handle(reading)
        }
    }

    // MARK: - Auswertung

    private func handle(_ reading: ScreenReading) {
        switch reading {

        case .encounter:
            // Wilde Begegnung: nur WP sichtbar, Spezies unbekannt.
            // Exakte IVs gibt's erst auf dem Status-Screen nach dem Fang.
            // (Ausbaustufe 1b: Spezies per CoreML-Bilderkennung → Range schon hier.)
            return

        case .detail(let rawName, let cp, let hp, let dust):
            guard let base = BaseStatsDB.shared.lookup(rawName) else {
                notifyOnce(signature: "unknown-\(cp)-\(hp)",
                           title: "Spezies nicht erkannt",
                           body: "»\(rawName)« ist nicht in den Basiswerten (Spitzname? BaseStats.json aktualisieren).")
                return
            }

            let combos = IVCalculator.solve(cp: cp, hp: hp, dust: dust, base: base)
            guard let summary = IVCalculator.summarize(combos) else {
                notifyOnce(signature: "nocombo-\(base.de)-\(cp)-\(hp)",
                           title: "\(base.de): keine Kombi gefunden",
                           body: "WP \(cp) · KP \(hp) passt nicht – Screen nochmal ruhig anzeigen.")
                return
            }

            let title: String
            let body: String
            if combos.count == 1 {
                title = "\(base.de) – \(summary.best.percent) % (\(summary.best.short))"
                body = "WP \(cp) · KP \(hp) · Level \(summary.best.levelText)"
            } else {
                title = "\(base.de) – \(summary.min)–\(summary.max) %"
                body = "WP \(cp) · KP \(hp) · \(combos.count) mögliche Kombis – Bewertung öffnen für exakt"
            }

            notifyOnce(signature: "\(base.de)-\(cp)-\(hp)", title: title, body: body)

            ScanStore.append(ScanResult(date: Date(),
                                        name: base.de,
                                        cp: cp,
                                        hp: hp,
                                        percentMin: summary.min,
                                        percentMax: summary.max,
                                        bestCombo: "\(summary.best.short) · Lvl \(summary.best.levelText)",
                                        comboCount: combos.count))
        }
    }

    // MARK: - Notification mit Dedupe

    private func notifyOnce(signature: String, title: String, body: String) {
        let now = Date()
        if signature == lastSignature,
           now.timeIntervalSince(lastNotified) < AppConstants.dedupeCooldown {
            return  // dasselbe Pokémon liegt noch auf dem Schirm → nicht spammen
        }
        lastSignature = signature
        lastNotified = now

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = nil
        content.interruptionLevel = .timeSensitive  // wird ohne Entitlement still zu .active

        let request = UNNotificationRequest(identifier: UUID().uuidString,
                                            content: content,
                                            trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
