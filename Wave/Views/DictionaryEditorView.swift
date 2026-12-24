import SwiftUI

struct DictionaryEditorView: View {
    @Environment(AppState.self) private var appState
    @State private var newTerm = ""
    @State private var heard = ""
    @State private var correct = ""

    var body: some View {
        @Bindable var state = appState

        ScrollView {
            VStack(alignment: .leading, spacing: WaveSpacing.section) {
                Text("Help Wave spell names, products and jargon the way you do.")
                    .font(WaveFont.detail)
                    .foregroundStyle(.secondary)

                WaveSection("Terms") {
                    Text("Used by Parakeet Ultra, Whisper and cloud speech. Parakeet v2 and Cohere ignore them.")
                        .font(WaveFont.caption)
                        .foregroundStyle(.secondary)

                    ForEach(state.customVocabulary, id: \.self) { term in
                        HStack(spacing: 6) {
                            Text(term)
                                .font(WaveFont.body)
                            Spacer()
                            Button {
                                state.customVocabulary.removeAll { $0 == term }
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.waveIconDestructive)
                        }
                        .waveCard()
                    }

                    HStack(spacing: 6) {
                        TextField("Add term\u{2026}", text: $newTerm)
                            .textFieldStyle(.roundedBorder)
                            .font(WaveFont.body)
                            .onSubmit { addTerm(to: &state.customVocabulary) }
                        Button("Add") { addTerm(to: &state.customVocabulary) }
                            .buttonStyle(.wave)
                            .disabled(newTerm.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }

                WaveSection("Corrections") {
                    Text("Applied to every transcript, with any speech engine. When you fix a misheard name right after dictating, Wave adds it here.")
                        .font(WaveFont.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    ForEach(appState.vocabularyManager.corrections) { item in
                        HStack(spacing: 6) {
                            Text(item.heard)
                                .font(WaveFont.body)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Image(systemName: "arrow.right")
                                .font(WaveFont.caption)
                                .foregroundStyle(.tertiary)
                            Text(item.correct)
                                .font(WaveFont.bodyEmphasis)
                                .lineLimit(1)
                            Spacer()
                            Button {
                                appState.vocabularyManager.remove(item)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.waveIconDestructive)
                        }
                        .waveCard()
                    }

                    HStack(spacing: 6) {
                        TextField("Heard as", text: $heard)
                            .textFieldStyle(.roundedBorder)
                            .font(WaveFont.body)
                        TextField("Correct", text: $correct)
                            .textFieldStyle(.roundedBorder)
                            .font(WaveFont.body)
                            .onSubmit(addCorrection)
                        Button("Add", action: addCorrection)
                            .buttonStyle(.wave)
                            .disabled(heard.trimmingCharacters(in: .whitespaces).isEmpty
                                      || correct.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .padding(WaveSpacing.page)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    private func addTerm(to list: inout [String]) {
        let term = newTerm.trimmingCharacters(in: .whitespaces)
        guard !term.isEmpty, !list.contains(term) else { return }
        list.append(term)
        newTerm = ""
    }

    private func addCorrection() {
        appState.vocabularyManager.add(heard: heard, correct: correct)
        heard = ""
        correct = ""
    }
}
