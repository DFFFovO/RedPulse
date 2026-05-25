//
//  SimpleGeneratorView.swift
//  RedPulse
//
//  Created on 2026/05/13.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  移动端极简写稿视图。
//  供外出或无电脑环境下应急补发使用，选择产品后一键生成种草文案并复制。
//

import SwiftUI
import SwiftData

// MARK: - SimpleGeneratorView

struct SimpleGeneratorView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ProductModel.createdAt, order: .forward) private var products: [ProductModel]

    @State private var selectedProduct: ProductModel?
    @State private var extraPoints: String = ""
    @State private var tonePreference: String = ""
    @State private var category: String = ""
    @State private var targetAudience: String = ""

    @State private var isGenerating: Bool = false
    @State private var showResult: Bool = false
    @State private var generatedTitle: String = ""
    @State private var generatedBody: String = ""
    @State private var showToast: Bool = false

    private let toneOptions = ["活泼可爱", "专业理性", "文艺清新", "接地气口语化"]
    private let categoryOptions = ["美妆护肤", "香水彩妆", "个人护理", "其他"]

    var body: some View {
        ZStack {
            RPColor.background.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    formCard
                    if isGenerating { skeletonCard }
                    if showResult { resultCard }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
        }
        .navigationTitle("极简写稿")
        .overlay(alignment: .bottom) {
            if showToast {
                toastView
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .padding(.bottom, 100)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: showToast)
        .onAppear {
            if selectedProduct == nil { selectedProduct = products.first }
        }
        .onChange(of: products) { _, newProducts in
            if selectedProduct == nil { selectedProduct = newProducts.first }
        }
    }

    // MARK: - Form Card

    private var formCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            // 产品选择（必填）
            VStack(alignment: .leading, spacing: 8) {
                Text("选择产品")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(RPColor.textPrimary)

                if products.isEmpty {
                    HStack {
                        Image(systemName: "shippingbox")
                            .foregroundColor(RPColor.textTertiary)
                        Text("暂无产品，请先在产品库添加")
                            .font(.system(size: 14))
                            .foregroundColor(RPColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .frame(height: 46)
                    .background(RPColor.surfaceAlt)
                    .clipShape(RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous)
                            .stroke(RPColor.borderStrong, lineWidth: 1)
                    )
                } else {
                    Menu {
                        ForEach(products) { product in
                            Button(product.name) {
                                selectedProduct = product
                            }
                        }
                    } label: {
                        HStack {
                            Text(selectedProduct?.name ?? "请选择产品")
                                .font(.system(size: 14))
                                .foregroundColor(selectedProduct != nil ? RPColor.textPrimary : RPColor.textTertiary)
                            Spacer()
                            Image(systemName: "chevron.down")
                                .font(.system(size: 13))
                                .foregroundColor(RPColor.textTertiary)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 46)
                        .background(RPColor.surface)
                        .clipShape(RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous)
                                .stroke(RPColor.borderStrong, lineWidth: 1)
                        )
                    }
                }
            }

            // 补充卖点（选填）
            VStack(alignment: .leading, spacing: 8) {
                Text("补充卖点（选填）")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(RPColor.textPrimary)

                TextField("如：显白、不沾杯、适合秋冬...", text: $extraPoints, axis: .vertical)
                    .font(.system(size: 14))
                    .foregroundColor(RPColor.textPrimary)
                    .lineLimit(2...3)
                    .padding(12)
                    .background(RPColor.surfaceAlt)
                    .clipShape(RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous)
                            .stroke(RPColor.borderStrong, lineWidth: 1)
                    )
                    .onChange(of: extraPoints) { _, v in
                        if v.count > 100 { extraPoints = String(v.prefix(100)) }
                    }
            }

            // 词风 + 品类（选填）
            HStack(spacing: 12) {
                optionPicker(title: "词风偏好（选填）",
                             placeholder: "默认风格",
                             options: toneOptions,
                             selection: $tonePreference)

                optionPicker(title: "产品品类（选填）",
                             placeholder: "选择品类",
                             options: categoryOptions,
                             selection: $category)
            }

            // 目标人群（选填）
            VStack(alignment: .leading, spacing: 8) {
                Text("目标人群（选填）")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(RPColor.textPrimary)

                TextField("如：熬夜党、大学生、敏感肌...", text: $targetAudience)
                    .font(.system(size: 14))
                    .foregroundColor(RPColor.textPrimary)
                    .padding(.horizontal, 14)
                    .frame(height: 46)
                    .background(RPColor.surfaceAlt)
                    .clipShape(RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous)
                            .stroke(RPColor.borderStrong, lineWidth: 1)
                    )
            }

            // 生成按钮
            Button(action: generate) {
                HStack(spacing: 8) {
                    if isGenerating {
                        ProgressView().tint(.white).scaleEffect(0.8)
                    } else {
                        Image(systemName: "wand.and.sparkles")
                            .font(.system(size: 15))
                    }
                    Text(isGenerating ? "生成中..." : "一键生成文案")
                        .font(.system(size: 16, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(
                    RoundedRectangle(cornerRadius: RPRadius.lg, style: .continuous)
                        .fill(canGenerate ? RPColor.brand : RPColor.textTertiary)
                )
                .shadow(color: canGenerate ? RPColor.brand.opacity(0.3) : .clear, radius: 8, x: 0, y: 4)
            }
            .disabled(!canGenerate || isGenerating)
        }
        .padding(18)
        .background(RPColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous)
                .stroke(RPColor.border, lineWidth: 1)
        )
    }

    // MARK: - Skeleton Card

    private var skeletonCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            RoundedRectangle(cornerRadius: 6)
                .fill(RPColor.surfaceAlt)
                .frame(height: 16)
                .frame(maxWidth: .infinity)

            RoundedRectangle(cornerRadius: 6)
                .fill(RPColor.surfaceAlt)
                .frame(height: 12)
                .frame(maxWidth: .infinity)

            RoundedRectangle(cornerRadius: 6)
                .fill(RPColor.surfaceAlt)
                .frame(height: 12)
                .frame(maxWidth: 200)
        }
        .padding(18)
        .background(RPColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous)
                .stroke(RPColor.border, lineWidth: 1)
        )
        .redacted(reason: .placeholder)
        .shimmering()
    }

    // MARK: - Result Card

    private var resultCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("生成成功")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(RPColor.brand)
                    .clipShape(Capsule())
                Spacer()
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(generatedTitle)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(RPColor.textPrimary)

                Text(generatedBody)
                    .font(.system(size: 13))
                    .foregroundColor(RPColor.textSecondary)
                    .lineSpacing(4)
            }
            .padding(14)
            .background(RPColor.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous))

            Button(action: copyAll) {
                HStack(spacing: 6) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 14))
                    Text("一键复制全部")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundColor(RPColor.brand)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(RPColor.brand.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous)
                        .stroke(RPColor.brand.opacity(0.3), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            HStack(spacing: 4) {
                Image(systemName: "exclamationmark.circle")
                    .font(.system(size: 11))
                Text("如需风控检测请在 PC 端操作")
                    .font(.system(size: 11))
            }
            .foregroundColor(RPColor.textTertiary)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(18)
        .background(RPColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous)
                .stroke(RPColor.brand.opacity(0.2), lineWidth: 1)
        )
    }

    // MARK: - Helper Views

    private func optionPicker(title: String, placeholder: String, options: [String], selection: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(RPColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Menu {
                Button("默认") { selection.wrappedValue = "" }
                ForEach(options, id: \.self) { option in
                    Button(option) { selection.wrappedValue = option }
                }
            } label: {
                HStack {
                    Text(selection.wrappedValue.isEmpty ? placeholder : selection.wrappedValue)
                        .font(.system(size: 13))
                        .foregroundColor(selection.wrappedValue.isEmpty ? RPColor.textTertiary : RPColor.textPrimary)
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11))
                        .foregroundColor(RPColor.textTertiary)
                }
                .padding(.horizontal, 12)
                .frame(height: 40)
                .background(RPColor.surfaceAlt)
                .clipShape(RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous)
                        .stroke(RPColor.borderStrong, lineWidth: 1)
                )
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var toastView: some View {
        Text("已复制到剪贴板，粘贴到小红书发布吧！")
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(.white)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(Capsule().fill(Color.black.opacity(0.8)))
    }

    // MARK: - Logic

    private var canGenerate: Bool {
        selectedProduct != nil
    }

    private func generate() {
        guard let product = selectedProduct else { return }
        isGenerating = true
        showResult = false

        Task {
            defer {
                isGenerating = false
            }
            do {
                // 将补充卖点拆分为关键词数组，过滤空白
                let keywords: [String]? = extraPoints.isEmpty
                    ? nil
                    : extraPoints
                        .components(separatedBy: CharacterSet(charactersIn: "，,、 "))
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty }

                let requestBody = GenerationRequest(
                    productId: product.id.uuidString,
                    tone: tonePreference.isEmpty ? nil : tonePreference,
                    keywords: keywords,
                    lengthPreference: nil
                )

                struct GenerateEndpoint: Endpoint {
                    nonisolated let path = "/v1/generate"
                    nonisolated let method: HTTPMethod = .POST
                    nonisolated var headers: [String: String]? { ["Content-Type": "application/json"] }
                    nonisolated var queryParameters: [String: String]? { nil }
                    nonisolated var body: Data? { nil }
                }

                let response: GenerationResponse = try await APIClient.shared.request(
                    GenerateEndpoint(),
                    type: GenerationResponse.self,
                    body: requestBody
                )

                await MainActor.run {
                    generatedTitle = response.title
                    generatedBody = response.body
                    showResult = true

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
                }
            } catch {
                // 网络或服务端错误时回退为本地占位提示
                await MainActor.run {
                    generatedTitle = "生成失败"
                    generatedBody = "网络请求出错，请检查网络连接后重试。（\(error.localizedDescription)）"
                    showResult = true
                }
            }
        }
    }

    private func copyAll() {
        let fullText = generatedTitle + "\n\n" + generatedBody
        UIPasteboard.general.string = fullText
        showToast = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            showToast = false
        }
    }
}

// MARK: - Shimmer Modifier

private struct ShimmerModifier: ViewModifier {
    @State private var phase: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .overlay(
                LinearGradient(
                    gradient: Gradient(stops: [
                        .init(color: .clear, location: phase - 0.3),
                        .init(color: .white.opacity(0.4), location: phase),
                        .init(color: .clear, location: phase + 0.3)
                    ]),
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .allowsHitTesting(false)
            )
            .onAppear {
                withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) {
                    phase = 1.3
                }
            }
    }
}

private extension View {
    func shimmering() -> some View {
        modifier(ShimmerModifier())
    }
}

#Preview {
    NavigationStack {
        SimpleGeneratorView()
    }
}
