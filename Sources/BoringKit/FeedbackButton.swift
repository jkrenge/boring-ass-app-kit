import SwiftUI

/// A "Send Feedback" button that opens `FeedbackView`, with a dot while a reply is unread.
/// Put it in a settings list or a menu: `FeedbackButton()`
public struct FeedbackButton: View {
    private let title: LocalizedStringKey
    @State private var showing = false
    @State private var unread = false

    public init(_ title: LocalizedStringKey = "Send Feedback") {
        self.title = title
    }

    public var body: some View {
        Button { showing = true } label: {
            HStack(spacing: 6) {
                Text(title)
                if unread {
                    Circle()
                        .fill(.tint)
                        .frame(width: 8, height: 8)
                        .accessibilityHidden(true)
                }
            }
        }
        .accessibilityValue(unread ? Text("New reply") : Text(""))
        .task { unread = await BoringKit.hasUnreadReply() }
        .sheet(isPresented: $showing, onDismiss: { Task { unread = await BoringKit.hasUnreadReply() } }) {
            FeedbackView()
        }
    }
}
