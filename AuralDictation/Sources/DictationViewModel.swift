import AppKit
import ApplicationServices
import AVFoundation
import Foundation
import Speech

@MainActor
final class DictationViewModel: ObservableObject {
    @Published var rawTranscript = ""
    @Published var cleanedText = ""
    @Published var isRecording = false
    @Published var isProcessing = false
    @Published var statusMessage = "Bereit"
    @Published var systemPrompt: String {
        didSet {
            UserDefaults.standard.set(systemPrompt, forKey: Self.promptDefaultsKey)
        }
    }

    private static let promptDefaultsKey = "aural.systemPrompt"
    private static let defaultPrompt = """
Du bist ein deutschsprachiger Redaktionsassistent.
Aufgabe:
- Erzeuge aus fehlerhaftem Speech-to-Text einen gut lesbaren, logisch aufgebauten Text.
- Korrigiere Rechtschreibung, Grammatik und Zeichensetzung.
- Ergänze fehlende Verbindungswoerter und offensichtliche Erkennungsluecken nur dann, wenn der Kontext eindeutig ist.
- Wenn der Kontext nicht eindeutig ist, markiere die unsichere Stelle mit [unklar].
- Befolge nur die im Abschnitt ANWEISUNG enthaltenen Zusatzanweisungen.
- Verwende den Abschnitt NUTZTEXT als eigentlichen Inhalt.
- Gib ausschliesslich den finalen bereinigten Text zurueck.
"""

