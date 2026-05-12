import SwiftUI
import SwiftData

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

    private let columns = [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)]

    var body: some View {
        VStack(spacing: 0) {
            statsBar
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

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
        HStack(spacing: 0) {
            statItem(title: "已建档", value: "\(products.count)")
            Spacer()
            statItem(title: "本月生成", value: "\(currentMonthDraftCount)")
            Spacer()
            statItem(title: "监控词", value: "\(monitoringWordCount)")
        }
        .padding(.horizontal, 4)
    }

    private func statItem(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3)
                .fontWeight(.bold)
                .foregroundColor(.primary)
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "shippingbox")
                .font(.system(size: 64))
                .foregroundColor(.orange.opacity(0.6))

            Text("还没有添加产品")
                .font(.headline)
                .foregroundColor(.secondary)

            Text("添加第一个产品，开始管理你的\n小红书商品内容")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)

            Button {
                editingProduct = nil
                showEditSheet = true
            } label: {
                Label("添加第一个宝贝", systemImage: "plus.circle.fill")
                    .font(.headline)
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Color.orange)
                    .clipShape(Capsule())
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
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

                TagView(text: product.tonePreference, color: .orange)

                Divider()

                VStack(alignment: .leading, spacing: 8) {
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
                    .tint(.orange)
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
        0
    }

    private func draftsCount(for productId: UUID) -> Int {
        allDrafts.filter { $0.productId == productId }.count
    }
}

struct ProductCardView: View {
    let product: ProductModel
    let draftCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(product.name)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .lineLimit(2)
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.orange)
                    .clipShape(Capsule())

                Spacer(minLength: 0)
            }

            TagView(text: product.tonePreference, color: .orange.opacity(0.15), textColor: .orange)

            Spacer()

            HStack(spacing: 4) {
                Image(systemName: "doc.text")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Text("生成\(draftCount)篇")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(12)
        .frame(height: 140)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemGray6))
        )
    }
}

struct TagView: View {
    let text: String
    let color: Color
    var textColor: Color = .primary

    var body: some View {
        Text(text)
            .font(.caption2)
            .fontWeight(.medium)
            .foregroundColor(textColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color)
            .clipShape(Capsule())
    }
}
