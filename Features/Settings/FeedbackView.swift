import SwiftUI
import PhotosUI

struct FeedbackView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var feedbackText: String = ""
    @State private var selectedImages: [UIImage] = []
    @State private var selectedPhotos: [PhotosPickerItem] = []
    @State private var isLoading: Bool = false
    @State private var showToast: Bool = false
    @State private var toastMessage: String = ""

    private let maxFeedbackLength: Int = 200
    private let maxImageCount: Int = 3

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                feedbackTextSection
                imagePickerSection
                submitButtonSection
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("意见反馈")
        .navigationBarTitleDisplayMode(.large)
        .overlay(alignment: .bottom) {
            if showToast {
                toastView
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .padding(.bottom, 40)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: showToast)
    }

    private var feedbackTextSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("反馈内容")
                .font(.headline)
                .foregroundColor(.primary)

            ZStack(alignment: .topLeading) {
                if feedbackText.isEmpty {
                    Text("请详细描述你的问题或建议，我们将在14个工作日内回复...")
                        .font(.system(size: 15))
                        .foregroundColor(.secondary.opacity(0.6))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 16)
                }

                TextEditor(text: $feedbackText)
                    .font(.system(size: 15))
                    .padding(8)
                    .scrollContentBackground(.hidden)
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                    .frame(minHeight: 180)
                    .onChange(of: feedbackText) { _, newValue in
                        if newValue.count > maxFeedbackLength {
                            feedbackText = String(newValue.prefix(maxFeedbackLength))
                        }
                    }
            }

            HStack {
                if feedbackText.isEmpty {
                    Text("请输入反馈内容")
                        .font(.caption)
                        .foregroundColor(.red)
                } else {
                    Spacer()
                }

                Text("\(feedbackText.count)/\(maxFeedbackLength)")
                    .font(.caption)
                    .foregroundColor(feedbackText.count >= maxFeedbackLength ? .red : .secondary)
            }
        }
    }

    private var imagePickerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("截图（选填）")
                    .font(.headline)
                    .foregroundColor(.primary)

                Spacer()

                Text("\(selectedImages.count)/\(maxImageCount)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 12) {
                ForEach(0..<selectedImages.count, id: \.self) { index in
                    imageThumbnail(uiImage: selectedImages[index], index: index)
                }

                if selectedImages.count < maxImageCount {
                    PhotosPicker(selection: $selectedPhotos,
                               maxSelectionCount: maxImageCount - selectedImages.count,
                               matching: .images) {
                        VStack(spacing: 6) {
                            Image(systemName: "plus.circle")
                                .font(.system(size: 28))
                                .foregroundColor(.orange)
                            Text("添加图片")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .frame(width: 80, height: 80)
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                    }
                    .onChange(of: selectedPhotos) { _, newItems in
                        Task {
                            await loadImages(from: newItems)
                        }
                    }
                }
            }
        }
    }

    private func imageThumbnail(uiImage: UIImage, index: Int) -> some View {
        ZStack(alignment: .topTrailing) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .frame(width: 80, height: 80)
                .clipShape(RoundedRectangle(cornerRadius: 12))

            Button(action: {
                selectedImages.remove(at: index)
            }) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.3), radius: 2)
            }
            .offset(x: 6, y: -6)
        }
    }

    private var submitButtonSection: some View {
        Button(action: {
            submitFeedback()
        }) {
            HStack(spacing: 10) {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    Text("提交中...")
                        .font(.system(size: 16, weight: .semibold))
                } else {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 15))
                    Text("提交反馈")
                        .font(.system(size: 16, weight: .semibold))
                }
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(canSubmit ? Color.orange : Color.gray.opacity(0.4))
            )
        }
        .disabled(!canSubmit)
        .padding(.top, 8)
    }

    private var canSubmit: Bool {
        !feedbackText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isLoading
    }

    private var toastView: some View {
        Text(toastMessage)
            .font(.system(size: 14, weight: .medium))
            .foregroundColor(.white)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(Capsule().fill(Color.black.opacity(0.8)))
    }

    private func loadImages(from items: [PhotosPickerItem]) async {
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let uiImage = UIImage(data: data) {
                if selectedImages.count < maxImageCount {
                    selectedImages.append(uiImage)
                }
            }
        }
        selectedPhotos.removeAll()
    }

    private func submitFeedback() {
        let content = feedbackText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty else { return }

        isLoading = true

        Task {
            do {
                let endpoint = FeedbackEndpoint.submit
                let request = FeedbackRequest(content: content, images: selectedImages.map { $0.pngData()?.base64EncodedString() ?? "" }.filter { !$0.isEmpty })
                let _: FeedbackResponse = try await APIClient.shared.request(endpoint, type: FeedbackResponse.self, body: request)

                await MainActor.run {
                    isLoading = false
                    showToastMessage("感谢你的反馈！")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        dismiss()
                    }
                }
            } catch {
                await MainActor.run {
                    isLoading = false
                    showToastMessage("提交失败，请稍后重试")
                }
            }
        }
    }

    private func showToastMessage(_ message: String) {
        toastMessage = message
        showToast = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            showToast = false
        }
    }
}

private struct FeedbackRequest: Codable {
    let content: String
    let images: [String]
}

private struct FeedbackResponse: Codable {
    let success: Bool
    let message: String?
}

private enum FeedbackEndpoint: Endpoint {
    case submit

    var path: String {
        return "/feedback"
    }

    var method: HTTPMethod {
        return .POST
    }
}

#Preview {
    NavigationStack {
        FeedbackView()
    }
}
