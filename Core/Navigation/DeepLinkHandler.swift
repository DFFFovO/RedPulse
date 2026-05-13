//
//  DeepLinkHandler.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  深链接处理器。
//  解析 URL Scheme（redpulse://）和 Universal Link（redpulse.app）
//  中的路径参数，转化为应用内导航动作。
//

import Foundation
import Combine
import SwiftUI

// MARK: - NavigationAction

/// 应用内导航动作枚举，描述深链接或程序化导航的目标。
///
/// 每个 case 对应一个具体的页面跳转目标，附带必要的标识参数。
enum NavigationAction: Equatable {
    /// 跳转到指定产品详情页
    case product(id: String)
    /// 跳转到指定产品的文案创作页
    case creation(productId: String)
    /// 跳转到指定预警详情页
    case alert(id: String)
    /// 跳转到数据看板页
    case dashboard
}

// MARK: - DeepLinkHandler

/// 深链接解析与分发处理器。
///
/// 支持两种链接格式：
/// - **URL Scheme**：`redpulse://product/{uuid}`、`redpulse://creation/{uuid}` 等
/// - **Universal Link**：`https://redpulse.app/product/{uuid}` 等
///
/// 解析成功后将结果存入 `pendingAction`，由 `MainTabView` 监听并执行跳转。
final class DeepLinkHandler: ObservableObject {
    @Published var pendingAction: NavigationAction?

    func handleDeepLink(_ url: URL) -> Bool {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return false
        }

        guard let host = components.host else {
            return false
        }

        let pathComponents = components.path
            .split(separator: "/")
            .filter { !$0.isEmpty }
            .map(String.init)

        switch host {
        case "product":
            guard let productId = pathComponents.first, UUID(uuidString: productId) != nil else { return false }
            pendingAction = .product(id: productId)
            return true

        case "creation":
            guard let productId = pathComponents.first, UUID(uuidString: productId) != nil else { return false }
            pendingAction = .creation(productId: productId)
            return true

        case "monitor":
            guard let alertId = pathComponents.first, UUID(uuidString: alertId) != nil else { return false }
            pendingAction = .alert(id: alertId)
            return true

        case "dashboard":
            pendingAction = .dashboard
            return true

        default:
            return false
        }
    }

    func handleUniversalLink(_ userActivity: NSUserActivity) -> Bool {
        guard userActivity.activityType == NSUserActivityTypeBrowsingWeb,
              let url = userActivity.webpageURL,
              url.host == "redpulse.app" || url.host == "www.redpulse.app" else {
            return false
        }
        return handleDeepLink(url)
    }

    func consumePendingAction() {
        pendingAction = nil
    }
}
