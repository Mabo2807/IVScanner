import Foundation
import Vision
import CoreMedia
import ReplayKit

/// Dünner Wrapper um Vision-Texterkennung, optimiert für das
/// 50-MB-Speicherlimit der Broadcast Extension.
final class TextScanner {

    /// Führt OCR auf einem Frame aus und liefert Tokens mit Position.
    func recognize(pixelBuffer: CVPixelBuffer,
                   orientation: CGImagePropertyOrientation) -> [OCRToken] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .fast          // reicht für die großen PoGo-Zahlen
        request.recognitionLanguages = ["de-DE"]
        request.usesLanguageCorrection = false    // "Dragoran" soll kein Wörterbuchwort werden

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer,
                                            orientation: orientation)
        do {
            try handler.perform([request])
        } catch {
            return []
        }

        guard let observations = request.results else { return [] }
        return observations.compactMap { obs in
            guard let candidate = obs.topCandidates(1).first else { return nil }
            return OCRToken(text: candidate.string, box: obs.boundingBox)
        }
    }

    /// Liest die Bildorientierung aus dem ReplayKit-SampleBuffer.
    static func orientation(of sampleBuffer: CMSampleBuffer) -> CGImagePropertyOrientation {
        guard let raw = CMGetAttachment(sampleBuffer,
                                        key: RPVideoSampleOrientationKey as CFString,
                                        attachmentModeOut: nil) as? NSNumber,
              let o = CGImagePropertyOrientation(rawValue: raw.uint32Value)
        else { return .up }
        return o
    }
}
