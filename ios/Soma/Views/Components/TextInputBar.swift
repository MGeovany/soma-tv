import SwiftUI

/// A wide field for typing — or dictating — text and sending it to the TV.
struct TextInputBar: View {
    let onSend: (String) -> Void

    @State private var text = ""
    @StateObject private var dictator = SpeechDictator()

    private var isEmpty: Bool {
        text.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Type or dictate text for the TV…", text: $text)
                .glassField()
                .frame(maxWidth: .infinity)
                .submitLabel(.send)
                .onSubmit(send)

            HStack(spacing: 8) {
                Button {
                    dictator.toggle()
                } label: {
                    Label(dictator.isRecording ? "Listening…" : "Dictate",
                          systemImage: dictator.isRecording ? "waveform" : "mic.fill")
                        .foregroundColor(dictator.isRecording ? Theme.accentBright : Theme.textPrimary)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(GhostButtonStyle())
                .disabled(!dictator.isSupported)

                Button("Send", action: send)
                    .buttonStyle(PrimaryButtonStyle())
                    .frame(maxWidth: .infinity)
                    .disabled(isEmpty)
            }

            if let error = dictator.errorMessage {
                Text(error)
                    .font(Theme.caption(10))
                    .foregroundColor(Theme.error)
            }
        }
        .onChange(of: dictator.transcript) { newValue in
            if !newValue.isEmpty { text = newValue }
        }
        .onDisappear {
            dictator.stop()
        }
    }

    private func send() {
        dictator.stop()
        onSend(text)
        text = ""
    }
}
