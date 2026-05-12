import Foundation
import Combine
import SwiftUI

enum NavigationAction: Equatable {
    case product(id: String)
    case creation(productId: String)
    case alert(id: String)
    case dashboard
}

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
