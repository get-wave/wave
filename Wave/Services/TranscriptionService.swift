import Foundation
import AVFoundation

@MainActor
final class TranscriptionService: NSObject, AVAudioRecorderDelegate {
    private var whisperContext: WhisperContext?
    private let recorder = AudioRecorder()
    private var recordedFile: URL?
    private var onTranscription: ((String) -> Void)?
    private var onError: ((String) -> Void)?

    func loadModel(path: String) async throws {
        whisperContext = try WhisperContext.createContext(path: path)
    }

    func unloadModel() {
        whisperContext = nil
    }

    var isModelLoaded: Bool {
        whisperContext != nil
    }

    func audioLevel() async -> Float {
        await recorder.currentLevel()
    }

    func startRecording() async throws {
        let granted = await PermissionService.requestMicrophoneAccess()
        guard granted else { throw RecordingError.microphonePermissionDenied }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("wave_recording.wav")
        recordedFile = file
        try await recorder.startRecording(toOutputFile: file, delegate: self)
    }

    func stopRecordingAndDiscard() async {
        await recorder.stopRecording()
        deleteRecording()
    }

    private func deleteRecording() {
        if let recordedFile { try? FileManager.default.removeItem(at: recordedFile) }
        recordedFile = nil
    }

    enum RecordingError: LocalizedError {
        case microphonePermissionDenied
        var errorDescription: String? { "Microphone access denied" }
    }

    func stopRecordingAndTranscribe(includePunctuation: Bool, language: String? = nil, initialPrompt: String? = nil) async -> String? {
        await recorder.stopRecording()
        defer { deleteRecording() }

        guard let recordedFile = recordedFile else { return nil }
        guard let whisperContext = whisperContext else { return nil }

        do {
            let samples = try decodeWaveFile(recordedFile)
            let peak = samples.map { abs($0) }.max() ?? 0
            print("[wave] decoded \(samples.count) samples, peak amplitude: \(peak)")
            await whisperContext.fullTranscribe(samples: samples, language: language, initialPrompt: initialPrompt)
            let text = await whisperContext.getTranscription()
            let cleaned = Self.clean(text, includePunctuation: includePunctuation)
            return cleaned
        } catch {
            print("[wave] transcription error: \(error)")
            return nil
        }
    }

    func stopRecordingAndTranscribe(with fluidAudio: FluidAudioService, includePunctuation: Bool, terms: [String], language: String?) async -> String? {
        await recorder.stopRecording()
        defer { deleteRecording() }
        guard let recordedFile else { return nil }
        do {
            let samples = try decodeWaveFile(recordedFile)
            guard let text = try await fluidAudio.transcribe(samples, terms: terms, language: language) else { return nil }
            return Self.clean(text, includePunctuation: includePunctuation)
        } catch {
            print("[wave] fluidaudio transcription error: \(error)")
            return nil
        }
    }

    func stopRecordingAndTranscribeRemotely(baseURL: String, apiKey: String, model: String, includePunctuation: Bool, language: String? = nil, initialPrompt: String? = nil) async -> String? {
        await recorder.stopRecording()
        defer { deleteRecording() }
        guard let recordedFile = recordedFile else { return nil }
        // FLAC is lossless and about half the size of WAV, which roughly halves upload time.
        let flac = Self.flacCopy(of: recordedFile)
        defer { if let flac { try? FileManager.default.removeItem(at: flac) } }
        let upload = flac ?? recordedFile
        guard let fileData = try? Data(contentsOf: upload) else { return nil }

        guard let url = URL(string: "\(baseURL)/audio/transcriptions") else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        if !apiKey.isEmpty { request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization") }

        let boundary = UUID().uuidString
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        func append(_ string: String) { body.append(string.data(using: .utf8)!) }

        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"file\"; filename=\"audio.\(upload.pathExtension)\"\r\n")
        append("Content-Type: audio/\(upload.pathExtension)\r\n\r\n")
        body.append(fileData)
        append("\r\n")

        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"model\"\r\n\r\n")
        append(model)
        append("\r\n")

        if let language {
            append("--\(boundary)\r\n")
            append("Content-Disposition: form-data; name=\"language\"\r\n\r\n")
            append(language)
            append("\r\n")
        }

        if let prompt = initialPrompt {
            append("--\(boundary)\r\n")
            append("Content-Disposition: form-data; name=\"prompt\"\r\n\r\n")
            append(prompt)
            append("\r\n")
        }

