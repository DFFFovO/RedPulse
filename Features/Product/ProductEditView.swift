//
//  ProductEditView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  产品编辑视图。
//  提供产品信息的完整表单编辑界面，支持新增和编辑模式，
//  包含名称校验、规格、风格偏好、卖点、目标人群、品类、
//  价格区间、监控关键词、参考图片和备注等字段。
//

import SwiftUI
import SwiftData
import PhotosUI

// MARK: - ProductEditView

/// 产品新增/编辑表单视图。
///
/// 根据 `editProduct` 是否为 `nil` 自动切换新增/编辑模式。
/// 提供完整的表单验证：
/// - 产品名称：2-30 字符，不可为空，不允许重名
/// - 产品规格：最多 10 字符
/// - 核心卖点/备注：最多 500 字符
/// - 目标人群：最多 100 字符
/// - 监控关键词：最多 20 个，每词不超过 20 字
/// - 参考图片：最多 9 张，单张自动压缩至 5MB
struct ProductEditView: View {
    @Environment(\.dismiss) private var dismiss

    @ObservedObject var service: ProductService
    var editProduct: ProductModel?

    @State private var name = ""
    @State private var productSpec = ""
    @State private var tonePreference = "活泼可爱"
    @State private var sellingPoints = ""
    @State private var targetAudience = ""
    @State private var category = ""
    @State private var priceRange = ""
    @State private var notes = ""
    @State private var monitorKeywords: [String] = []
    @State private var keywordInput: String = ""
    @State private var imageDataList: [Data] = []
    @State private var photoPickerItems: [PhotosPickerItem] = []

    @State private var isLoading = false
    @State private var showDeleteAlert = false
    @State private var toastMessage: String?
    @State private var toastIsError = false
    @State private var nameError: String?

    private let toneOptions = ["活泼可爱", "专业理性", "文艺清新", "接地气口语化"]
    private let categoryOptions = ["美妆护肤", "香水彩妆", "个人护理", "其他"]
    private let priceOptions = ["50元以下", "50-200元", "200-500元", "500元以上"]

    private let maxNameLength = 30
    private let maxSpecLength = 10
    private let maxSellingPointsLength = 500
    private let maxAudienceLength = 100
    private let maxNotesLength = 500
    private let maxKeywordLength = 20
    private let maxKeywordCount = 20
    private let maxImageCount = 9
    private let maxImageBytes = 5 * 1024 * 1024

