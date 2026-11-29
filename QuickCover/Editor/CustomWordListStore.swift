import Foundation
import Observation

/// Local-only user dictionary for custom always-mask terms (e.g. own name, company, home compound)
/// and never-mask whitelist terms. Stored solely on device in UserDefaults with zero network sync.
@MainActor
@Observable
final class CustomWordListStore {

    struct Snapshot: Equatable, Sendable {
        let alwaysMaskWords: [String]
        let neverMaskWords: [String]

        static let empty = Snapshot(alwaysMaskWords: [], neverMaskWords: [])

        func isWhitelisted(_ text: String) -> Bool {
            let normalized = text.precomposedStringWithCompatibilityMapping.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !normalized.isEmpty else { return false }
            return neverMaskWords.contains { word in
                let w = word.precomposedStringWithCompatibilityMapping.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                return !w.isEmpty && (normalized == w || normalized.contains(w))
            }
        }
    }

    static let shared = CustomWordListStore()

    private let defaults: UserDefaults
    private let alwaysKey = "privacy.alwaysMaskWords"
    private let neverKey = "privacy.neverMaskWords"

    private(set) var alwaysMaskWords: [String]
    private(set) var neverMaskWords: [String]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.alwaysMaskWords = defaults.stringArray(forKey: alwaysKey) ?? []
        self.neverMaskWords = defaults.stringArray(forKey: neverKey) ?? []
    }

    nonisolated static func snapshot(from defaults: UserDefaults = .standard) -> Snapshot {
        Snapshot(
            alwaysMaskWords: defaults.stringArray(forKey: "privacy.alwaysMaskWords") ?? [],
            neverMaskWords: defaults.stringArray(forKey: "privacy.neverMaskWords") ?? []
        )
    }

    func snapshot() -> Snapshot {
        Snapshot(alwaysMaskWords: alwaysMaskWords, neverMaskWords: neverMaskWords)
    }

    func addAlwaysMask(_ word: String) {
        let cleaned = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, !alwaysMaskWords.contains(where: { $0.caseInsensitiveCompare(cleaned) == .orderedSame }) else { return }
        alwaysMaskWords.insert(cleaned, at: 0)
        defaults.set(alwaysMaskWords, forKey: alwaysKey)
    }

    func removeAlwaysMask(at offsets: IndexSet) {
        for index in offsets.sorted(by: >) where alwaysMaskWords.indices.contains(index) {
            alwaysMaskWords.remove(at: index)
        }
        defaults.set(alwaysMaskWords, forKey: alwaysKey)
    }

    func addNeverMask(_ word: String) {
        let cleaned = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, !neverMaskWords.contains(where: { $0.caseInsensitiveCompare(cleaned) == .orderedSame }) else { return }
        neverMaskWords.insert(cleaned, at: 0)
        defaults.set(neverMaskWords, forKey: neverKey)
    }

    func removeNeverMask(at offsets: IndexSet) {
        for index in offsets.sorted(by: >) where neverMaskWords.indices.contains(index) {
            neverMaskWords.remove(at: index)
        }
        defaults.set(neverMaskWords, forKey: neverKey)
    }
}
