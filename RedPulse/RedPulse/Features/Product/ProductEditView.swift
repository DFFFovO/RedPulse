import SwiftUI
import SwiftData

struct ProductEditView: View {
    @Environment(\.dismiss) private var dismiss

    @ObservedObject var service: ProductService
    var editProduct: ProductModel?

    @State private var name = ""
    @State private var tonePreference = "活泼可爱"
    @State private var sellingPoints = ""
    @State private var targetAudience = ""
    @State private var category = ""
    @State private var priceRange = ""
    @State private var notes = ""

    @State private var isLoading = false
    @State private var showDeleteAlert = false
    @State private var toastMessage: String?
    @State private var toastIsError = false
    @State private var nameError: String?

    private let toneOptions = ["活泼可爱", "专业理性", "文艺清新", "接地气口语化"]
    private let categoryOptions = ["美妆护肤", "食品饮料", "家居百货", "母婴用品", "服装配饰", "数码", "其他"]
    private let priceOptions = ["0-50元", "50-200元", "200-500元", "500元以上"]

    private let maxNameLength = 30
    private let maxSellingPointsLength = 500
    private let maxAudienceLength = 100
    private let maxNotesLength = 500

    private var isEditing: Bool {
        editProduct != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                nameSection
                toneSection
                sellingPointsSection
                targetAudienceSection
                categorySection
                priceSection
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
                    .onChange(of: name) { newValue in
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

    private var sellingPointsSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                TextEditor(text: $sellingPoints)
                    .frame(minHeight: 80)
                    .onChange(of: sellingPoints) { newValue in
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
                    .onChange(of: targetAudience) { newValue in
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
                    .onChange(of: notes) { newValue in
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
        tonePreference = product.tonePreference
        sellingPoints = product.sellingPoints
        targetAudience = product.targetAudience
        category = product.category
        priceRange = product.priceRange
        notes = product.notes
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
                product.tonePreference = tonePreference
                product.sellingPoints = sellingPoints
                product.targetAudience = targetAudience
                product.category = category
                product.priceRange = priceRange
                product.notes = notes
                try service.updateProduct(product)
                showToast(message: "产品已更新") {
                    dismiss()
                }
            } else {
                try service.addProduct(
                    name: name,
                    tone: tonePreference,
                    sellingPoints: sellingPoints,
                    targetAudience: targetAudience,
                    category: category,
                    priceRange: priceRange,
                    notes: notes
                )
                showToast(message: "产品已添加") {
                    dismiss()
                }
            }
        } catch let error as ValidationError {
            showToast(message: error.errorDescription ?? "保存失败", isError: true)
            isLoading = false
        } catch {
            showToast(message: "保存失败：\(error.localizedDescription)", isError: true)
            isLoading = false
        }
    }

    private func deleteProduct() {
        guard let product = editProduct else { return }
        isLoading = true
        do {
            try service.deleteProduct(product)
            showToast(message: "产品已删除") {
                dismiss()
            }
        } catch {
            showToast(message: "删除失败：\(error.localizedDescription)", isError: true)
            isLoading = false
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
