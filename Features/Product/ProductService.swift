//
//  ProductService.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  产品数据服务层。
//  封装 SwiftData 的增删改查操作，提供产品名称校验、
//  数量上限控制（最多 5 个），以及与视图层解耦的数据访问接口。
//

import Foundation
import Combine
import SwiftData

// MARK: - ValidationError

/// 产品数据校验错误枚举。
///
/// 当产品名称为空、超长或重复时抛出对应错误，
/// 附带本地化的用户友好错误描述。
enum ValidationError: Error, LocalizedError, Equatable {
    case emptyName
    case nameTooLong(Int)
    case duplicateName(String)

    var errorDescription: String? {
        switch self {
        case .emptyName:
            return "产品名称不能为空"
        case .nameTooLong(let max):
            return "产品名称不能超过\(max)个字符"
        case .duplicateName(let name):
            return "「\(name)」已存在，请勿重复添加"
        }
    }
}

@MainActor
final class ProductService: ObservableObject {
    @Published var products: [ProductModel] = []

    private var modelContext: ModelContext?

    func configure(with context: ModelContext) {
        modelContext = context
    }

    func fetchProducts() {
        guard let context = modelContext else { return }
        let descriptor = FetchDescriptor<ProductModel>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        products = (try? context.fetch(descriptor)) ?? []
    }

    func addProduct(
        name: String,
        productSpec: String = "",
        tone: String,
        sellingPoints: String,
        targetAudience: String,
        category: String,
        priceRange: String,
        notes: String,
        monitorKeywords: [String] = [],
        imageDataList: [Data] = []
    ) throws {
        guard let context = modelContext else { return }

        if let error = validateName(name, excludingId: nil) {
            throw error
        }

        let product = ProductModel(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            productSpec: productSpec.trimmingCharacters(in: .whitespacesAndNewlines),
            tonePreference: tone,
            sellingPoints: sellingPoints,
            targetAudience: targetAudience,
            category: category,
            priceRange: priceRange,
            notes: notes,
            monitorKeywords: monitorKeywords,
            imageDataList: imageDataList
        )
        context.insert(product)
        try context.save()
        fetchProducts()
    }

    func updateProduct(_ product: ProductModel) throws {
        guard let context = modelContext else { return }
        product.updatedAt = Date()
        try context.save()
        fetchProducts()
    }

    func deleteProduct(_ product: ProductModel) throws {
        guard let context = modelContext else { return }
        context.delete(product)
        try context.save()
        fetchProducts()
    }

    func validateName(_ name: String, excludingId: UUID? = nil) -> ValidationError? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return .emptyName
        }
        if trimmed.count > 30 {
            return .nameTooLong(30)
        }
        let isDuplicate = products.contains { existing in
            if let excludeId = excludingId {
                return existing.id != excludeId && existing.name == trimmed
            }
            return existing.name == trimmed
        }
        if isDuplicate {
            return .duplicateName(trimmed)
        }
        return nil
    }

    var hasReachedMaxProducts: Bool {
        products.count >= 5
    }

    var totalProductsCount: Int {
        products.count
    }
}
