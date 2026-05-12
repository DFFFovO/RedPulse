import Foundation
import Combine
import SwiftUI

enum PresentedSheet: Identifiable, Equatable {
    case none
    case productEdit
    case settings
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
