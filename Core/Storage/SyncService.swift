//
//  SyncService.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  数据同步服务。
//  负责 SwiftData 本地数据与远端 API 之间的双向同步，
//  包括产品信息拉取、草稿上传、预警数据拉取，并具备离线容错能力。
//

import Foundation
import Combine
import SwiftData
import UIKit

// MARK: - DraftSyncDTO

/// 草稿同步数据传输对象，用于上传本地未同步的草稿到服务端。
struct DraftSyncDTO: Codable {
    let id: String
    let title: String
    let body: String
    let hashtags: [String]?
    let productId: String
    let productName: String
    let createdAt: Date
    let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case body
        case hashtags
        case productId
        case productName
        case createdAt
        case updatedAt
    }
}

struct ProductSyncDTO: Codable {
    let id: String
    let name: String
    let tonePreference: String?
    let sellingPoints: String?
    let targetAudience: String?
    let category: String?
    let priceRange: String?
    let notes: String?
    let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case tonePreference
        case sellingPoints
        case targetAudience
        case category
        case priceRange
        case notes
        case updatedAt
    }
}

private enum SyncEndpoint: Endpoint {
    case products
    case drafts
    case alerts

    nonisolated var path: String {
        switch self {
        case .products:
            return "/v1/products"
        case .drafts:
            return "/v1/sync/drafts"
        case .alerts:
            return "/v1/alerts"
        }
    }

    nonisolated var method: HTTPMethod {
        switch self {
        case .products:
            return .GET
        case .drafts:
            return .POST
        case .alerts:
            return .GET
        }
    }
}

@MainActor
final class SyncService: ObservableObject {
    @Published var isSyncing = false

    private let modelContext: ModelContext
    private let apiClient: APIClient

    init(modelContext: ModelContext, apiClient: APIClient = .shared) {
        self.modelContext = modelContext
        self.apiClient = apiClient
    }

    func syncProducts() async {
        guard !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }

        do {
            let serverProducts: [ProductSyncDTO] = try await apiClient.request(
                SyncEndpoint.products,
                type: [ProductSyncDTO].self
            )

            for serverProduct in serverProducts {
                let serverId = UUID(uuidString: serverProduct.id) ?? UUID()
                let fetchDescriptor = FetchDescriptor<ProductModel>(
                    predicate: #Predicate { $0.id == serverId }
                )
                let existing = try? modelContext.fetch(fetchDescriptor)

                if let localProduct = existing?.first {
                    localProduct.name = serverProduct.name
                    localProduct.tonePreference = serverProduct.tonePreference ?? localProduct.tonePreference
                    localProduct.sellingPoints = serverProduct.sellingPoints ?? localProduct.sellingPoints
                    localProduct.targetAudience = serverProduct.targetAudience ?? localProduct.targetAudience
                    localProduct.category = serverProduct.category ?? localProduct.category
                    localProduct.priceRange = serverProduct.priceRange ?? localProduct.priceRange
                    localProduct.notes = serverProduct.notes ?? localProduct.notes
                    localProduct.updatedAt = serverProduct.updatedAt
                } else {
                    let newProduct = ProductModel(
                        id: serverId,
                        name: serverProduct.name,
                        tonePreference: serverProduct.tonePreference ?? "活泼可爱",
                        sellingPoints: serverProduct.sellingPoints ?? "",
                        targetAudience: serverProduct.targetAudience ?? "",
                        category: serverProduct.category ?? "",
                        priceRange: serverProduct.priceRange ?? "",
                        notes: serverProduct.notes ?? "",
                        updatedAt: serverProduct.updatedAt
                    )
                    modelContext.insert(newProduct)
                }
            }

            try modelContext.save()
        } catch let error as APIClientError {
            if case .networkError = error {
                return
            }
            if case .requestFailed = error {
                return
            }
        } catch {
            if isOfflineError(error) {
                return
            }
        }
    }

    func syncDrafts() async {
        guard !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }

        let fetchDescriptor = FetchDescriptor<DraftModel>(
            predicate: #Predicate { $0.isUploaded == false }
        )

        guard let localDrafts = try? modelContext.fetch(fetchDescriptor), !localDrafts.isEmpty else {
            return
        }

        struct DraftBatchItem: Codable {
            let id: String
            let title: String
            let body: String
            let hashtags: [String]?
            let productId: String
            let productName: String
            let createdAt: Date
            let updatedAt: Date
        }
        struct DraftBatchRequest: Codable {
            let drafts: [DraftBatchItem]
        }
        struct SyncResult: Codable { let message: String }

        let items = localDrafts.map { draft in
            DraftBatchItem(
                id: draft.id.uuidString.lowercased(),
                title: draft.title,
                body: draft.body,
                hashtags: draft.hashtags,
                productId: draft.productId.uuidString.lowercased(),
                productName: draft.productName,
                createdAt: draft.createdAt,
                updatedAt: draft.updatedAt
            )
        }

        do {
            let _: SyncResult = try await apiClient.request(
                SyncEndpoint.drafts,
                type: SyncResult.self,
                body: DraftBatchRequest(drafts: items)
            )
            for draft in localDrafts {
                draft.isUploaded = true
                draft.updatedAt = Date()
            }
            try? modelContext.save()
        } catch let error as APIClientError {
            if case .networkError = error { return }
            if case .requestFailed = error { return }
        } catch {
            if isOfflineError(error) { return }
        }
    }

    func pullAlerts() async {
        guard !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }

        do {
            let serverAlerts: [AlertDTO] = try await apiClient.request(
                SyncEndpoint.alerts,
                type: [AlertDTO].self
            )

            let fetchDescriptor = FetchDescriptor<AlertCacheModel>()
            let cachedAlerts = try? modelContext.fetch(fetchDescriptor)
            let cachedIds = Set((cachedAlerts ?? []).map { $0.id })

            for serverAlert in serverAlerts {
                guard let alertId = UUID(uuidString: serverAlert.id) else { continue }
                if cachedIds.contains(alertId) { continue }

                let newAlert = AlertCacheModel(
                    id: alertId,
                    productName: serverAlert.title,
                    severity: serverAlert.severity,
                    comment: serverAlert.description,
                    source: serverAlert.type,
                    timestamp: serverAlert.createdAt,
                    isProcessed: serverAlert.isRead
                )
                modelContext.insert(newAlert)
            }

            let maxCachedAlerts = 100
            let allAlerts = try? modelContext.fetch(FetchDescriptor<AlertCacheModel>(
                sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
            ))
            if let allAlerts = allAlerts, allAlerts.count > maxCachedAlerts {
                let toDelete = allAlerts[maxCachedAlerts...]
                for alert in toDelete {
                    modelContext.delete(alert)
                }
            }

            try modelContext.save()
        } catch let error as APIClientError {
            if case .networkError = error {
                return
            }
            if case .requestFailed = error {
                return
            }
        } catch {
            if isOfflineError(error) {
                return
            }
        }
    }

    private func isOfflineError(_ error: Error) -> Bool {
        let nsError = error as NSError
        return nsError.domain == NSURLErrorDomain
    }
}
