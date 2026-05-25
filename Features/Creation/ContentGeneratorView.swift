//
//  ContentGeneratorView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  AI 内容创作视图。
//  提供产品选择、文案风格切换、一键 AI 生成文案、
//  标题/正文/标签编辑、复制、配图生成和违禁词检测的完整创作工作流。
//

import SwiftUI
import SwiftData
import UIKit

// MARK: - ContentGeneratorView

/// AI 内容创作主视图，应用的核心功能页面。
///
/// 提供完整的小红书种草文案创作工作流：
/// 1. 从产品库选择目标产品
/// 2. 选择文案风格（种草文/测评文/好物分享）
/// 3. 一键调用 AI 生成标题、正文和推荐标签
/// 4. 支持在线编辑，带字数校验（标题 15-30 字，正文 300-800 字）
/// 5. 生成完成后自动触发违禁词检测
/// 6. 支持复制全文、一键配图生成
struct ContentGeneratorView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var products: [ProductModel]

    @State private var selectedProduct: ProductModel?
    @State private var selectedStyle: CreationStyle = .种草文
    @State private var title: String = ""
    @State private var bodyText: String = ""
    @State private var hashtags: [String] = []
    @State private var isLoading: Bool = false
    @State private var loadingText: String = ""
    @State private var showReplaceAlert: Bool = false
    @State private var showToast: Bool = false
    @State private var toastMessage: String = ""
    @State private var showImageGeneration: Bool = false
    @State private var generatedContent: GeneratedContent?
    @State private var showRiskDetection: Bool = false

    var existingDraft: DraftModel?

    private let titleMinLength: Int = 15
    private let titleMaxLength: Int = 30
    private let bodyMinLength: Int = 300
    private let bodyMaxLength: Int = 800

    enum CreationStyle: String, CaseIterable {
        case 种草文 = "种草文"
        case 测评文 = "测评文"
        case 好物分享 = "好物分享"
    }

    init(existingDraft: DraftModel? = nil) {
        self.existingDraft = existingDraft
    }

    var body: some View {
        ZStack {
            RPColor.background.ignoresSafeArea()
            if products.isEmpty {
                emptyStateView
            } else {
                mainContent
            }
        }
        .navigationTitle("内容创作")
        .sheet(isPresented: $showRiskDetection) {
            RiskDetectionView(
                title: title,
                contentBody: bodyText,
                hashtags: hashtags
            )
        }
        .sheet(isPresented: $showImageGeneration) {
            ImageGenerationView(
                productName: selectedProduct?.name ?? "",
                style: imageStyleForCurrent,
                generatedTitle: title,
                generatedBody: bodyText
            )
        }
        .overlay(alignment: .bottom) {
            if showToast {
                toastView
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .padding(.bottom, 40)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: showToast)
        .onAppear {
            loadExistingDraft()
        }
    }

    private func loadExistingDraft() {
        guard let draft = existingDraft else { return }
        title = draft.title
        bodyText = draft.body
        hashtags = draft.hashtags ?? []
        generatedContent = GeneratedContent(
            title: draft.title,
            body: draft.body,
            hashtags: draft.hashtags ?? []
        )
    }

    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Spacer()

            ZStack {
                Circle()
                    .fill(RPColor.brandTintBg)
                    .frame(width: 96, height: 96)
                Image(systemName: "shippingbox.fill")
                    .font(.system(size: 38))
                    .foregroundColor(RPColor.brand)
            }

            VStack(spacing: 8) {
                Text("请先在产品库中添加产品")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(RPColor.textPrimary)

                Text("添加产品后即可一键生成种草文案")
                    .font(.system(size: 13))
                    .foregroundColor(RPColor.textSecondary)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var mainContent: some View {
        ScrollView {
            VStack(spacing: 20) {
                productPickerSection
                styleSelectorSection
                generateButtonSection

                if generatedContent != nil {
                    titleSection
                    bodySection
                    hashtagSection
                    actionBarSection
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var productPickerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("选择产品")
                .font(.headline)
                .foregroundColor(.primary)

            Picker("选择产品", selection: $selectedProduct) {
                Text("请选择产品").tag(nil as ProductModel?)
                ForEach(products) { product in
                    HStack {
                        Text(product.name)
                        if !product.category.isEmpty {
                            Text(product.category)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tag(product as ProductModel?)
                }
            }
            .pickerStyle(.menu)
            .tint(RPColor.brand)
            .onChange(of: selectedProduct) { _, _ in
                clearGeneratedContent()
            }
        }
    }

    private var styleSelectorSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("文案风格")
                .font(.headline)
                .foregroundColor(.primary)

            Picker("文案风格", selection: $selectedStyle) {
                ForEach(CreationStyle.allCases, id: \.self) { style in
                    Text(style.rawValue).tag(style)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    private var generateButtonSection: some View {
        Button(action: { generateContent() }) {
            HStack(spacing: 10) {
                if isLoading {
                    ProgressView().tint(.white)
                    Text(loadingText)
                } else {
                    Image(systemName: "sparkles")
                    Text("一键生成")
                }
            }
        }
        .buttonStyle(RPBrandButtonStyle(enabled: !(isLoading || selectedProduct == nil)))
        .disabled(isLoading || selectedProduct == nil)
        .padding(.top, 4)
    }

    private var titleSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("标题")
                    .font(.headline)
                    .foregroundColor(.primary)
                Spacer()
                Text("#当前\(title.count)/\(titleMaxLength)字")
                    .font(.caption)
                    .foregroundColor(title.count < titleMinLength || title.count > titleMaxLength ? RPColor.danger : .secondary)
            }

            TextField("输入标题（建议\(titleMinLength)-\(titleMaxLength)字）", text: $title)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 16))
                .onChange(of: title) { _, newValue in
                    if newValue.count > titleMaxLength {
                        title = String(newValue.prefix(titleMaxLength))
                    }
                }

            if title.count < titleMinLength && !title.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: "info.circle.fill")
                        .font(.caption2)
                    Text("标题建议至少\(titleMinLength)个字")
                        .font(.caption2)
                }
                .foregroundColor(RPColor.brand)
            }
        }
    }

    private var bodySection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("正文")
                    .font(.headline)
                    .foregroundColor(.primary)
                Spacer()
                Text("当前\(bodyText.count)字")
                    .font(.caption)
                    .foregroundColor(bodyText.count < bodyMinLength || bodyText.count > bodyMaxLength ? RPColor.danger : .secondary)
            }

            TextEditor(text: $bodyText)
                .frame(minHeight: 200, maxHeight: 400)
                .padding(8)
                .scrollContentBackground(.hidden)
                .background(RPColor.surface)
                .clipShape(RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous)
                        .stroke(RPColor.borderStrong, lineWidth: 1)
                )
                .font(.system(size: 15))
                .onChange(of: bodyText) { _, newValue in
                    if newValue.count > bodyMaxLength {
                        bodyText = String(newValue.prefix(bodyMaxLength))
                    }
                }

            if bodyText.count < bodyMinLength && !bodyText.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: "info.circle.fill")
                        .font(.caption2)
                    Text("正文建议至少\(bodyMinLength)个字")
                        .font(.caption2)
                }
                .foregroundColor(RPColor.brand)
            }
        }
    }

    private var hashtagSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("推荐标签")
                .font(.headline)
                .foregroundColor(.primary)

            if hashtags.isEmpty {
                Text("生成文案后将自动推荐标签")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 8) {
                    ForEach(hashtags, id: \.self) { tag in
                        Text("#\(tag)")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(RPColor.brand)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(RPColor.brand.opacity(0.1))
                            .cornerRadius(14)
                    }
                }
            }
        }
    }

    private var actionBarSection: some View {
        VStack(spacing: 12) {
            Divider()
                .padding(.vertical, 4)

            HStack(spacing: 16) {
                ActionButton(title: "换一批", icon: "arrow.triangle.2.circlepath", color: RPColor.info) {
                    showReplaceAlert = true
                }
                .alert("确认换一批", isPresented: $showReplaceAlert) {
                    Button("取消", role: .cancel) {}
                    Button("确认") {
                        generateContent()
                    }
                } message: {
                    Text("重新生成将覆盖当前已编辑的内容，确认继续？")
                }

                ActionButton(title: "复制全部文案", icon: "doc.on.doc", color: RPColor.success) {
                    copyAllContent()
                }

                ActionButton(title: "生成配图", icon: "photo.on.rectangle.angled", color: RPColor.brand) {
                    showImageGeneration = true
                }
            }
        }
    }

    private var toastView: some View {
        Text(toastMessage)
            .font(.system(size: 14, weight: .medium))
            .foregroundColor(.white)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(Capsule().fill(Color.black.opacity(0.8)))
    }

    private var imageStyleForCurrent: String {
        switch selectedStyle {
        case .种草文: return "清新自然"
        case .测评文: return "质感高级"
        case .好物分享: return "卡通可爱"
        }
    }

    private func generateContent() {
        guard let product = selectedProduct else { return }

        isLoading = true
        loadingText = "正在为你创作中，大约需要5-10秒..."
        clearGeneratedContent()

        Task {
            // 分阶段更新加载提示文案
            try? await Task.sleep(nanoseconds: 500_000_000)
            await MainActor.run { loadingText = "正在分析产品卖点..." }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            await MainActor.run { loadingText = "正在组织文案结构..." }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            await MainActor.run { loadingText = "正在优化表达方式..." }

            struct GenerateEndpoint: Endpoint {
                nonisolated let path = "/v1/generate"
                nonisolated let method: HTTPMethod = .POST
                nonisolated var headers: [String: String]? { ["Content-Type": "application/json"] }
                nonisolated var queryParameters: [String: String]? { nil }
                nonisolated var body: Data? { nil }
            }

            let toneValue: String?
            switch selectedStyle {
            case .种草文:   toneValue = "活泼可爱"
            case .测评文:   toneValue = "专业理性"
            case .好物分享: toneValue = "文艺清新"
            }

            let requestBody = GenerationRequest(
                productId: product.id.uuidString,
                tone: toneValue,
                keywords: nil,
                lengthPreference: nil
            )

            do {
                let response: GenerationResponse = try await APIClient.shared.request(
                    GenerateEndpoint(),
                    type: GenerationResponse.self,
                    body: requestBody
                )

                await MainActor.run {
                    title = response.title
                    bodyText = response.body
                    hashtags = response.hashtags
                    generatedContent = GeneratedContent(
                        title: response.title,
                        body: response.body,
                        hashtags: response.hashtags
                    )
                    isLoading = false

                    // 自动保存草稿
                    let draft = DraftModel(
                        id: UUID(),
                        title: response.title,
                        body: response.body,
                        hashtags: response.hashtags.isEmpty ? nil : response.hashtags,
                        productId: product.id,
                        productName: product.name,
                        createdAt: Date(),
                        updatedAt: Date(),
                        isUploaded: false
                    )
                    modelContext.insert(draft)
                    try? modelContext.save()

                    let generator = UIImpactFeedbackGenerator(style: .medium)
                    generator.impactOccurred()

                    showRiskDetection = true
                    showToastMessage("文案生成完成！")
                }
            } catch {
                await MainActor.run {
                    isLoading = false
                    showToastMessage("生成失败：\(error.localizedDescription)")
                }
            }
        }
    }

    private func clearGeneratedContent() {
        title = ""
        bodyText = ""
        hashtags = []
        generatedContent = nil
        showRiskDetection = false
    }

    private func copyAllContent() {
        let fullText = """
        标题：\(title)

        \(bodyText)

        \(hashtags.map { "#\($0)" }.joined(separator: " "))
        """

        UIPasteboard.general.string = fullText
        showToastMessage("全部文案已复制到剪贴板")
    }

    private func showToastMessage(_ message: String) {
        toastMessage = message
        showToast = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            showToast = false
        }
    }
}

struct ActionButton: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                Text(title)
                    .font(.system(size: 13, weight: .medium))
            }
            .foregroundColor(color)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(color.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous)
                    .stroke(color.opacity(0.18), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

struct GeneratedContent {
    let title: String
    let body: String
    let hashtags: [String]
}

#Preview {
    NavigationStack {
        ContentGeneratorView()
    }
}
