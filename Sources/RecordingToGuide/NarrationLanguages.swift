import Foundation
import Speech

/// The languages this Mac can transcribe on-device.
enum NarrationLanguages {
    struct Language: Identifiable, Hashable {
        /// Locale identifier, such as "en-US".
        let id: String
        let name: String
    }

    static let all: [Language] = SFSpeechRecognizer.supportedLocales()
        .filter { SFSpeechRecognizer(locale: $0)?.supportsOnDeviceRecognition == true }
        .map { locale in
            let name = Locale.current.localizedString(forIdentifier: locale.identifier) ?? locale.identifier
            return Language(id: locale.identifier, name: name)
        }
        .sorted { $0.name < $1.name }

    static func isAvailable(_ identifier: String) -> Bool {
        all.contains { $0.id == identifier }
    }
}
