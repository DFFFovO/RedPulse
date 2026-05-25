//
//  ProductLibraryView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  产品库视图。
//  展示所有已建档的产品卡片网格，支持搜索过滤、
//  统计概览（已建档/本月生成/监控词）、长按预览和编辑。
//

import SwiftUI
import SwiftData

// MARK: - ProductLibraryView

/// 产品库主视图，展示用户的所有产品档案。
///
/// 核心功能：
/// - **统计栏**：已建档数、本月生成文案数、监控关键词总数
/// - **产品网格**：2 列瀑布流卡片，显示产品名称、规格、风格标签和元信息
/// - **搜索**：导航栏搜索框，按产品名称模糊匹配
/// - **快速预览**：长按产品卡片弹出详情浮层
/// - **空状态**：未添加产品时展示引导按钮
struct ProductLibraryView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \ProductModel.createdAt, order: .reverse)
    private var products: [ProductModel]

    @Query(sort: \DraftModel.createdAt, order: .reverse)
    private var allDrafts: [DraftModel]

    @StateObject private var service = ProductService()

    @State private var searchText = ""
    @State private var showEditSheet = false
    @State private var editingProduct: ProductModel?
    @State private var previewProduct: ProductModel?
    @State private var showPreview = false
    @State private var showGenerateAlert = false

    private let columns = [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)]

    var body: some View {
        ZStack {
            RPColor.background.ignoresSafeArea()

            VStack(spacing: 0) {
                statsBar
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 16)

                if filteredProducts.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 16) {
                            ForEach(filteredProducts) { product in
                                ProductCardView(
                                    product: product,
                                    draftCount: draftsCount(for: product.id)
                                )
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    editingProduct = product
                                    showEditSheet = true
                                }
                                .onLongPressGesture(minimumDuration: 0.5) {
                                    previewProduct = product
                                    showPreview = true
                                }
                            }
                        }
                        .padding(16)
                    }
                    .refreshable {
                        service.fetchProducts()
                    }
                }
            }
        }
        .searchable(text: $searchText, placement: .navigationBarDrawer, prompt: "搜索产品名称")
        .navigationTitle("产品库")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if !products.isEmpty {
                    Button {
                        editingProduct = nil
                        showEditSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
        }
        .sheet(isPresented: $showEditSheet) {
            ProductEditView(
                service: service,
                editProduct: editingProduct
            )
        }
        .overlay {
            if showPreview, let product = previewProduct {
                previewOverlay(product: product)
            }
        }
        .onAppear {
            service.configure(with: modelContext)
            service.fetchProducts()
        }
        .onChange(of: products.count) { _, _ in
            service.fetchProducts()
        }
    }

    private var statsBar: some View {
        HStack(spacing: 12) {
            statItem(title: "已建档", value: "\(products.count)", icon: "shippingbox.fill", kind: .brand)
            statItem(title: "本月生成", value: "\(currentMonthDraftCount)", icon: "sparkles", kind: .blue)
            statItem(title: "监控词", value: "\(monitoringWordCount)", icon: "exclamationmark.shield.fill", kind: .amber)
        }
    }

    private func statItem(title: String, value: String, icon: String, kind: RPBadgeKind) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(kind.bg)
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(kind.fg)
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(RPColor.textPrimary)
                Text(title)
                    .font(.system(size: 11))
                    .foregroundColor(RPColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .background(RPColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: RPRadius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RPRadius.lg, style: .continuous)
                .stroke(RPColor.border, lineWidth: 1)
        )
    }

    private var emptyState: some View {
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
                Text("还没有添加产品")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(RPColor.textPrimary)

                Text("添加第一个产品，开始管理你的\n小红书商品内容")
                    .font(.system(size: 13))
                    .foregroundColor(RPColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }

            VStack(spacing: 12) {
                Button {
                    editingProduct = nil
                    showEditSheet = true
                } label: {
                    Label("添加第一个产品", systemImage: "plus")
                        .font(.system(size: 15, weight: .semibold))
                }
                .buttonStyle(RPBrandButtonStyle(fullWidth: false, height: 46))

                Button(action: { showGenerateAlert = true }) {
                    Label("生成示例数据（测试用）", systemImage: "sparkles")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(RPColor.brand)
                }
                .buttonStyle(.bordered)
                .tint(RPColor.brand)
            }
            .padding(.horizontal, 28)

            Spacer()
        }
        .frame(maxWidth: .infinity)
        .alert("生成示例产品", isPresented: $showGenerateAlert) {
            Button("取消", role: .cancel) {}
            Button("生成") {
                generateSampleProducts()
            }
        } message: {
            Text("将生成 5 个示例产品方便测试。")
        }
    }

    private func previewOverlay(product: ProductModel) -> some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture {
                    showPreview = false
                }

            VStack(spacing: 16) {
                Text(product.name)
                    .font(.title2)
                    .fontWeight(.bold)

                RPBadge(text: product.tonePreference, kind: .pink)

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    if !product.productSpec.isEmpty {
                        labelRow(title: "产品规格", value: product.productSpec)
                    }
                    if !product.sellingPoints.isEmpty {
                        labelRow(title: "核心卖点", value: product.sellingPoints)
                    }
                    if !product.targetAudience.isEmpty {
                        labelRow(title: "目标人群", value: product.targetAudience)
                    }
                    if !product.category.isEmpty {
                        labelRow(title: "产品品类", value: product.category)
                    }
                    if !product.priceRange.isEmpty {
                        labelRow(title: "价格区间", value: product.priceRange)
                    }
                    if let kws = product.monitorKeywords, !kws.isEmpty {
                        labelRow(title: "监控关键词", value: kws.joined(separator: "、"))
                    }
                }

                HStack {
                    Button("关闭") {
                        showPreview = false
                    }
                    .buttonStyle(.bordered)

                    Button("编辑") {
                        showPreview = false
                        editingProduct = product
                        showEditSheet = true
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(RPColor.brand)
                }
                .padding(.top, 8)
            }
            .padding(24)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(.regularMaterial)
            )
            .padding(.horizontal, 40)
            .shadow(radius: 20)
            .transition(.scale.combined(with: .opacity))
        }
    }

    private func labelRow(title: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(width: 60, alignment: .leading)
            Text(value)
                .font(.subheadline)
                .foregroundColor(.primary)
            Spacer()
        }
    }

    private var filteredProducts: [ProductModel] {
        if searchText.isEmpty {
            return products
        }
        return products.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    private var currentMonthDraftCount: Int {
        let calendar = Calendar.current
        let now = Date()
        let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) ?? now
        return allDrafts.filter { $0.createdAt >= startOfMonth }.count
    }

    private var monitoringWordCount: Int {
        products.reduce(0) { $0 + ($1.monitorKeywords?.count ?? 0) }
    }

    private func draftsCount(for productId: UUID) -> Int {
        allDrafts.filter { $0.productId == productId }.count
    }

    private func generateSampleProducts() {
        let sampleData = [
            ("智能水杯", "500ml", "科技感、专业、现代", "精准温度监测|智能提醒|保温性能强|环保材质", "上班族、健身爱好者、办公室工作人群", "智能家居", "99-199元"),
            ("羽绒睡眠枕", "标准", "温暖、舒适、亲切", "贴身舒适|深度睡眠|透气吸湿|健康护颈", "睡眠质量差的人群、颈椎不适者、追求高品质生活的消费者", "家纺用品", "298-498元"),
            ("植物精油香薰机", "300ml", "舒适、自然、放松", "静音设计|智能定时|绿色环保|多色灯光", "家庭主妇、瑜伽爱好者、追求生活品质的女性", "香薰产品", "69-129元"),
            ("蓝牙无线耳机Pro", "标准", "年轻、潮酷、高端", "专业降噪|高保真音质|超长续航|舒适佩戴", "通勤族、音乐爱好者、商务人士、游戏玩家", "音频设备", "399-599元"),
            ("折叠式瑜伽垫", "5mm", "健康、活力、自然", "易于携带|防滑耐用|环保无味|多色选择", "瑜伽爱好者、健身房常客、家庭锻炼人群", "运动器材", "129-189元"),
        ]

        for (name, spec, tone, points, audience, category, price) in sampleData {
            let product = ProductModel(
                id: UUID(),
                name: name,
                productSpec: spec,
                tonePreference: tone,
                sellingPoints: points,
                targetAudience: audience,
                category: category,
                priceRange: price,
                notes: "示例产品，用于测试",
                monitorKeywords: [],
                imageDataList: []
            )
            modelContext.insert(product)
        }

        try? modelContext.save()
        service.fetchProducts()
    }
}

