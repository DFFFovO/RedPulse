//
//  FeedbackView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  意见反馈视图。
//  提供文本输入（最多 200 字）和截图上传（最多 3 张）的反馈表单，
//  通过 APIClient 提交至服务端，并提供提交状态反馈。
//

import SwiftUI
import PhotosUI

// MARK: - FeedbackView

/// 意见反馈表单视图。
///
/// 用户可以通过此视图提交问题描述和辅助截图：
/// - **文本输入**：带占位提示和 200 字限制，实时字数统计
/// - **截图上传**：使用 `PhotosPicker` 选取最多 3 张图片
/// - **提交**：通过 `FeedbackEndpoint` 调用 API 上传反馈数据
/// - **状态反馈**：提交中显示加载指示器，成功/失败显示 Toast 提示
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
        .background(RPColor.background)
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
                    Text("请详细描述你的问题或建议，我们将在 14 个工作日内回复...")
                        .font(.system(size: 14))
                        .foregroundColor(RPColor.textTertiary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 18)
                }

                TextEditor(text: $feedbackText)
                    .font(.system(size: 15))
                    .padding(8)
                    .scrollContentBackground(.hidden)
                    .background(RPColor.surface)
                    .clipShape(RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous)
                            .stroke(RPColor.borderStrong, lineWidth: 1)
                    )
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
                        .foregroundColor(RPColor.danger)
                } else {
                    Spacer()
                }

                Text("\(feedbackText.count)/\(maxFeedbackLength)")
                    .font(.caption)
                    .foregroundColor(feedbackText.count >= maxFeedbackLength ? RPColor.danger : .secondary)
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
                            Image(systemName: "plus")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(RPColor.brand)
                            Text("添加图片")
                                .font(.caption2)
                                .foregroundColor(RPColor.textSecondary)
                        }
                        .frame(width: 80, height: 80)
                        .background(RPColor.brandTintBg)
                        .clipShape(RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous)
                                .stroke(RPColor.brand.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        )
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
        Button(action: { submitFeedback() }) {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView().tint(.white)
                    Text("提交中...")
                } else {
                    Image(systemName: "paperplane.fill")
                    Text("提交反馈")
                }
            }
        }
        .buttonStyle(RPBrandButtonStyle(enabled: canSubmit))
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

    nonisolated var path: String {
        return "/feedback"
    }

    nonisolated var method: HTTPMethod {
        return .POST
    }
}

#Preview {
    NavigationStack {
        FeedbackView()
    }
}
