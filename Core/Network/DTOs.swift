//
//  DTOs.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  数据传输对象（DTO）集合。
//  定义与后端 API 通信所需的所有请求/响应模型，
//  涵盖认证、产品、文案生成、风险检测、配图生成、预警和数据看板模块。
//

import Foundation

// MARK: - Auth

public struct LoginRequest: Codable {
    public let phone: String
    public let code: String

    enum CodingKeys: String, CodingKey {
        case phone
        case code
    }

    public init(phone: String, code: String) {
        self.phone = phone
        self.code = code
    }
}

public struct UserDTO: Codable {
    public let id: String
    public let phone: String
    public let nickname: String?
    public let avatar: String?

    enum CodingKeys: String, CodingKey {
        case id
        case phone
        case nickname
        case avatar
    }
}

public struct LoginResponse: Codable {
    public let token: String
    public let expiresAt: Date
    public let user: UserDTO

    enum CodingKeys: String, CodingKey {
        case token
        case expiresAt
        case user
    }
}

public struct RefreshTokenRequest: Codable {
    public let token: String

    enum CodingKeys: String, CodingKey {
        case token
    }

    public init(token: String) {
        self.token = token
    }
}

public struct RefreshTokenResponse: Codable {
    public let token: String
    public let expiresAt: Date

    enum CodingKeys: String, CodingKey {
        case token
        case expiresAt
    }
}

// MARK: - Product

public struct ProductDTO: Codable {
    public let id: String
    public let name: String
    public let tonePreference: String?
    public let sellingPoints: String?
    public let targetAudience: String?
    public let category: String?
    public let priceRange: String?
    public let createdAt: Date
    public let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case tonePreference
        case sellingPoints
        case targetAudience
        case category
        case priceRange
        case createdAt
        case updatedAt
    }
}

// MARK: - Generation

public struct GenerationRequest: Codable {
    public let productId: String
    public let tone: String?
    public let keywords: [String]?
    public let lengthPreference: String?

    enum CodingKeys: String, CodingKey {
        case productId
        case tone
        case keywords
        case lengthPreference
    }

    public init(productId: String, tone: String? = nil, keywords: [String]? = nil, lengthPreference: String? = nil) {
        self.productId = productId
        self.tone = tone
        self.keywords = keywords
        self.lengthPreference = lengthPreference
    }
}

public struct GenerationResponse: Codable {
    public let title: String
    public let body: String
    public let hashtags: [String]
    public let toneUsed: String?

    enum CodingKeys: String, CodingKey {
        case title
        case body
        case hashtags
        case toneUsed
    }
}

// MARK: - Risk Check

public struct RiskCheckRequest: Codable {
    public let content: String

    enum CodingKeys: String, CodingKey {
        case content
    }

    public init(content: String) {
        self.content = content
    }
}

public struct RiskWord: Codable {
    public let word: String
    public let category: String
    public let position: Int

    enum CodingKeys: String, CodingKey {
        case word
        case category
        case position
    }
}

public struct RiskCheckResponse: Codable {
    public let riskWords: [RiskWord]
    public let safetyScore: Int
    public let totalChecked: Int

    enum CodingKeys: String, CodingKey {
        case riskWords
        case safetyScore
        case totalChecked
    }
}

// MARK: - Image Generation

public struct ImageGenerateRequest: Codable {
    public let prompt: String
    public let style: String?
    public let count: Int?

    enum CodingKeys: String, CodingKey {
        case prompt
        case style
        case count
    }

    public init(prompt: String, style: String? = nil, count: Int? = nil) {
        self.prompt = prompt
        self.style = style
        self.count = count
    }
}

public struct ImageGenerateResponse: Codable {
    public let images: [String]

    enum CodingKeys: String, CodingKey {
        case images
    }
}

// MARK: - Alert

public struct AlertDTO: Codable {
    public let id: String
    public let type: String
    public let severity: String
    public let title: String
    public let description: String
    public let productId: String?
    public let isRead: Bool
    public let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case type
        case severity
        case title
        case description
        case productId
        case isRead
        case createdAt
    }
}

// MARK: - Dashboard

public struct DashboardDTO: Codable {
    public let totalProducts: Int
    public let totalGenerations: Int
    public let todayGenerations: Int
    public let activeAlerts: Int
    public let averageSafetyScore: Double
    public let riskTrend: [RiskTrendPoint]
    public let detectionCount: Int
    public let recentTrend: [RiskTrendPoint]

    enum CodingKeys: String, CodingKey {
        case totalProducts
        case totalGenerations
        case todayGenerations
        case activeAlerts
        case averageSafetyScore
        case riskTrend
        case detectionCount
        case recentTrend
    }
}

public struct RiskTrendPoint: Codable {
    public let date: String
    public let score: Double

    enum CodingKeys: String, CodingKey {
        case date
        case score
    }
}