struct ProductCardView: View {
    let product: ProductModel
    let draftCount: Int

    private var monitorCount: Int { product.monitorKeywords?.count ?? 0 }
    private var imageCount: Int { product.imageDataList.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(product.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(RPColor.textPrimary)
                        .lineLimit(2)
                    if !product.productSpec.isEmpty {
                        Text(product.productSpec)
                            .font(.system(size: 11))
                            .foregroundColor(RPColor.textTertiary)
                    }
                }
                Spacer(minLength: 0)
                if let firstImage = product.imageDataList.first.flatMap({ UIImage(data: $0) }) {
                    Image(uiImage: firstImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 36, height: 36)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }

            if !product.tonePreference.isEmpty {
                RPBadge(text: product.tonePreference, kind: .pink)
            }

            Spacer(minLength: 0)

            HStack(spacing: 10) {
                metaItem(icon: "doc.text.fill", text: "\(draftCount) 篇")
                if monitorCount > 0 {
                    metaItem(icon: "bell.fill", text: "\(monitorCount) 词")
                }
                if imageCount > 0 {
                    metaItem(icon: "photo.fill", text: "\(imageCount) 图")
                }
            }
        }
        .padding(16)
        .frame(height: 156)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RPColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous)
                .stroke(RPColor.border, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 2)
    }

    private func metaItem(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10))
            Text(text)
                .font(.system(size: 11))
        }
        .foregroundColor(RPColor.textSecondary)
    }
}

struct TagView: View {
    let text: String
    let color: Color
    var textColor: Color = .primary

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(textColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color)
            .clipShape(Capsule())
    }
}