    private var isEditing: Bool {
        editProduct != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                nameSection
                specSection
                toneSection
                sellingPointsSection
                targetAudienceSection
                categorySection
                priceSection
                monitorKeywordsSection
                imagesSection
                notesSection

                if isEditing {
                    deleteSection
                }
            }
            .scrollContentBackground(.hidden)
            .background(RPColor.background)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isEditing ? "编辑产品" : "添加产品")
            .navigationBarTitleDisplayMode(.inline)
            .tint(RPColor.brand)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    saveButton
                }
            }
            .alert("确认删除", isPresented: $showDeleteAlert) {
                Button("取消", role: .cancel) {}
                Button("删除", role: .destructive) {
                    deleteProduct()
                }
            } message: {
                Text("确定要删除「\(editProduct?.name ?? "")」吗？此操作不可撤销。")
            }
            .overlay {
                if let message = toastMessage {
                    toastView(message: message, isError: toastIsError)
                }
            }
            .onAppear {
                populateFields()
            }
        }
    }

    private var nameSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                TextField("请输入产品名称（2-30个字符）", text: $name)
                    .textInputAutocapitalization(.never)
                    .onChange(of: name) { _, newValue in
                        if newValue.count > maxNameLength {
                            name = String(newValue.prefix(maxNameLength))
                        }
                        validateNameInput()
                    }

                HStack {
                    if let error = nameError {
                        Text(error)
                            .font(.caption)
                            .foregroundColor(RPColor.danger)
                    }
                    Spacer()
                    Text("\(name.count)/\(maxNameLength)")
                        .font(.caption)
                        .foregroundColor(name.count > maxNameLength ? RPColor.danger : .secondary)
                }
            }
        } header: {
            Text("产品名称")
        }
    }

    private var specSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                TextField("如：50ml / 10片装 / 120g", text: $productSpec)
                    .onChange(of: productSpec) { _, newValue in
                        if newValue.count > maxSpecLength {
                            productSpec = String(newValue.prefix(maxSpecLength))
                        }
                    }
                HStack {
                    Spacer()
                    Text("\(productSpec.count)/\(maxSpecLength)")
                        .font(.caption)
                        .foregroundColor(productSpec.count > maxSpecLength ? RPColor.danger : .secondary)
                }
            }
        } header: {
            Text("产品规格")
        } footer: {
            Text("可选，最多 10 个字符")
        }
    }

    private var toneSection: some View {
        Section {
            Picker("词风偏好", selection: $tonePreference) {
                ForEach(toneOptions, id: \.self) { option in
                    Text(option).tag(option)
                }
            }
        } header: {
            Text("词风偏好")
        }
    }

    private var monitorKeywordsSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    TextField("输入关键词后回车添加", text: $keywordInput)
                        .submitLabel(.done)
                        .onSubmit { addKeyword() }
                        .onChange(of: keywordInput) { _, newValue in
                            if newValue.count > maxKeywordLength {
                                keywordInput = String(newValue.prefix(maxKeywordLength))
                            }
                        }

                    Button(action: addKeyword) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 22))
                            .foregroundColor(canAddKeyword ? RPColor.brand : RPColor.textTertiary)
                    }
                    .disabled(!canAddKeyword)
                }

                if !monitorKeywords.isEmpty {
                    FlowChips(items: monitorKeywords) { keyword in
                        monitorKeywords.removeAll { $0 == keyword }
                    }
                }
            }
        } header: {
            Text("监控关键词")
        } footer: {
            Text("用于舆情监控。最多 \(maxKeywordCount) 个，每词不超过 \(maxKeywordLength) 字。当前 \(monitorKeywords.count)/\(maxKeywordCount)")
        }
    }

    private var imagesSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 80, maximum: 100), spacing: 10)], spacing: 10) {
                    ForEach(Array(imageDataList.enumerated()), id: \.offset) { index, data in
                        ZStack(alignment: .topTrailing) {
                            if let ui = UIImage(data: data) {
                                Image(uiImage: ui)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 80, height: 80)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            } else {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(RPColor.surfaceAlt)
                                    .frame(width: 80, height: 80)
                            }
                            Button {
                                imageDataList.remove(at: index)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 18))
                                    .foregroundColor(.white)
                                    .background(Circle().fill(Color.black.opacity(0.45)))
                            }
                            .offset(x: 6, y: -6)
                        }
                    }

                    if imageDataList.count < maxImageCount {
                        PhotosPicker(
                            selection: $photoPickerItems,
                            maxSelectionCount: maxImageCount - imageDataList.count,
                            matching: .images
                        ) {
                            VStack(spacing: 4) {
                                Image(systemName: "plus")
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundColor(RPColor.brand)
                                Text("添加")
                                    .font(.caption2)
                                    .foregroundColor(RPColor.textSecondary)
                            }
                            .frame(width: 80, height: 80)
                            .background(RPColor.brandTintBg)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(RPColor.brand.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                            )
                        }
                        .onChange(of: photoPickerItems) { _, newItems in
                            Task { await loadPickedImages(newItems) }
                        }
                    }
                }
            }
        } header: {
            Text("产品参考图")
        } footer: {
            Text("可选。AI 配图生成的视觉锚点。最多 \(maxImageCount) 张，单张自动压缩至 5MB 内。当前 \(imageDataList.count)/\(maxImageCount)")
        }
    }

    private var sellingPointsSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                TextEditor(text: $sellingPoints)
                    .frame(minHeight: 80)
                    .onChange(of: sellingPoints) { _, newValue in
                        if newValue.count > maxSellingPointsLength {
                            sellingPoints = String(newValue.prefix(maxSellingPointsLength))
                        }
                    }

                HStack {
                    Spacer()
                    Text("\(sellingPoints.count)/\(maxSellingPointsLength)")
                        .font(.caption)
                        .foregroundColor(sellingPoints.count > maxSellingPointsLength ? RPColor.danger : .secondary)
                }
            }
        } header: {
            Text("核心卖点")
        } footer: {
            Text("可选，最多500个字符")
        }
    }

    private var targetAudienceSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                TextField("例如：25-35岁职场女性", text: $targetAudience)
                    .onChange(of: targetAudience) { _, newValue in
                        if newValue.count > maxAudienceLength {
                            targetAudience = String(newValue.prefix(maxAudienceLength))
                        }
                    }

                HStack {
                    Spacer()
                    Text("\(targetAudience.count)/\(maxAudienceLength)")
                        .font(.caption)
                        .foregroundColor(targetAudience.count > maxAudienceLength ? RPColor.danger : .secondary)
                }
            }
        } header: {
            Text("目标人群")
        } footer: {
            Text("可选，最多100个字符")
        }
    }

    private var categorySection: some View {
        Section {
            Picker("产品品类", selection: $category) {
                Text("请选择").tag("")
                ForEach(categoryOptions, id: \.self) { option in
                    Text(option).tag(option)
                }
            }
        } header: {
            Text("产品品类")
        }
    }

    private var priceSection: some View {
        Section {
            Picker("价格区间", selection: $priceRange) {
                Text("请选择").tag("")
                ForEach(priceOptions, id: \.self) { option in
                    Text(option).tag(option)
                }
            }
        } header: {
            Text("价格区间")
        }
    }

    private var notesSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                TextEditor(text: $notes)
                    .frame(minHeight: 80)
                    .onChange(of: notes) { _, newValue in
                        if newValue.count > maxNotesLength {
                            notes = String(newValue.prefix(maxNotesLength))
                        }
                    }

                HStack {
                    Spacer()
                    Text("\(notes.count)/\(maxNotesLength)")
                        .font(.caption)
                        .foregroundColor(notes.count > maxNotesLength ? RPColor.danger : .secondary)
                }
            }
        } header: {
            Text("备注")
        } footer: {
            Text("可选，最多500个字符")
        }
    }

    private var deleteSection: some View {
        Section {
            Button(role: .destructive) {
                showDeleteAlert = true
            } label: {
                HStack {
                    Spacer()
                    Text("删除产品")
                    Spacer()
                }
            }
        }
    }

    private var saveButton: some View {
        Button {
            saveProduct()
        } label: {
            if isLoading {
                ProgressView()
                    .progressViewStyle(.circular)
                    .scaleEffect(0.8)
                    .tint(RPColor.brand)
            } else {
                Text("保存")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(isFormValid ? RPColor.brand : RPColor.textTertiary)
            }
        }
        .disabled(isLoading || !isFormValid)
    }

    private var isFormValid: Bool {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmedName.isEmpty && trimmedName.count <= maxNameLength && nameError == nil
    }

    private func validateNameInput() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty && !name.isEmpty {
            nameError = "产品名称不能为空"
            return
        }
        if let product = editProduct {
            nameError = service.validateName(name, excludingId: product.id)?.errorDescription
        } else {
            nameError = service.validateName(name)?.errorDescription
        }
    }

    private func populateFields() {
        guard let product = editProduct else { return }
        name = product.name
        productSpec = product.productSpec
        tonePreference = product.tonePreference
        sellingPoints = product.sellingPoints
        targetAudience = product.targetAudience
        category = product.category
        priceRange = product.priceRange
        notes = product.notes
        monitorKeywords = product.monitorKeywords ?? []
        imageDataList = product.imageDataList
    }

    private func saveProduct() {
        guard isFormValid else { return }

        if !isEditing && service.hasReachedMaxProducts {
            showToast(message: "最多只能添加5个产品", isError: true)
            return
        }

        isLoading = true

        do {
            if let product = editProduct {
                product.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
                product.productSpec = productSpec.trimmingCharacters(in: .whitespacesAndNewlines)
                product.tonePreference = tonePreference
                product.sellingPoints = sellingPoints
                product.targetAudience = targetAudience
                product.category = category
                product.priceRange = priceRange
                product.notes = notes
                product.monitorKeywords = monitorKeywords
                product.imageDataList = imageDataList
                try service.updateProduct(product)
                isLoading = false
                showToast(message: "产品已更新") {
                    dismiss()
                }
            } else {
                try service.addProduct(
                    name: name,
                    productSpec: productSpec,
                    tone: tonePreference,
                    sellingPoints: sellingPoints,
                    targetAudience: targetAudience,
                    category: category,
                    priceRange: priceRange,
                    notes: notes,
                    monitorKeywords: monitorKeywords,
                    imageDataList: imageDataList
                )
                isLoading = false
                showToast(message: "产品已添加") {
                    dismiss()
                }
            }
        } catch let error as ValidationError {
            isLoading = false
            showToast(message: error.errorDescription ?? "保存失败", isError: true)
        } catch {
            isLoading = false
            showToast(message: "保存失败：\(error.localizedDescription)", isError: true)
        }
    }

    // MARK: - Monitor keyword helpers

    private var canAddKeyword: Bool {
        let trimmed = keywordInput.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty
            && trimmed.count <= maxKeywordLength
            && monitorKeywords.count < maxKeywordCount
            && !monitorKeywords.contains(trimmed)
    }

    private func addKeyword() {
        let trimmed = keywordInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard monitorKeywords.count < maxKeywordCount else {
            showToast(message: "监控关键词最多 \(maxKeywordCount) 个", isError: true)
            return
        }
        guard !monitorKeywords.contains(trimmed) else {
            showToast(message: "该关键词已存在", isError: true)
            keywordInput = ""
            return
        }
        monitorKeywords.append(trimmed)
        keywordInput = ""
    }

    // MARK: - Image helpers

    private func loadPickedImages(_ items: [PhotosPickerItem]) async {
        for item in items {
            if imageDataList.count >= maxImageCount { break }
            guard let data = try? await item.loadTransferable(type: Data.self) else { continue }
            let compressed = compressImageData(data)
            await MainActor.run {
                if imageDataList.count < maxImageCount {
                    imageDataList.append(compressed)
                }
            }
        }
        await MainActor.run { photoPickerItems.removeAll() }
    }

    private func compressImageData(_ data: Data) -> Data {
        guard data.count > maxImageBytes else { return data }
        guard let image = UIImage(data: data) else { return data }
        var quality: CGFloat = 0.8
        var result = image.jpegData(compressionQuality: quality) ?? data
        while result.count > maxImageBytes && quality > 0.2 {
            quality -= 0.15
            result = image.jpegData(compressionQuality: quality) ?? result
        }
        return result
    }

    private func deleteProduct() {
        guard let product = editProduct else { return }
        isLoading = true
        do {
            try service.deleteProduct(product)
            isLoading = false
            showToast(message: "产品已删除") {
                dismiss()
            }
        } catch {
            isLoading = false
            showToast(message: "删除失败：\(error.localizedDescription)", isError: true)
        }
    }

    private func showToast(message: String, isError: Bool = false, completion: (() -> Void)? = nil) {
        toastMessage = message
        toastIsError = isError
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            toastMessage = nil
            completion?()
        }
    }

    private func toastView(message: String, isError: Bool) -> some View {
        VStack {
            Spacer()
            Text(message)
                .font(.subheadline)
                .foregroundColor(.white)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(isError ? RPColor.danger : RPColor.success)
                .clipShape(Capsule())
                .shadow(radius: 8)
                .padding(.bottom, 32)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
        .animation(.spring(response: 0.3), value: toastMessage != nil)
    }
}

// MARK: - FlowChips (used for monitor keywords)

private struct FlowChips: View {
    let items: [String]
    let onRemove: (String) -> Void

    var body: some View {
        FlowLayoutChip(spacing: 8) {
            ForEach(items, id: \.self) { item in
                HStack(spacing: 6) {
                    Text(item)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(RPColor.brand)
                    Button {
                        onRemove(item)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(RPColor.brand.opacity(0.7))
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(RPColor.brandTintBg)
                .clipShape(Capsule())
            }
        }
    }
}

private struct FlowLayoutChip: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var rowWidth: CGFloat = 0
        var rowHeight: CGFloat = 0
        var totalHeight: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if rowWidth + size.width > width && rowWidth > 0 {
                totalHeight += rowHeight + spacing
                rowWidth = 0
                rowHeight = 0
            }
            rowWidth += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        totalHeight += rowHeight
        return CGSize(width: width.isFinite ? width : rowWidth, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x: CGFloat = bounds.minX
        var y: CGFloat = bounds.minY
        var rowHeight: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            sub.place(at: CGPoint(x: x, y: y), proposal: .unspecified)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
