import Foundation
import FluidAudio

/// Speech models that run on the Neural Engine through FluidAudio.
enum FluidAudioModel: String, CaseIterable, Identifiable {
    case ultra, v2, cohereNano

    var id: String { rawValue }

    var name: String {
        switch self {
        case .ultra: return "Parakeet Ultra"
        case .v2: return "Parakeet v2"
        case .cohereNano: return "Cohere 2 Nano"
        }
    }

    var detail: String {
        switch self {
        case .ultra: return "25 European languages · about 630 MB"
        case .v2: return "English only · highest accuracy"
        case .cohereNano: return "14 languages · about 455 MB"
        }
    }

    fileprivate var parakeetVersion: AsrModelVersion? {
        switch self {
        case .ultra: return .ultra
        case .v2: return .v2
        case .cohereNano: return nil
        }
    }

    fileprivate var directory: URL {
        parakeetVersion.map { AsrModels.defaultCacheDirectory(for: $0) }
            ?? Self.modelsDirectory.appendingPathComponent(Repo.cohereTranscribe2NanoCoreml.folderName)
    }

    fileprivate static let modelsDirectory = AsrModels.defaultCacheDirectory(for: .ultra).deletingLastPathComponent()

    fileprivate static let cohereBundles = [
        ModelNames.CohereTranscribe.encoderV3CompiledFile,
        ModelNames.CohereTranscribe.decoderCacheExternalV5Int8CompiledFile,
        ModelNames.CohereTranscribe.crossKVCompiledFile,
    ]
}

@MainActor
final class FluidAudioService {
    private enum Engine {
        case parakeet(AsrManager)
        case cohere(CoherePipeline, CoherePipeline.LoadedModels)
    }

    private var engine: Engine?
    private(set) var loadedModel: FluidAudioModel?
    /// The latest model asked for, so an earlier download that finishes late can't replace it.
    private var requestedModel: FluidAudioModel?

    func isDownloaded(_ model: FluidAudioModel) -> Bool {
        if let version = model.parakeetVersion {
            return AsrModels.modelsExist(at: model.directory, version: version)
        }
        // Files get their final name only once fully downloaded.
        let files = FluidAudioModel.cohereBundles.flatMap { ["\($0)/model.mil", "\($0)/weights/weight.bin"] }
            + [ModelNames.CohereTranscribe.vocab]
        return files.allSatisfy { FileManager.default.fileExists(atPath: model.directory.appendingPathComponent($0).path) }
    }

    /// Downloads the model if needed, then loads it onto the Neural Engine.
    func load(_ model: FluidAudioModel, progress: @escaping @MainActor (Double) -> Void) async throws {
        if loadedModel == model, engine != nil { return }
        unload()
        requestedModel = model
        let loaded: Engine
        if let version = model.parakeetVersion {
            let models = try await AsrModels.downloadAndLoad(version: version, progressHandler: { update in
                Task { @MainActor in progress(update.fractionCompleted) }
            })
            let manager = AsrManager(config: .default)
            try await manager.loadModels(models)
            loaded = .parakeet(manager)
        } else {
            let directory = model.directory
            // The "base" variant leaves out the word timestamp model, which Wave doesn't use.
            let models = try await ModelHub.loadWithRecovery(
                .cohereTranscribe2NanoCoreml,
                directory: FluidAudioModel.modelsDirectory,
                requiredFiles: Set(FluidAudioModel.cohereBundles + [ModelNames.CohereTranscribe.vocab]),
                variant: "base",
                // FluidAudio counts downloading as the first half of its progress.
                progressHandler: { update in
                    Task { @MainActor in progress(min(update.fractionCompleted * 2, 1)) }
                }
            ) {
                try await CoherePipeline.loadModels(
                    encoderDir: directory, decoderDir: directory, vocabDir: directory,
                    model: .transcribe2Nano, wordTimestamps: false)
            }
            loaded = .cohere(CoherePipeline(), models)
        }
        guard requestedModel == model else { throw CancellationError() }
        engine = loaded
        loadedModel = model
    }

    func unload() {
        engine = nil
        loadedModel = nil
        requestedModel = nil
    }

    func delete(_ model: FluidAudioModel) {
        if loadedModel == model { unload() }
        try? FileManager.default.removeItem(at: model.directory)
    }

    /// `terms` steer Parakeet Ultra towards the user's spellings; the other models ignore them.
    /// `language` is a hint for Cohere, which detects the language when it's nil or unsupported.
    func transcribe(_ samples: [Float], terms: [String], language: String?) async throws -> String? {
        switch engine {
        case .parakeet(let manager):
            await manager.setCustomVocabulary(terms.map { CustomVocabularyTerm(text: $0) })
            var decoderState = TdtDecoderState.make()
            let text = try await manager.transcribe(samples, decoderState: &decoderState).text
            // The model matches terms without regard to case, so restore the user's capitals.
            return terms.reduce(text) { result, term in
                result.replacingOccurrences(
                    of: "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: term) + "(?![\\p{L}\\p{N}])",
                    with: NSRegularExpression.escapedTemplate(for: term),
                    options: [.regularExpression, .caseInsensitive])
            }
        case .cohere(let pipeline, let models):
            // Cohere invents words like "Okay." for an accidental tap of the shortcut.
            guard samples.count >= Int(0.4 * Double(CohereAsrConfig.sampleRate)) else { return nil }
            return try await pipeline.transcribeLong(
                audio: samples, models: models,
                language: language.flatMap(CohereAsrConfig.Language.init(rawValue:)),
                skipSilentWindows: true).text
        case nil:
            return nil
        }
    }
}
