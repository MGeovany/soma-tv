import Foundation
import Speech
import AVFoundation

/// On-device (where supported) speech-to-text using Apple's Speech framework.
/// Publishes a live transcript so a view can mirror it into a text field and
/// then send it to the TV. Native only — no third-party dependencies.
@MainActor
final class SpeechDictator: ObservableObject {
    @Published private(set) var isRecording = false
    @Published private(set) var transcript = ""
    @Published private(set) var errorMessage: String?

    private let recognizer: SFSpeechRecognizer?
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    init() {
        recognizer = SFSpeechRecognizer(locale: Locale.current)
            ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    }

    /// Whether speech recognition exists for the current locale.
    var isSupported: Bool { recognizer != nil }

    func toggle() {
        isRecording ? stop() : start()
    }

    func start() {
        guard let recognizer, recognizer.isAvailable else {
            errorMessage = "Speech recognition is unavailable."
            return
        }
        errorMessage = nil
        transcript = ""

        requestAuthorization { [weak self] granted in
            guard let self else { return }
            guard granted else {
                self.errorMessage = "Allow microphone and speech access in Settings."
                return
            }
            do {
                try self.beginSession()
            } catch {
                let message = error.localizedDescription
                self.stop()
                self.errorMessage = message
            }
        }
    }

    func stop() {
        guard isRecording || task != nil || request != nil else { return }
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        task = nil
        request = nil
        isRecording = false

        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    // MARK: - Private

    private func requestAuthorization(_ completion: @escaping (Bool) -> Void) {
        SFSpeechRecognizer.requestAuthorization { status in
            let speechOK = status == .authorized
            #if os(iOS)
            AVAudioSession.sharedInstance().requestRecordPermission { micOK in
                Task { @MainActor in completion(speechOK && micOK) }
            }
            #else
            // On macOS the microphone prompt is presented by the system on first use.
            Task { @MainActor in completion(speechOK) }
            #endif
        }
    }

    private func beginSession() throws {
        task?.cancel()
        task = nil

        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)
        #endif

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if recognizer?.supportsOnDeviceRecognition == true {
            request.requiresOnDeviceRecognition = true
        }
        self.request = request

        let input = audioEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }

        audioEngine.prepare()
        try audioEngine.start()
        isRecording = true

        task = recognizer?.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self else { return }
                if let result {
                    self.transcript = result.bestTranscription.formattedString
                    if result.isFinal { self.stop() }
                }
                if let error, self.isRecording {
                    self.errorMessage = error.localizedDescription
                    self.stop()
                }
            }
        }
    }
}
