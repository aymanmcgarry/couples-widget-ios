import Foundation
import SensitiveContentAnalysis

struct AppleChecker: PhotoChecker {
    var isOn: Bool { SCSensitivityAnalyzer().analysisPolicy != .disabled }

    func isSensitive(_ file: URL) async throws -> Bool {
        try await SCSensitivityAnalyzer().analyzeImage(at: file).isSensitive
    }
}
