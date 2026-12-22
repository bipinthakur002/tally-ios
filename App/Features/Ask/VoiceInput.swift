import AVFoundation
import Observation
import Speech

/// Push-to-talk voice questions. Recognition runs on the device whenever the
/// language supports it, so the audio never leaves the phone.
@MainActor
@Observable
final class VoiceInput {
    var transcript = ""
    var isListening = false
    var error: String?

    private let recognizer = SFSpeechRecognizer(locale: .current)
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private let synthesizer = AVSpeechSynthesizer()

    func toggle() async {
        if isListening { stop() } else { await start() }
    }

    private func start() async {
        error = nil
        guard await Self.authorize() else {
            error = "Allow microphone and speech access for Tally in Settings, then try again."
            return
        }
        guard let recognizer, recognizer.isAvailable else {
            error = "Speech recognition isn't available right now."
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
            self.request = request

            let input = engine.inputNode
            input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0)) { buffer, _ in
                request.append(buffer)
            }
            engine.prepare()
            try engine.start()

            transcript = ""
            isListening = true
            task = recognizer.recognitionTask(with: request) { [weak self] result, taskError in
                Task { @MainActor in
                    // Ignore callbacks that arrive after the person already stopped.
                    guard let self, self.isListening else { return }
                    if let result { self.transcript = result.bestTranscription.formattedString }
                    if taskError != nil, self.transcript.isEmpty {
                        self.error = "Couldn't recognise speech. Check the microphone and try again."
                    }
                    if taskError != nil || result?.isFinal == true { self.stop() }
                }
            }
        } catch {
            self.error = "Couldn't start the microphone."
            stop()
        }
    }

    func stop() {
        let wasListening = isListening
        guard wasListening || engine.isRunning else { return }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        isListening = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        if wasListening, transcript.isEmpty, error == nil {
            error = "I didn't hear anything. Tap the mic and try again."
        }
    }

    func speak(_ text: String) {
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        synthesizer.speak(AVSpeechUtterance(string: text))
    }

    private static func authorize() async -> Bool {
        let speech = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }
}