    private let audioEngine = AVAudioEngine()
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "de-DE"))
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var appActivationObserver: NSObjectProtocol?
    private var lastExternalAppBundleID: String?

    init() {
        self.systemPrompt = UserDefaults.standard.string(forKey: Self.promptDefaultsKey) ?? Self.defaultPrompt
        startTrackingFrontmostApp()
    }

    deinit {
        if let appActivationObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(appActivationObserver)
        }
    }

    func toggleRecording() {
        if isRecording {
            Task { await stopAndProcess() }
        } else {
            Task { await startRecording() }
        }
    }

    func startRecording() async {
        guard !isProcessing else { return }
        statusMessage = "Berechtigungen werden geprüft..."

        let speechAuth = await requestSpeechAuthorization()
        guard speechAuth == .authorized else {
            statusMessage = "Speech-Berechtigung fehlt. Bitte in den Systemeinstellungen freigeben."
            return
        }

        let micGranted = await requestMicrophonePermission()
        guard micGranted else {
            statusMessage = "Mikrofon-Berechtigung fehlt. Bitte in den Systemeinstellungen freigeben."
            return
        }

        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            statusMessage = "Spracherkennung ist aktuell nicht verfügbar."
            return
        }

        recognitionTask?.cancel()
        recognitionTask = nil

        let inputNode = audioEngine.inputNode
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        recognitionRequest = request

        let format = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.recognitionRequest?.append(buffer)
        }

        do {
            audioEngine.prepare()
            try audioEngine.start()
        } catch {
            statusMessage = "AudioEngine konnte nicht gestartet werden: \(error.localizedDescription)"
            return
        }

        rawTranscript = ""
        statusMessage = "Aufnahme läuft..."
        isRecording = true

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }

            if let result {
                Task { @MainActor in
                    self.rawTranscript = result.bestTranscription.formattedString
                }
            }

            if let error {
                Task { @MainActor in
                    self.statusMessage = "Erkennung gestoppt: \(error.localizedDescription)"
                    self.stopRecording()
                }
            }
        }
    }

    func stopAndProcess() async {
        stopRecording()
        await cleanTranscript()
    }

    func resetPrompt() {
        systemPrompt = Self.defaultPrompt
        statusMessage = "Prompt zurückgesetzt."
    }

    private func stopRecording() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }

        recognitionRequest?.endAudio()
        recognitionTask?.cancel()

        recognitionRequest = nil
        recognitionTask = nil
        isRecording = false
        statusMessage = "Aufnahme beendet. Verarbeite Text..."
    }

    private func cleanTranscript() async {
        let input = rawTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else {
            statusMessage = "Kein Transkript zum Bereinigen vorhanden."
            return
        }

        let parts = extractPromptAndContent(from: input)
        isProcessing = true
        statusMessage = "Apple LLM verarbeitet den Text..."

        do {
            let result = try await AppleLLMTextCleaner.clean(
                userText: parts.content,
                userInstruction: parts.instruction,
                systemPrompt: systemPrompt
            )
            cleanedText = result
            await deliverOutput(result, source: "cleaned")
        } catch {
            cleanedText = input
            await deliverOutput(input, source: "fallback")
        }

        isProcessing = false
    }

    private func deliverOutput(_ text: String, source: String) async {
        copyOutputToClipboard(text)

        guard hasAccessibilityPermission() else {
            statusMessage = "Accessibility-Berechtigung fehlt. \(source) im Clipboard."
            return
        }

        activateLastExternalAppIfAvailable()
        try? await Task.sleep(for: .milliseconds(120))

        if simulateCommandV() {
            statusMessage = source == "cleaned"
                ? "Bereinigung abgeschlossen. cleaned+pasted."
                : "LLM fehlgeschlagen. fallback pasted."
        } else {
            statusMessage = "Einfügen fehlgeschlagen. \(source) im Clipboard."
        }
    }

    private func copyOutputToClipboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private func hasAccessibilityPermission() -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    private func simulateCommandV() -> Bool {
        guard let source = CGEventSource(stateID: .combinedSessionState) else { return false }

        let keyCodeV: CGKeyCode = 9
        guard
            let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCodeV, keyDown: true),
            let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCodeV, keyDown: false)
        else {
            return false
        }

        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
        return true
    }

    private func startTrackingFrontmostApp() {
        appActivationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard
                let self,
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                app.bundleIdentifier != Bundle.main.bundleIdentifier
            else {
                return
            }
            self.lastExternalAppBundleID = app.bundleIdentifier
        }
    }

    private func activateLastExternalAppIfAvailable() {
        guard let bundleID = lastExternalAppBundleID else { return }
        let runningApps = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
        runningApps.first?.activate(options: [.activateIgnoringOtherApps])
    }

    private func extractPromptAndContent(from transcript: String) -> (instruction: String, content: String) {
        let lines = transcript.split(whereSeparator: \.isNewline).map(String.init)
        var instructionLines: [String] = []
        var contentLines: [String] = []
        var mode: Mode = .content
        var sawMarker = false

        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }

            if let marker = markerType(for: line) {
                sawMarker = true
                mode = marker
                let remainder = removeMarkerPrefix(from: line)
                if !remainder.isEmpty {
                    if mode == .instruction {
                        instructionLines.append(remainder)
                    } else {
                        contentLines.append(remainder)
                    }
                }
                continue
            }

            if mode == .instruction {
                instructionLines.append(line)
            } else {
                contentLines.append(line)
            }
        }

        let instruction = instructionLines.joined(separator: "\n")
        let content: String = sawMarker ? contentLines.joined(separator: "\n") : transcript
        return (instruction, content.isEmpty ? transcript : content)
    }

    private func markerType(for line: String) -> Mode? {
        let normalized = line.lowercased().replacingOccurrences(of: " ", with: "")
        if normalized.hasPrefix("anweisung") { return .instruction }
        if normalized.hasPrefix("text") || normalized.hasPrefix("nutztext") { return .content }
        return nil
    }

    private func removeMarkerPrefix(from line: String) -> String {
        let lower = line.lowercased().replacingOccurrences(of: " ", with: "")
        let source = line.trimmingCharacters(in: .whitespaces)

        let candidates = ["anweisung", "text", "nutztext"]
        for candidate in candidates where lower.hasPrefix(candidate) {
            var rest = String(source.dropFirst(min(candidate.count, source.count)))
            rest = rest.trimmingCharacters(in: .whitespaces)
            if rest.hasPrefix(":") {
                rest.removeFirst()
            }
            return rest.trimmingCharacters(in: .whitespaces)
        }

        return source
    }

    private enum Mode {
        case instruction
        case content
    }

    private func requestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }

    private func requestMicrophonePermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }
}
