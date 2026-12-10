import Foundation
import Speech
import AVFoundation

/// Stemcommando's zoals "voeg paspoort toe" of "vink oplader af" via Apple's spraakherkenning (on-device waar mogelijk).
@MainActor
final class VoiceCommandService: ObservableObject {
    enum Command: Equatable { case add(String), check(String), remove(String) }

    @Published var transcript = ""
    @Published var isListening = false
    @Published var errorMessage: String?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "nl-NL"))
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    func start() async {
        let speechStatus = await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { cont.resume(returning: $0) }
        }
        guard speechStatus == .authorized else { errorMessage = "Geef Packr toegang tot spraakherkenning in Instellingen."; return }
        guard await AVAudioApplication.requestRecordPermission() else { errorMessage = "Geef Packr toegang tot de microfoon in Instellingen."; return }
        guard let recognizer, recognizer.isAvailable else { errorMessage = "Spraakherkenning is nu niet beschikbaar."; return }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            if recognizer.supportsOnDeviceRecognition { request.requiresOnDeviceRecognition = true }
            self.request = request

            let input = audioEngine.inputNode
            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0)) { buffer, _ in
                request.append(buffer)
            }
            audioEngine.prepare()
            try audioEngine.start()
            transcript = ""
            isListening = true

            task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor in
                    guard let self else { return }
                    if let result { self.transcript = result.bestTranscription.formattedString }
                    if error != nil || result?.isFinal == true { self.stop() }
                }
            }
        } catch {
            errorMessage = "Kon de microfoon niet starten."
            stop()
        }
    }

    func stop() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        isListening = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Zet een zin om in een commando. Ondersteunt o.a. "voeg X toe", "zet X erbij", "vink X af", "verwijder X".
    static func parse(_ text: String) -> Command? {
        var t = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        guard !t.isEmpty else { return nil }
        func strip(_ prefixes: [String], _ suffixes: [String]) -> String? {
            guard let p = prefixes.first(where: { t.hasPrefix($0) }) else { return nil }
            var rest = String(t.dropFirst(p.count))
            if let s = suffixes.first(where: { rest.hasSuffix($0) }) { rest = String(rest.dropLast(s.count)) }
            rest = rest.trimmingCharacters(in: .whitespaces)
            for article in ["een ", "de ", "het ", "mijn "] where rest.hasPrefix(article) { rest = String(rest.dropFirst(article.count)) }
            return rest.isEmpty ? nil : rest.prefix(1).uppercased() + rest.dropFirst()
        }
        if let name = strip(["voeg ", "zet "], [" toe", " erbij", " op de lijst"]) { return .add(name) }
        if let name = strip(["vink ", "ik heb "], [" af", " ingepakt", " aan"]) { return .check(name) }
        if let name = strip(["verwijder ", "haal "], [" weg", " eraf"]) { return .remove(name) }
        t = t.prefix(1).uppercased() + t.dropFirst()
        return .add(t)
    }
}
