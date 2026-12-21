import SwiftUI

/// Under a YouTube video: saves its sound for listening without internet.
/// Shows Download, Downloading… with a spinner, or Offline (tap to remove).
struct OfflinePill: View {
    @Environment(YouTubeOffline.self) private var youtubeOffline
    let video: Video
    @State private var asksToRemove = false

    var body: some View {
        if youtubeOffline.isSaved(video.id) {
            Button { asksToRemove = true } label: { PillLabel(title: "Offline", icon: "checkmark.circle.fill") }
                .accessibilityLabel("Saved offline. Tap to remove")
                .confirmationDialog("Remove this video from offline?", isPresented: $asksToRemove, titleVisibility: .visible) {
                    Button("Remove offline", role: .destructive) { youtubeOffline.remove(video.id) }
                } message: { Text("The saved sound is deleted from this iPhone. You can save it again any time.") }
        } else if youtubeOffline.isSaving(video.id) {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Downloading…")
            }
            .font(.subheadline.weight(.medium)).foregroundStyle(Color.primary)
            .padding(.horizontal, 14).frame(minHeight: 36)
            .background(Color(.secondarySystemFill), in: .capsule)
            .frame(minHeight: 44)
            .accessibilityElement(children: .ignore).accessibilityLabel("Downloading for offline")
        } else {
            Button { youtubeOffline.save(video) } label: { PillLabel(title: "Download", icon: "arrow.down.circle") }
                .accessibilityLabel("Download for offline")
        }
    }
}
