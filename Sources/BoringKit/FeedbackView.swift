import SwiftUI

/// A ready-made feedback sheet: `.sheet(isPresented: $showFeedback) { FeedbackView() }`
public struct FeedbackView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var message = ""
    @State private var replies: [FeedbackReply] = []
    @State private var sending = false
    @State private var failed = false

    public init() {}

    private var canSend: Bool {
        !sending && !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var body: some View {
        NavigationStack {
            Form {
                // replies first: someone coming back to the sheet is usually here to read one
                if !replies.isEmpty {
                    Section("Replies") {
                        ForEach(replies) { r in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    if r.isNew {
                                        Circle().fill(.tint).frame(width: 8, height: 8)
                                            .accessibilityLabel("New")
                                    }
                                    Text(r.reply).fontWeight(r.isNew ? .semibold : .regular)
                                }
                                Text(r.message)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                                    .accessibilityLabel("In reply to: \(r.message)")
                            }
                            .padding(.vertical, 2)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                Section {
                    TextEditor(text: $message)
                        .frame(minHeight: 160)
                        .accessibilityLabel("Feedback")
                } header: {
                    Text("What's on your mind?")
                } footer: {
                    Text("Replies show up here.")
                }
                if failed {
                    Section {
                        Label {
                            Text("Couldn't send. Check your connection and try again.")
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
                        }
                    }
                }
            }
            .formStyle(.grouped)  // the iOS look; a Mac would lay the form out like a settings pane
            .task { replies = await BoringKit.feedbackReplies() }
            .navigationTitle("Feedback")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #else
                .frame(minWidth: 420, minHeight: 380)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if sending {
                        ProgressView().accessibilityLabel("Sending")
                    } else {
                        Button("Send") { Task { await send() } }.disabled(!canSend)
                    }
                }
            }
        }
    }

    private func send() async {
        sending = true
        failed = false
        let sent = await BoringKit.sendFeedback(message)
        sending = false
        if sent { dismiss() } else { failed = true }
    }
}
