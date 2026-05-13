//
//  NavigationRouter.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  导航路由器。
//  集中管理各 Tab 页的 NavigationStack 路径和 Sheet 弹出状态，
//  为程序化导航提供统一入口。
//

import Foundation
import Combine
import SwiftUI

// MARK: - PresentedSheet

/// 当前展示的模态 Sheet 类型枚举。
///
/// 用于统一管理全局 Sheet 弹出状态，避免多个 `.sheet` 修饰符冲突。
enum PresentedSheet: Identifiable, Equatable {
    /// 无 Sheet 展示
    case none
    /// 产品编辑 Sheet
    case productEdit
    /// 设置页 Sheet
    case settings
    /// 预警详情 Sheet
    case alertDetail

    var id: String {
        switch self {
        case .none: return "none"
        case .productEdit: return "productEdit"
        case .settings: return "settings"
        case .alertDetail: return "alertDetail"
        }
    }
}

// MARK: - NavigationRouter

/// 全局导航路由器，集中管理所有 Tab 的导航路径。
///
/// 每个 Tab 拥有独立的 `NavigationStack` 路径数组，
/// 通过 `@Published` 属性驱动视图更新。支持以下导航操作：
/// - 跨 Tab 跳转（自动切换 `selectedTab`）
/// - 路径压栈与弹出
/// - 模态 Sheet 展示与关闭
/// - 一键返回根视图（`popToRoot`）
final class NavigationRouter: ObservableObject {
    @Published var selectedTab: Int = 0
    @Published var productLibraryPath: [NavigationAction] = []
    @Published var creationPath: [NavigationAction] = []
    @Published var monitorPath: [NavigationAction] = []
    @Published var dataPath: [NavigationAction] = []
    @Published var presentedSheet: PresentedSheet = .none

    private var currentPath: [NavigationAction] {
        get {
            switch selectedTab {
            case 0: return productLibraryPath
            case 1: return creationPath
            case 2: return monitorPath
            case 3: return dataPath
            default: return []
            }
        }
        set {
            switch selectedTab {
            case 0: productLibraryPath = newValue
            case 1: creationPath = newValue
            case 2: monitorPath = newValue
            case 3: dataPath = newValue
            default: break
            }
        }
    }

    func navigateToProduct(id: String) {
        selectedTab = 0
        productLibraryPath.append(.product(id: id))
    }

    func navigateToCreation(productId: String) {
        selectedTab = 1
        creationPath.append(.creation(productId: productId))
    }

    func navigateToAlert(id: String) {
        selectedTab = 2
        monitorPath.append(.alert(id: id))
    }

    func navigateToDashboard() {
        selectedTab = 3
        dataPath.removeAll()
    }

    func presentSheet(_ sheet: PresentedSheet) {
        guard sheet != .none else { return }
        presentedSheet = sheet
    }

    func dismissSheet() {
        presentedSheet = .none
    }

    func popToRoot() {
        switch selectedTab {
        case 0: productLibraryPath.removeAll()
        case 1: creationPath.removeAll()
        case 2: monitorPath.removeAll()
        case 3: dataPath.removeAll()
        default: break
        }
    }

    func handleNavigationAction(_ action: NavigationAction) {
        switch action {
        case .product(let id):
            navigateToProduct(id: id)
        case .creation(let productId):
            navigateToCreation(productId: productId)
        case .alert(let id):
            navigateToAlert(id: id)
        case .dashboard:
            navigateToDashboard()
        }
    }
}
