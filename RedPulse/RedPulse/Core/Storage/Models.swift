import Foundation
import SwiftData

final class HashtagsValueTransformer: ValueTransformer {
    override class func transformedValueClass() -> AnyClass { NSData.self }
    override class func allowsReverseTransformation() -> Bool { true }

    override func transformedValue(_ value: Any?) -> Any? {
        guard let strings = value as? [String] else { return nil }
        return try? NSKeyedArchiver.archivedData(withRootObject: strings as NSArray, requiringSecureCoding: true)
    }

    override func reverseTransformedValue(_ value: Any?) -> Any? {
        guard let data = value as? Data else { return nil }
        return try? NSKeyedUnarchiver.unarchivedObject(ofClasses: [NSArray.self, NSString.self], from: data) as? [String]
    }
}

@Model
final class ProductModel {
    @Attribute(.unique) var id: UUID
    var name: String
    var productSpec: String = ""
    var tonePreference: String
    var sellingPoints: String
    var targetAudience: String
    var category: String
    var priceRange: String
    var notes: String
    @Attribute(.transformable(by: HashtagsValueTransformer.self)) var monitorKeywords: [String]? = []
    @Attribute(.externalStorage) var imageDataList: [Data] = []
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        productSpec: String = "",
        tonePreference: String = "活泼可爱",
        sellingPoints: String = "",
        targetAudience: String = "",
        category: String = "",
        priceRange: String = "",
        notes: String = "",
        monitorKeywords: [String] = [],
        imageDataList: [Data] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.productSpec = productSpec
        self.tonePreference = tonePreference
        self.sellingPoints = sellingPoints
        self.targetAudience = targetAudience
        self.category = category
        self.priceRange = priceRange
        self.notes = notes
        self.monitorKeywords = monitorKeywords
        self.imageDataList = imageDataList
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

@Model
final class DraftModel {
    @Attribute(.unique) var id: UUID
    var title: String
    var body: String
    @Attribute(.transformable(by: HashtagsValueTransformer.self)) var hashtags: [String]?
    var productId: UUID
    var productName: String
    var createdAt: Date
    var updatedAt: Date
    var isUploaded: Bool

    init(
        id: UUID = UUID(),
        title: String,
        body: String,
        hashtags: [String]? = nil,
        productId: UUID,
        productName: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        isUploaded: Bool = false
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.hashtags = hashtags
        self.productId = productId
        self.productName = productName
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isUploaded = isUploaded
    }
}

@Model
final class AlertCacheModel {
    @Attribute(.unique) var id: UUID
    var productName: String
    var severity: String
    var comment: String
    var source: String
    var timestamp: Date
    var isProcessed: Bool

    init(
        id: UUID = UUID(),
        productName: String,
        severity: String,
        comment: String,
        source: String,
        timestamp: Date = Date(),
        isProcessed: Bool = false
    ) {
        self.id = id
        self.productName = productName
        self.severity = severity
        self.comment = comment
        self.source = source
        self.timestamp = timestamp
        self.isProcessed = isProcessed
    }
}

extension HashtagsValueTransformer {
    static func register() {
        ValueTransformer.setValueTransformer(HashtagsValueTransformer(), forName: NSValueTransformerName("HashtagsValueTransformer"))
    }
}