        append("--\(boundary)--\r\n")
        request.httpBody = body

        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            struct TranscriptionResponse: Decodable { let text: String }
            let response = try JSONDecoder().decode(TranscriptionResponse.self, from: data)
            let cleaned = Self.clean(response.text, includePunctuation: includePunctuation)
            return cleaned
        } catch {
            print("[wave] remote transcription error: \(error)")
            return nil
        }
    }

    struct AIResult {
        let text: String?
        let promptTokens: Int
        let completionTokens: Int
        let totalTokens: Int
        let totalTime: Double
    }

    func sendToAI(text: String, baseURL: String, apiKey: String, model: String, systemPrompt: String) async -> AIResult {
        guard let url = URL(string: "\(baseURL)/chat/completions") else {
            return AIResult(text: nil, promptTokens: 0, completionTokens: 0, totalTokens: 0, totalTime: 0)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        if !apiKey.isEmpty { request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization") }
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": model,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": text]
            ]
        ]
        guard let httpBody = try? JSONSerialization.data(withJSONObject: body) else {
            return AIResult(text: nil, promptTokens: 0, completionTokens: 0, totalTokens: 0, totalTime: 0)
        }
        request.httpBody = httpBody

        do {
            let (data, _) = try await URLSession.shared.data(for: request)

            struct Message: Decodable { let content: String }
            struct Choice: Decodable { let message: Message }
            struct Usage: Decodable {
                let promptTokens: Int
                let completionTokens: Int
                let totalTokens: Int
                let totalTime: Double?
                enum CodingKeys: String, CodingKey {
                    case promptTokens = "prompt_tokens"
                    case completionTokens = "completion_tokens"
                    case totalTokens = "total_tokens"
                    case totalTime = "total_time"
                }
            }
            struct AIResponse: Decodable {
                let choices: [Choice]
                let usage: Usage?
            }

            let response = try JSONDecoder().decode(AIResponse.self, from: data)
            let result = response.choices.first?.message.content
            let usage = response.usage
            print("[wave] AI response tokens=\(usage?.totalTokens ?? 0)")
            return AIResult(
                text: result,
                promptTokens: usage?.promptTokens ?? 0,
                completionTokens: usage?.completionTokens ?? 0,
                totalTokens: usage?.totalTokens ?? 0,
                totalTime: usage?.totalTime ?? 0
            )
        } catch {
            print("[wave] AI error: \(error)")
            return AIResult(text: nil, promptTokens: 0, completionTokens: 0, totalTokens: 0, totalTime: 0)
        }
    }

    // MARK: - Helpers

    private static func flacCopy(of wav: URL) -> URL? {
        let destination = wav.deletingPathExtension().appendingPathExtension("flac")
        try? FileManager.default.removeItem(at: destination)
        do {
            let input = try AVAudioFile(forReading: wav)
            let format = input.processingFormat
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(input.length)) else { return nil }
            try input.read(into: buffer)
            try writeFLAC(buffer, to: destination)
            return destination
        } catch {
            print("[wave] FLAC encoding failed, uploading WAV: \(error)")
            return nil
        }
    }

    /// Kept separate so the output file is closed (and fully written) when this returns.
    private static func writeFLAC(_ buffer: AVAudioPCMBuffer, to url: URL) throws {
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatFLAC,
            AVSampleRateKey: buffer.format.sampleRate,
            AVNumberOfChannelsKey: buffer.format.channelCount,
            AVEncoderBitDepthHintKey: 16,
        ]
        let output = try AVAudioFile(forWriting: url, settings: settings, commonFormat: buffer.format.commonFormat, interleaved: buffer.format.isInterleaved)
        try output.write(from: buffer)
    }

    private static let noiseTokens: Set<String> = [
        "[BLANK_AUDIO]", "[SILENCE]", "(silence)", "[Music]", "[MUSIC]",
        "(Music)", "(music)", "[noise]", "[NOISE]", "(noise)",
    ]

    private static func clean(_ raw: String, includePunctuation: Bool) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || noiseTokens.contains(trimmed) { return nil }
        // Strip leading/trailing noise tokens that sometimes appear alongside real text
        var result = trimmed
        for token in noiseTokens {
            result = result.replacingOccurrences(of: token, with: "")
        }
        if !includePunctuation {
            result = result
                .components(separatedBy: .punctuationCharacters)
                .joined(separator: " ")
            result = result.replacingOccurrences(
                of: "\\s+",
                with: " ",
                options: .regularExpression
            )
        }
        result = result.trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty ? nil : result
    }

    // MARK: - AVAudioRecorderDelegate

    nonisolated func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        if let error = error {
            print("Recording encode error: \(error.localizedDescription)")
        }
    }

    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        // Recording finished
    }
}
