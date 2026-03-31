import SwiftUI

struct ShareLinkView: View {

    // MARK: - Properties

    @Bindable var sharingManager: SharingManager

    @State private var showCopiedFeedback: Bool = false

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Upload progress
            if sharingManager.isUploading {
                uploadProgressSection
            }

            // Share link
            if let link = sharingManager.shareLink {
                shareLinkSection(link: link)
            }

            // Error
            if let error = sharingManager.error {
                errorSection(error: error)
            }
        }
        .padding()
        .frame(minWidth: 360)
    }

    // MARK: - Upload Progress

    private var uploadProgressSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Uploading to Google Drive...")
                    .font(.headline)
                Spacer()
                Text("\(Int(sharingManager.uploadProgress * 100))%")
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            ProgressView(value: sharingManager.uploadProgress, total: 1.0)
                .progressViewStyle(.linear)
                .tint(.blue)
        }
    }

    // MARK: - Share Link

    private func shareLinkSection(link: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Share Link", systemImage: "link")
                .font(.headline)

            HStack(spacing: 8) {
                TextField("", text: .constant(link))
                    .textFieldStyle(.roundedBorder)
                    .textSelection(.enabled)
                    .font(.system(.body, design: .monospaced))
                    .disabled(true)

                copyButton(link: link)

                openInBrowserButton(link: link)
            }
        }
    }

    private func copyButton(link: String) -> some View {
        Button {
            sharingManager.copyLinkToClipboard(link)
            withAnimation(.easeInOut(duration: 0.2)) {
                showCopiedFeedback = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                withAnimation(.easeInOut(duration: 0.3)) {
                    showCopiedFeedback = false
                }
            }
        } label: {
            HStack(spacing: 4) {
                if showCopiedFeedback {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.green)
                        .fontWeight(.semibold)
                        .transition(.scale.combined(with: .opacity))
                    Text("Copied!")
                        .foregroundStyle(.green)
                        .fontWeight(.medium)
                        .transition(.opacity)
                } else {
                    Image(systemName: "doc.on.doc")
                    Text("Copy Link")
                }
            }
            .animation(.easeInOut(duration: 0.2), value: showCopiedFeedback)
        }
        .buttonStyle(.borderedProminent)
        .tint(showCopiedFeedback ? .green.opacity(0.15) : .accentColor)
    }

    private func openInBrowserButton(link: String) -> some View {
        Button {
            if let url = URL(string: link) {
                NSWorkspace.shared.open(url)
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "safari")
                Text("Open")
            }
        }
        .buttonStyle(.bordered)
    }

    // MARK: - Error

    private func errorSection(error: SharingError) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
            Text(error.localizedDescription)
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(10)
        .background(.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - Preview

#Preview("With Share Link") {
    let manager = SharingManager()
    manager.shareLink = "https://drive.google.com/file/d/abc123/view?usp=sharing"
    return ShareLinkView(sharingManager: manager)
        .frame(width: 500)
}

#Preview("Uploading") {
    let manager = SharingManager()
    manager.isUploading = true
    manager.uploadProgress = 0.65
    return ShareLinkView(sharingManager: manager)
        .frame(width: 500)
}
