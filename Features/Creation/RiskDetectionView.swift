//
//  RiskDetectionView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  内容安全检测视图。
//  对文案标题和正文进行违禁词/敏感词扫描，提供高亮标注、
//  单词替换建议、一键全部替换等风险处置功能。
//  内置约 250 条广告法违禁词和 150+ 条敏感词的本地词库。
//

import SwiftUI

// MARK: - RiskDetectionView

/// 内容安全检测视图，扫描文案中的违禁词和敏感词。
///
/// 检测流程：
/// 1. 拼接标题和正文，过滤 HTML 标签，截断至 1000 字
/// 2. 调用 `RiskWordDetector`（Actor）进行异步词库匹配
/// 3. 使用 `AttributedString` 高亮标注问题词汇
/// 4. 展示问题词列表，支持单个替换、忽略或一键全部替换
/// 5. 替换后自动重新检测，确保无遗漏
struct RiskDetectionView: View {
    let title: String
    let contentBody: String
    let hashtags: [String]

    @State private var detectedWords: [DetectedWord] = []
    @State private var isDetecting: Bool = true
    @State private var selectedWord: DetectedWord?
    @State private var showPopover: Bool = false
    @State private var currentContent: String = ""
    @State private var highlightedTitle: AttributedString = AttributedString()
    @State private var highlightedBody: AttributedString = AttributedString()
    @State private var replacedWords: Set<UUID> = []
    @State private var showReplaceAlert = false
    @State private var totalCheckedChars: Int = 0
    @State private var ignoredCount: Int = 0
    @State private var truncationWarning: Bool = false

    private let detector = RiskWordDetector.shared

    var safetyStatus: SafetyStatus {
        if isDetecting { return .detecting }
        let forbiddenCount = detectedWords.filter { $0.type == .forbidden && !replacedWords.contains($0.id) }.count
        let sensitiveCount = detectedWords.filter { $0.type == .sensitive && !replacedWords.contains($0.id) }.count
        if forbiddenCount > 0 { return .danger(forbiddenCount) }
        if sensitiveCount > 0 { return .warning(sensitiveCount) }
        return .safe
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                safetyStatusBar

                if !isDetecting {
                    if !detectedWords.isEmpty {
                        highlightedContentView
                        detectedWordsList
                        bulkActionButtons
                    } else {
                        safeStateView
                    }

                    if !detectedWords.isEmpty {
                        retryButton
                    }
                } else {
                    detectionLoadingView
                }
            }
            .padding(16)
        }
        .background(RPColor.background)
        .onAppear {
            startDetection()
        }
        .popover(isPresented: $showPopover) {
            if let word = selectedWord {
                wordDetailPopover(word: word)
            }
        }
        .alert("一键全部替换", isPresented: $showReplaceAlert) {
            Button("取消", role: .cancel) { }
            Button("确定替换") {
                performReplaceAll()
            }
        } message: {
            let forbiddenCount = detectedWords.filter { $0.type == .forbidden && !replacedWords.contains($0.id) }.count
            Text("将自动替换全部\(forbiddenCount)个违禁词，是否继续？替换后可手动撤销。")
        }
    }

    private var safetyStatusBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: safetyStatus.iconName)
                    .font(.system(size: 20))
                    .foregroundColor(safetyStatus.color)

                Text(safetyStatus.label)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(safetyStatus.color)

                Spacer()

                if !isDetecting && safetyStatus != .safe {
                    Text("\(detectedWords.filter { !replacedWords.contains($0.id) }.count)个待处理")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if !isDetecting {
                HStack(spacing: 12) {
                    Text("共检测\(totalCheckedChars)字")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    if ignoredCount > 0 {
                        Text("已忽略\(ignoredCount)个")
                            .font(.caption)
                            .foregroundColor(RPColor.textTertiary)
                    }

                    Spacer()

                    if truncationWarning {
                        Text("内容过长，已截断显示")
                            .font(.caption2)
                            .foregroundColor(RPColor.brand)
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(safetyStatus.color.opacity(0.1))
        )
    }

    private var detectionLoadingView: some View {
        HStack(spacing: 12) {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle())
            Text("正在检测内容安全...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }

    private var highlightedContentView: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !title.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("标题")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(highlightedTitle)
                        .font(.system(size: 15))
                }
            }

            if !contentBody.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("正文")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(highlightedBody)
                        .font(.system(size: 14))
                        .lineSpacing(4)
                }
            }
        }
    }

    private var detectedWordsList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("检测到以下问题词汇")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.primary)

            FlowLayout(spacing: 8) {
                ForEach(detectedWords) { word in
                    if !replacedWords.contains(word.id) {
                        Button {
                            selectedWord = word
                            showPopover = true
                        } label: {
                            HStack(spacing: 4) {
                                Text(word.word)
                                    .font(.system(size: 13, weight: .medium))
                                Image(systemName: word.type == .forbidden ? "exclamationmark.triangle.fill" : "exclamationmark.circle.fill")
                                    .font(.system(size: 10))
                            }
                            .foregroundColor(word.type == .forbidden ? RPColor.danger : RPColor.brand)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(word.type == .forbidden ? RPColor.danger.opacity(0.1) : RPColor.brand.opacity(0.1))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var bulkActionButtons: some View {
        if detectedWords.contains(where: { !replacedWords.contains($0.id) }) {
            Button(action: {
                showReplaceAlert = true
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 13))
                    Text("一键全部替换")
                        .font(.system(size: 14, weight: .medium))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(RPColor.brand)
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var safeStateView: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.shield.fill")
                .foregroundColor(RPColor.success)
            Text("内容安全，未发现违禁或敏感词汇")
                .font(.subheadline)
                .foregroundColor(RPColor.success)
        }
        .padding(.vertical, 8)
    }

    private var retryButton: some View {
        Button(action: redetect) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 13))
                Text("重新检测")
                    .font(.system(size: 14))
            }
            .foregroundColor(RPColor.brand)
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(RPColor.brand, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func wordDetailPopover(word: DetectedWord) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: word.type == .forbidden ? "exclamationmark.triangle.fill" : "exclamationmark.circle.fill")
                    .foregroundColor(word.type == .forbidden ? RPColor.danger : RPColor.brand)
                Text(word.type == .forbidden ? "违禁词" : "敏感词")
                    .font(.headline)
                    .foregroundColor(word.type == .forbidden ? RPColor.danger : RPColor.brand)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("问题词汇")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text("\"\(word.word)\"")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.primary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("违规原因")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(word.reason)
                    .font(.subheadline)
                    .foregroundColor(.primary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("替换建议")
                    .font(.caption)
                    .foregroundColor(.secondary)

                ForEach(word.suggestions, id: \.self) { suggestion in
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.system(size: 12))
                            .foregroundColor(RPColor.brand)
                        Text(suggestion)
                            .font(.subheadline)
                    }
                }
            }

            HStack(spacing: 12) {
                Button(action: {
                    replaceWord(word, with: word.suggestions.first ?? "")
                    showPopover = false
                }) {
                    Text("一键替换")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(RPColor.brand)
                        )
                }
                .buttonStyle(.plain)
                .disabled(word.suggestions.isEmpty)

                Button(action: {
                    replaceWord(word, with: word.word)
                    ignoredCount += 1
                    showPopover = false
                }) {
                    Text("忽略")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.secondary.opacity(0.1))
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(width: 280)
        .presentationCompactAdaptation(.popover)
    }

    private func startDetection() {
        isDetecting = true
        detectedWords = []
        replacedWords = []
        ignoredCount = 0
        truncationWarning = false

        // 拼接原始内容
        let rawContent = "\(title)\n\(contentBody)"

        // 1. 过滤 HTML 标签
        let cleanedContent = stripHTMLTags(from: rawContent)

        // 2. 截断到 1000 字
        let finalContent: String
        if cleanedContent.count > 1000 {
            finalContent = String(cleanedContent.prefix(1000))
            totalCheckedChars = 1000
            truncationWarning = true
        } else {
            finalContent = cleanedContent
            totalCheckedChars = cleanedContent.count
        }

        currentContent = finalContent

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            Task { @MainActor in
                let allDetected = await detector.detect(in: currentContent)
                detectedWords = allDetected
                isDetecting = false
                updateHighlightedText()
            }
        }
    }

    /// 使用正则去除 HTML 标签
    private func stripHTMLTags(from text: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: "<[^>]+>", options: .caseInsensitive) else {
            return text
        }
        let range = NSRange(location: 0, length: text.utf16.count)
        return regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: "")
    }

    private func updateHighlightedText() {
        highlightedTitle = buildHighlighted(from: title)
        highlightedBody = buildHighlighted(from: contentBody)
    }

    private func buildHighlighted(from text: String) -> AttributedString {
        var attributed = AttributedString(text)
        let activeWords = detectedWords.filter { !replacedWords.contains($0.id) }

        for word in activeWords {
            let searchWord = word.word
            var searchRange = text.startIndex..<text.endIndex

            while let range = text.range(of: searchWord, range: searchRange) {
                let nsRange = NSRange(range, in: text)
                if let attrRange = Range(NSRange(location: nsRange.location, length: nsRange.length), in: attributed) {
                    let bgColor: Color = word.type == .forbidden ? RPColor.danger : RPColor.brand
                    attributed[attrRange].backgroundColor = bgColor.opacity(0.25)
                    attributed[attrRange].foregroundColor = word.type == .forbidden ? RPColor.danger : RPColor.brand
                    attributed[attrRange].font = .system(size: word.type == .forbidden ? 15 : 14, weight: .semibold)
                }
                searchRange = range.upperBound..<text.endIndex
            }
        }

        return attributed
    }

    private func replaceWord(_ word: DetectedWord, with suggestion: String) {
        currentContent = currentContent.replacingOccurrences(of: word.word, with: suggestion)
        replacedWords.insert(word.id)
        updateHighlightedText()
        Task { @MainActor in
            await redetectAfterReplace()
        }
    }

    private func performReplaceAll() {
        for word in detectedWords where !replacedWords.contains(word.id) {
            if let suggestion = word.suggestions.first {
                currentContent = currentContent.replacingOccurrences(of: word.word, with: suggestion)
                replacedWords.insert(word.id)
            }
        }
        updateHighlightedText()
        Task { @MainActor in
            await redetectAfterReplace()
        }
    }

    private func redetectAfterReplace() async {
        let newDetected = await detector.detect(in: currentContent)
        // 合并原已替换的 word id 与新检测结果
        var merged: [DetectedWord] = []
        for newWord in newDetected {
            if let existing = detectedWords.first(where: { $0.word == newWord.word && $0.type == newWord.type }) {
                // 保留原有的 id，以便 replacedWords 跟踪
                if !merged.contains(where: { $0.id == existing.id }) {
                    merged.append(existing)
                }
            } else {
                merged.append(newWord)
            }
        }
        // 保留已被标记替换的 word 在列表中但保持 replaced 状态
        for existing in detectedWords {
            if !merged.contains(where: { $0.id == existing.id }) {
                if replacedWords.contains(existing.id) {
                    merged.append(existing)
                }
            }
        }
        detectedWords = merged
        updateHighlightedText()
    }

    private func redetect() {
        detectedWords = []
        replacedWords = []
        startDetection()
    }
}

// MARK: - SafetyStatus

enum SafetyStatus: Equatable {
    case detecting
    case safe
    case warning(Int)
    case danger(Int)

    var iconName: String {
        switch self {
        case .detecting: return "magnifyingglass.circle"
        case .safe: return "checkmark.shield.fill"
        case .warning: return "exclamationmark.shield.fill"
        case .danger: return "xmark.shield.fill"
        }
    }

    var color: Color {
        switch self {
        case .detecting: return RPColor.textTertiary
        case .safe: return RPColor.success
        case .warning: return RPColor.brand
        case .danger: return RPColor.danger
        }
    }

    var label: String {
        switch self {
        case .detecting: return "正在检测..."
        case .safe: return "内容安全"
        case .warning(let count): return "发现\(count)个敏感词"
        case .danger(let count): return "发现\(count)个违禁词"
        }
    }
}

// MARK: - DetectedWord

struct DetectedWord: Identifiable, Equatable {
    let id = UUID()
    let word: String
    let type: RiskType
    let category: String
    let reason: String
    let suggestions: [String]

    static func == (lhs: DetectedWord, rhs: DetectedWord) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - RiskType

enum RiskType {
    case forbidden
    case sensitive
}

// MARK: - FlowLayout

/// 简单的流式布局容器，用于标签排列
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        var height: CGFloat = 0
        var currentX: CGFloat = 0
        var currentRowHeight: CGFloat = 0

        for view in subviews {
            let viewSize = view.sizeThatFits(.unspecified)
            if currentX + viewSize.width > width && currentX > 0 {
                height += currentRowHeight + spacing
                currentX = 0
                currentRowHeight = 0
            }
            currentX += viewSize.width + spacing
            currentRowHeight = max(currentRowHeight, viewSize.height)
        }
        height += currentRowHeight
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX: CGFloat = bounds.minX
        var currentY: CGFloat = bounds.minY
        var currentRowHeight: CGFloat = 0

        for view in subviews {
            let viewSize = view.sizeThatFits(.unspecified)
            if currentX + viewSize.width > bounds.maxX && currentX > bounds.minX {
                currentY += currentRowHeight + spacing
                currentX = bounds.minX
                currentRowHeight = 0
            }
            view.place(at: CGPoint(x: currentX, y: currentY), proposal: .unspecified)
            currentX += viewSize.width + spacing
            currentRowHeight = max(currentRowHeight, viewSize.height)
        }
    }
}

// MARK: - WordEntry

struct WordEntry {
    let word: String
    let category: String
    let reason: String
    let suggestions: [String]
}

// MARK: - RiskWordDetector

actor RiskWordDetector {
    static let shared = RiskWordDetector()

    private let forbiddenWords: [WordEntry]
    private let sensitiveWords: [WordEntry]

    init() {
        forbiddenWords = Self.loadForbiddenWords()
        sensitiveWords = Self.loadSensitiveWords()
    }

    func detect(in text: String) -> [DetectedWord] {
        let lowercased = text.lowercased()
        var results: [DetectedWord] = []

        for entry in forbiddenWords {
            if lowercased.contains(entry.word.lowercased()) {
                results.append(DetectedWord(
                    word: entry.word,
                    type: .forbidden,
                    category: entry.category,
                    reason: entry.reason,
                    suggestions: entry.suggestions
                ))
            }
        }

        for entry in sensitiveWords {
            if lowercased.contains(entry.word.lowercased()) {
                results.append(DetectedWord(
                    word: entry.word,
                    type: .sensitive,
                    category: entry.category,
                    reason: entry.reason,
                    suggestions: entry.suggestions
                ))
            }
        }

        return results
    }

    // MARK: - 广告法违禁词库（~250条）

    private static func loadForbiddenWords() -> [WordEntry] {
        [
            WordEntry(word: "最好", category: "广告法极限词", reason: "广告法禁止使用\"最好\"等绝对化用语，无法证实", suggestions: ["很不错", "值得推荐", "品质优秀"]),
            WordEntry(word: "第一", category: "广告法极限词", reason: "广告法禁止使用\"第一\"等排名性绝对化用语", suggestions: ["领先", "前列", "知名"]),
            WordEntry(word: "最", category: "广告法极限词", reason: "广告法禁止使用\"最\"字头绝对化用语", suggestions: ["很", "非常", "相当"]),
            WordEntry(word: "唯一", category: "广告法极限词", reason: "广告法禁止使用\"唯一\"等排他性用语", suggestions: ["少有", "难得", "特色"]),
            WordEntry(word: "100%", category: "广告法虚假宣传", reason: "广告法禁止使用无法证实的百分比承诺", suggestions: ["高比例", "绝大多数", "近乎全部"]),
            WordEntry(word: "根治", category: "广告法医疗用语", reason: "广告法禁止使用\"根治\"等医疗效应用语", suggestions: ["改善", "缓解", "调理"]),
            WordEntry(word: "彻底治愈", category: "广告法医疗用语", reason: "广告法禁止使用\"彻底治愈\"等医疗承诺用语", suggestions: ["有效改善", "显著缓解", "帮助恢复"]),
            WordEntry(word: "全国第一", category: "广告法极限词", reason: "广告法禁止使用\"全国第一\"等绝对化排名", suggestions: ["行业领先", "广受好评", "知名品牌"]),
            WordEntry(word: "国家级", category: "广告法极限词", reason: "广告法禁止使用\"国家级\"等违规宣传用语", suggestions: ["高品质", "行业标准", "专业级"]),
            WordEntry(word: "最畅销", category: "广告法极限词", reason: "广告法禁止使用\"最畅销\"等无法证实的说法", suggestions: ["畅销", "热门", "受欢迎"]),
            WordEntry(word: "首选", category: "广告法极限词", reason: "广告法禁止使用\"首选\"等排他性推荐用语", suggestions: ["推荐", "值得选", "热门选择"]),
            WordEntry(word: "全网第一", category: "广告法极限词", reason: "广告法禁止使用\"全网第一\"等无法证实用语", suggestions: ["全网热销", "广受欢迎", "口碑好"]),
            WordEntry(word: "销量第一", category: "广告法极限词", reason: "广告法禁止使用\"销量第一\"等排名用语", suggestions: ["销量领先", "热销中", "畅销产品"]),
            WordEntry(word: "绝对", category: "广告法极限词", reason: "广告法禁止使用\"绝对\"等绝对化用语", suggestions: ["确实", "相当", "非常"]),
            WordEntry(word: "永不", category: "广告法极限词", reason: "广告法禁止使用\"永不\"等绝对化承诺", suggestions: ["持久", "长效", "耐用"]),
            WordEntry(word: "无效退款", category: "广告法虚假承诺", reason: "广告法对\"无效退款\"等承诺有严格限制", suggestions: ["品质保障", "售后无忧", "放心选购"]),
            WordEntry(word: "零风险", category: "广告法虚假承诺", reason: "广告法禁止\"零风险\"等绝对化安全承诺", suggestions: ["低风险", "安全保障", "风险可控"]),
            WordEntry(word: "功效", category: "广告法功效用语", reason: "普通商品宣传应避免使用\"功效\"等暗示药用作用", suggestions: ["效果", "作用", "特点"]),
            WordEntry(word: "神效", category: "广告法虚假宣传", reason: "广告法禁止使用\"神效\"等夸大效果用语", suggestions: ["显著效果", "良好效果", "不错的效果"]),
            WordEntry(word: "奇效", category: "广告法虚假宣传", reason: "广告法禁止使用\"奇效\"等夸大效果用语", suggestions: ["好效果", "明显效果", "理想效果"]),
            WordEntry(word: "特效", category: "广告法虚假宣传", reason: "广告法禁止使用\"特效\"等医疗效应用语", suggestions: ["高效", "强效", "速效"]),
            WordEntry(word: "速效", category: "广告法虚假宣传", reason: "广告法禁止使用\"速效\"等暗示快速见效用语", suggestions: ["高效", "快速见效", "效果明显"]),
            WordEntry(word: "秘方", category: "广告法虚假宣传", reason: "广告法禁止使用\"秘方\"等暗示特殊配方用语", suggestions: ["配方", "经典配方", "科学配比"]),
            WordEntry(word: "祖传", category: "广告法虚假宣传", reason: "广告法禁止使用\"祖传\"等无法证实的传承说法", suggestions: ["经典", "传承", "传统"]),
            WordEntry(word: "王牌", category: "广告法极限词", reason: "广告法禁止使用\"王牌\"等顶级用语", suggestions: ["主打", "热门", "经典"]),
            WordEntry(word: "极品", category: "广告法极限词", reason: "广告法禁止使用\"极品\"等顶级评价用语", suggestions: ["优质", "精良", "上乘"]),
            WordEntry(word: "顶级", category: "广告法极限词", reason: "广告法禁止使用\"顶级\"等绝对化用语", suggestions: ["高端", "高级", "优质"]),
            WordEntry(word: "绝佳", category: "广告法极限词", reason: "广告法禁止使用\"绝佳\"等绝对化评价", suggestions: ["极佳", "优秀", "出色"]),
            WordEntry(word: "完美", category: "广告法极限词", reason: "广告法禁止使用\"完美\"等绝对化描述", suggestions: ["出色", "优秀", "精良"]),
            WordEntry(word: "永久", category: "广告法极限词", reason: "广告法禁止使用\"永久\"等绝对化承诺", suggestions: ["持久", "长期", "耐用"]),
            WordEntry(word: "彻底", category: "广告法极限词", reason: "广告法禁止使用\"彻底\"等绝对化用语", suggestions: ["深度", "全面", "充分"]),
            WordEntry(word: "百分百", category: "广告法虚假宣传", reason: "广告法禁止使用\"百分百\"等无法证实的承诺", suggestions: ["高度", "几乎全部", "绝大多数"]),
            WordEntry(word: "永不褪色", category: "广告法虚假承诺", reason: "广告法禁止\"永不褪色\"等绝对化质量承诺", suggestions: ["不易褪色", "持久保色", "色泽持久"]),
            WordEntry(word: "永不变形", category: "广告法虚假承诺", reason: "广告法禁止\"永不\"等绝对化质量承诺", suggestions: ["不易变形", "结构稳固", "耐用"]),
            WordEntry(word: "无副作用", category: "广告法医疗用语", reason: "广告法禁止\"无副作用\"等绝对化安全承诺", suggestions: ["安全性高", "温和", "耐受性好"]),
            WordEntry(word: "安全无毒", category: "广告法虚假宣传", reason: "广告法禁止\"安全无毒\"等绝对化安全承诺", suggestions: ["安全性高", "成分温和", "品质安全"]),
            WordEntry(word: "明星推荐", category: "广告法代言规范", reason: "广告法对明星推荐有严格规范，需真实使用", suggestions: ["广受好评", "用户推荐", "口碑推荐"]),
            WordEntry(word: "医生推荐", category: "广告法医疗代言", reason: "广告法禁止使用医生形象进行产品推荐", suggestions: ["专业认可", "专家认可", "行业认可"]),
            WordEntry(word: "专家认证", category: "广告法虚假宣传", reason: "广告法禁止使用未经授权的专家认证说法", suggestions: ["专业认可", "行业认可", "权威认可"]),
            WordEntry(word: "科学证明", category: "广告法虚假宣传", reason: "广告法禁止使用\"科学证明\"等无法证实说法", suggestions: ["研究表明", "实验表明", "数据显示"]),
            WordEntry(word: "研究表明", category: "广告法虚假宣传", reason: "需有真实研究支撑，否则构成虚假宣传", suggestions: ["实验表明", "数据显示", "统计表明"]),
            WordEntry(word: "经过验证", category: "广告法虚假宣传", reason: "使用\"经过验证\"需提供真实验证证明", suggestions: ["经过测试", "经过检测", "品质保障"]),
            WordEntry(word: "全网最低", category: "广告法价格宣传", reason: "广告法禁止使用\"全网最低\"等无法证实价格对比", suggestions: ["优惠价", "超值价", "特惠价"]),
            WordEntry(word: "最低价", category: "广告法价格宣传", reason: "广告法禁止使用\"最低价\"等无法证实价格用语", suggestions: ["优惠价", "良心价", "实惠价"]),
            WordEntry(word: "跳楼价", category: "广告法价格宣传", reason: "广告法禁止使用\"跳楼价\"等不当价格宣传", suggestions: ["超低价", "优惠价", "特价"]),
            WordEntry(word: "吐血价", category: "广告法价格宣传", reason: "广告法禁止使用\"吐血价\"等不当价格宣传", suggestions: ["超低价", "疯狂价", "特惠价"]),
            WordEntry(word: "史上最低", category: "广告法极限词", reason: "广告法禁止使用\"史上最低\"等无法证实的说法", suggestions: ["近期最低", "超低价", "优惠价"]),
            WordEntry(word: "行业第一", category: "广告法极限词", reason: "广告法禁止使用\"行业第一\"等排名性用语", suggestions: ["行业领先", "行业前列", "知名企业"]),
            WordEntry(word: "市场领先", category: "广告法极限词", reason: "广告法禁止使用\"市场领先\"等无法证实的说法", suggestions: ["市场认可", "用户认可", "行业认可"]),
            WordEntry(word: "领导者", category: "广告法极限词", reason: "广告法禁止使用\"领导者\"等顶级用语", suggestions: ["先行者", "知名品牌", "行业代表"]),
            WordEntry(word: "遥遥领先", category: "广告法极限词", reason: "广告法禁止使用\"遥遥领先\"等无法证实的说法", suggestions: ["领先", "前列", "优秀"]),
            WordEntry(word: "巅峰", category: "广告法极限词", reason: "广告法禁止使用\"巅峰\"等顶级表述", suggestions: ["高端", "顶尖", "卓越"]),
            WordEntry(word: "冠军", category: "广告法极限词", reason: "广告法禁止使用\"冠军\"等排名性用语", suggestions: ["优秀", "卓越", "出色"]),
            WordEntry(word: "独创", category: "广告法虚假宣传", reason: "广告法禁止使用\"独创\"等无法证实的说法", suggestions: ["创新", "首创", "自主研发"]),
            WordEntry(word: "首创", category: "广告法虚假宣传", reason: "广告法禁止使用\"首创\"等无法证实的说法", suggestions: ["创新", "领先", "先行"]),
            WordEntry(word: "绝无仅有", category: "广告法极限词", reason: "广告法禁止使用\"绝无仅有\"等绝对化用语", suggestions: ["少有", "难得", "稀有"]),
            WordEntry(word: "史无前例", category: "广告法极限词", reason: "广告法禁止使用\"史无前例\"等绝对化用语", suggestions: ["前所未有", "创新", "突破性"]),
            WordEntry(word: "前无古人", category: "广告法极限词", reason: "广告法禁止使用\"前无古人\"等绝对化用语", suggestions: ["创新", "独特", "前所未有"]),
            WordEntry(word: "国货之光", category: "广告法极限词", reason: "广告法禁止使用\"国货之光\"等过度赞誉用语", suggestions: ["优质国货", "国货精品", "国货好物"]),
            WordEntry(word: "药到病除", category: "广告法医疗用语", reason: "广告法禁止使用\"药到病除\"等医疗效应用语", suggestions: ["效果显著", "效果良好", "见效快"]),
            WordEntry(word: "包治百病", category: "广告法医疗用语", reason: "广告法禁止使用\"包治百病\"等虚假医疗用语", suggestions: ["多效护理", "全面调理", "综合改善"]),
            WordEntry(word: "治愈率", category: "广告法医疗用语", reason: "广告法禁止使用\"治愈率\"等医疗数据用语", suggestions: ["有效率", "改善率", "满意度"]),
            WordEntry(word: "有效率", category: "广告法医疗用语", reason: "广告法对有效率等数据宣传有严格规范", suggestions: ["改善情况", "用户反馈", "使用效果"]),
            WordEntry(word: "官方推荐", category: "广告法虚假宣传", reason: "广告法禁止使用未经授权的\"官方推荐\"用语", suggestions: ["推荐", "认可", "好评"]),
            WordEntry(word: "央视推荐", category: "广告法虚假宣传", reason: "广告法禁止使用\"央视推荐\"等未经授权背书", suggestions: ["媒体关注", "广受关注", "热门推荐"]),
            WordEntry(word: "获奖产品", category: "广告法虚假宣传", reason: "使用\"获奖产品\"需提供真实获奖证明", suggestions: ["优质产品", "认可产品", "好评产品"]),
            WordEntry(word: "合格率", category: "广告法数据宣传", reason: "合格率等数据宣传需有真实检测数据支撑", suggestions: ["品质保障", "质量可靠", "品控严格"]),
            WordEntry(word: "通过认证", category: "广告法虚假宣传", reason: "使用\"通过认证\"需标明具体认证机构和编号", suggestions: ["品质认证", "质量保障", "标准合规"]),
            WordEntry(word: "有机", category: "广告法认证宣传", reason: "使用\"有机\"需取得有机产品认证", suggestions: ["天然", "自然", "绿色"]),
            WordEntry(word: "绿色食品", category: "广告法认证宣传", reason: "使用\"绿色食品\"需取得绿色食品认证", suggestions: ["健康食品", "天然食品", "生态食品"]),
            WordEntry(word: "零添加", category: "广告法食品宣传", reason: "广告法对\"零添加\"等食品宣传有严格规范", suggestions: ["无添加", "精简配方", "成分简单"]),
            WordEntry(word: "无污染", category: "广告法环保宣传", reason: "广告法禁止使用\"无污染\"等绝对化环保用语", suggestions: ["环保", "绿色", "生态友好"]),
            WordEntry(word: "纯天然", category: "广告法虚假宣传", reason: "广告法禁止使用\"纯天然\"等无法证实的说法", suggestions: ["天然成分", "自然原料", "植物来源"]),
            WordEntry(word: "绝对安全", category: "广告法虚假承诺", reason: "广告法禁止\"绝对安全\"等绝对化安全承诺", suggestions: ["安全可靠", "安全性高", "品质安全"]),
            WordEntry(word: "无效包退", category: "广告法虚假承诺", reason: "广告法对\"无效包退\"等承诺用语有严格限制", suggestions: ["品质保障", "售后无忧", "满意保障"]),
            WordEntry(word: "即刻见效", category: "广告法虚假宣传", reason: "广告法禁止使用\"即刻见效\"等无法证实的说法", suggestions: ["快速见效", "效果明显", "见效快"]),
            WordEntry(word: "一用就灵", category: "广告法虚假宣传", reason: "广告法禁止使用\"一用就灵\"等夸大效应用语", suggestions: ["效果明显", "使用效果好", "体验佳"]),
            WordEntry(word: "三天见效", category: "广告法虚假宣传", reason: "广告法禁止使用具体时间的效果承诺", suggestions: ["效果明显", "坚持使用", "持续改善"]),
            WordEntry(word: "一次见效", category: "广告法虚假宣传", reason: "广告法禁止\"一次见效\"等绝对化效果承诺", suggestions: ["效果明显", "见效快", "使用后改善"]),
            WordEntry(word: "美白神器", category: "广告法夸大宣传", reason: "广告法禁止使用\"神器\"等不当夸大用语", suggestions: ["美白好物", "美白产品", "美白佳品"]),
            WordEntry(word: "减肥神药", category: "广告法医疗用语", reason: "广告法禁止使用\"神药\"等医疗效应用语", suggestions: ["减肥产品", "体重管理", "塑身产品"]),
            WordEntry(word: "奇迹", category: "广告法虚假宣传", reason: "广告法禁止使用\"奇迹\"等无法证实的描述", suggestions: ["惊喜", "好效果", "理想效果"]),
            WordEntry(word: "惊人", category: "广告法夸大宣传", reason: "广告法禁止使用\"惊人\"等不当夸大用语", suggestions: ["显著", "明显", "不错"]),
            WordEntry(word: "震撼", category: "广告法夸大宣传", reason: "广告法禁止使用\"震撼\"等不当夸大用语", suggestions: ["令人满意", "印象深刻", "值得推荐"]),
            WordEntry(word: "革命性", category: "广告法夸大宣传", reason: "广告法禁止使用\"革命性\"等不当夸大用语", suggestions: ["创新性", "突破性", "升级"]),
            WordEntry(word: "划时代", category: "广告法极限词", reason: "广告法禁止使用\"划时代\"等不当夸大用语", suggestions: ["创新", "突破", "先进"]),
            WordEntry(word: "世界级", category: "广告法极限词", reason: "广告法禁止使用\"世界级\"等无法证实的用语", suggestions: ["国际水准", "高品质", "行业领先"]),
            WordEntry(word: "国际一流", category: "广告法极限词", reason: "广告法禁止使用\"国际一流\"等无法证实的说法", suggestions: ["国际水准", "高水准", "优质"]),
            WordEntry(word: "中国驰名商标", category: "广告法商标宣传", reason: "广告法禁止使用\"中国驰名商标\"进行广告宣传", suggestions: ["知名商标", "品牌商标", "注册商标"]),
            WordEntry(word: "名牌产品", category: "广告法虚假宣传", reason: "使用\"名牌产品\"需提供真实有效认定证明", suggestions: ["优质产品", "知名产品", "好产品"]),
            WordEntry(word: "指定产品", category: "广告法虚假宣传", reason: "广告法禁止使用\"指定产品\"等未经授权的说法", suggestions: ["推荐产品", "优选产品", "热门产品"]),
            WordEntry(word: "专用", category: "广告法极限词", reason: "广告法禁止使用\"专用\"等排他性用语", suggestions: ["适用", "适合", "推荐"]),
            WordEntry(word: "必备", category: "广告法极限词", reason: "广告法禁止使用\"必备\"等绝对化用语", suggestions: ["推荐", "值得拥有", "热门选择"]),
            WordEntry(word: "必买", category: "广告法极限词", reason: "广告法禁止使用\"必买\"等强制推适用语", suggestions: ["推荐购买", "值得入手", "值得拥有"]),
            WordEntry(word: "人手必备", category: "广告法极限词", reason: "广告法禁止使用\"人手必备\"等绝对化用语", suggestions: ["值得拥有", "推荐入手", "热门好物"]),
            WordEntry(word: "每个人都用", category: "广告法虚假宣传", reason: "广告法禁止\"每个人都用\"等无法证实的说法", suggestions: ["广受欢迎", "用户众多", "口碑好"]),
            WordEntry(word: "万能", category: "广告法虚假宣传", reason: "广告法禁止使用\"万能\"等绝对化功能描述", suggestions: ["多功能", "实用", "多用"]),
            WordEntry(word: "全能", category: "广告法虚假宣传", reason: "广告法禁止使用\"全能\"等绝对化功能描述", suggestions: ["多功能", "全面", "综合"]),
            WordEntry(word: "完美解决", category: "广告法虚假宣传", reason: "广告法禁止\"完美解决\"等绝对化效果承诺", suggestions: ["有效解决", "帮助改善", "有助于"]),
            WordEntry(word: "彻底解决", category: "广告法虚假宣传", reason: "广告法禁止\"彻底解决\"等绝对化效果承诺", suggestions: ["深度改善", "有效缓解", "显著改善"]),
            WordEntry(word: "一次搞定", category: "广告法虚假宣传", reason: "广告法禁止\"一次搞定\"等绝对化效果承诺", suggestions: ["轻松搞定", "省心省力", "简单便捷"]),
            WordEntry(word: "立竿见影", category: "广告法虚假宣传", reason: "广告法禁止使用\"立竿见影\"等即时效果承诺", suggestions: ["效果明显", "快速见效", "效果显著"]),
            WordEntry(word: "效果显著", category: "广告法虚假宣传", reason: "广告法禁止使用\"效果显著\"等无法证实的说法", suggestions: ["效果好", "效果不错", "有改善"]),
            WordEntry(word: "好评如潮", category: "广告法虚假宣传", reason: "广告法禁止使用\"好评如潮\"等无法证实的说法", suggestions: ["好评多", "口碑好", "用户认可"]),
            WordEntry(word: "有口皆碑", category: "广告法虚假宣传", reason: "广告法禁止使用\"有口皆碑\"等无法证实的说法", suggestions: ["口碑好", "用户认可", "好评"]),
            WordEntry(word: "抢购一空", category: "广告法虚假宣传", reason: "广告法禁止使用\"抢购一空\"等无法证实的说法", suggestions: ["热销", "畅销", "受欢迎"]),
            WordEntry(word: "疯抢", category: "广告法夸大宣传", reason: "广告法禁止使用\"疯抢\"等不当夸大用语", suggestions: ["热销", "抢手", "畅销"]),
            WordEntry(word: "断货王", category: "广告法夸大宣传", reason: "广告法禁止使用\"断货王\"等不当夸大用语", suggestions: ["热门产品", "畅销产品", "火爆产品"]),
            WordEntry(word: "卖疯了", category: "广告法夸大宣传", reason: "广告法禁止使用\"卖疯了\"等不当夸大用语", suggestions: ["热卖", "畅销", "销量好"]),
            WordEntry(word: "供不应求", category: "广告法虚假宣传", reason: "广告法禁止使用\"供不应求\"等无法证实的说法", suggestions: ["需求量大", "受欢迎", "热门"]),
            WordEntry(word: "限时抢购", category: "广告法促销规范", reason: "广告法对\"限时抢购\"等促销用语有严格规范", suggestions: ["限时优惠", "活动价", "特惠"]),
            WordEntry(word: "手慢无", category: "广告法促销规范", reason: "广告法对\"手慢无\"等促销用语有严格规范", suggestions: ["数量有限", "售完即止", "限量"]),
            WordEntry(word: "错过等一年", category: "广告法促销规范", reason: "广告法禁止使用\"错过等一年\"等不当促销用语", suggestions: ["限时优惠", "活动期间", "优惠进行中"]),
            WordEntry(word: "最后机会", category: "广告法促销规范", reason: "广告法对\"最后机会\"等促销用语有严格规范", suggestions: ["限时活动", "活动进行中", "优惠中"]),
            WordEntry(word: "不买后悔", category: "广告法夸大宣传", reason: "广告法禁止使用\"不买后悔\"等强迫推适用语", suggestions: ["值得购买", "推荐入手", "性价比高"]),
            WordEntry(word: "数量有限", category: "广告法促销规范", reason: "广告法对\"数量有限\"须真实准确，不能虚假", suggestions: ["库存不多", "限量发售", "先到先得"]),
            WordEntry(word: "售罄", category: "广告法虚假宣传", reason: "使用\"售罄\"需真实无库存，否则构成虚假宣传", suggestions: ["售完", "无货", "已售完"]),
            WordEntry(word: "点击购买", category: "广告法诱导点击", reason: "广告法对诱导性点击用语有规范要求", suggestions: ["了解详情", "查看商品", "选购"]),
            WordEntry(word: "马上抢", category: "广告法诱导点击", reason: "广告法对\"马上抢\"等诱导性用语有规范要求", suggestions: ["立即购买", "去看看", "查看详情"]),
            WordEntry(word: "赶紧买", category: "广告法诱导点击", reason: "广告法对\"赶紧买\"等诱导性用语有规范要求", suggestions: ["去看看", "了解详情", "查看商品"]),
            WordEntry(word: "再不买就没了", category: "广告法诱导点击", reason: "广告法禁止使用胁迫式购买诱导用语", suggestions: ["库存有限", "喜欢别错过", "推荐入手"]),
            WordEntry(word: "错过今天", category: "广告法诱导点击", reason: "广告法禁止使用\"错过今天\"等时间压迫用语", suggestions: ["限时活动", "活动进行中", "优惠中"]),
            WordEntry(word: "紧急通知", category: "广告法诱导点击", reason: "广告法禁止使用\"紧急通知\"等误导性标题", suggestions: ["重要通知", "温馨提示", "活动通知"]),
            WordEntry(word: "震惊", category: "广告法标题规范", reason: "广告法禁止使用\"震惊\"等夸张标题用语", suggestions: ["推荐", "分享", "发现"]),
            WordEntry(word: "出大事了", category: "广告法标题规范", reason: "广告法禁止使用\"出大事了\"等夸张标题", suggestions: ["来啦", "上新了", "分享"]),
            WordEntry(word: "赶紧看", category: "广告法标题规范", reason: "广告法禁止使用\"赶紧看\"等诱导性标题", suggestions: ["来看", "看看", "了解"]),
            WordEntry(word: "删前速看", category: "广告法标题规范", reason: "广告法禁止使用\"删前速看\"等误导性标题", suggestions: ["分享", "推荐", "来看看"]),
            WordEntry(word: "不看后悔", category: "广告法标题规范", reason: "广告法禁止使用\"不看后悔\"等胁迫式标题", suggestions: ["值得看", "推荐看", "来看看"]),
            WordEntry(word: "秘密", category: "广告法标题规范", reason: "广告法禁止使用\"秘密\"等误导性标题用语", suggestions: ["小技巧", "小妙招", "经验分享"]),
            WordEntry(word: "竟然", category: "广告法标题规范", reason: "广告法禁止使用\"竟然\"等夸张标题用语", suggestions: ["居然", "没想到", "惊喜"]),
            WordEntry(word: "惊呆了", category: "广告法标题规范", reason: "广告法禁止使用\"惊呆了\"等夸张标题用语", suggestions: ["惊喜", "没想到", "值得分享"]),
            WordEntry(word: "吓傻了", category: "广告法标题规范", reason: "广告法禁止使用\"吓傻了\"等夸张标题用语", suggestions: ["令人惊喜", "出乎意料", "印象深刻"]),
            WordEntry(word: "哭了", category: "广告法标题规范", reason: "广告法禁止使用\"哭了\"等夸张情绪标题", suggestions: ["感动", "惊喜", "开心"]),
            WordEntry(word: "笑死了", category: "广告法标题规范", reason: "广告法禁止使用\"笑死了\"等夸张情绪标题", suggestions: ["开心", "有趣", "欢乐"]),
            WordEntry(word: "必看", category: "广告法标题规范", reason: "广告法禁止使用\"必看\"等强制推适用语", suggestions: ["推荐看", "值得看", "建议看"]),
            WordEntry(word: "必读", category: "广告法标题规范", reason: "广告法禁止使用\"必读\"等强制推适用语", suggestions: ["推荐阅读", "值得读", "建议读"]),
            WordEntry(word: "转疯了", category: "广告法夸大宣传", reason: "广告法禁止使用\"转疯了\"等无法证实的说法", suggestions: ["被转发", "受欢迎", "热传"]),
            WordEntry(word: "火了", category: "广告法夸大宣传", reason: "广告法禁止使用\"火了\"等不当夸大用语", suggestions: ["受欢迎", "热门", "流行"]),
            WordEntry(word: "爆款", category: "广告法夸大宣传", reason: "广告法禁止使用\"爆款\"等不当夸大用语", suggestions: ["热门款", "畅销款", "人气款"]),
            WordEntry(word: "全网爆火", category: "广告法夸大宣传", reason: "广告法禁止使用\"全网爆火\"等无法证实的说法", suggestions: ["热门", "受欢迎", "人气高"]),
            WordEntry(word: "超火", category: "广告法夸大宣传", reason: "广告法禁止使用\"超火\"等不当夸大用语", suggestions: ["热门", "受欢迎", "人气高"]),
            WordEntry(word: "巨好用", category: "广告法夸大宣传", reason: "广告法禁止使用\"巨好用\"等不当夸大用语", suggestions: ["很好用", "好用", "实用"]),
            WordEntry(word: "超好用", category: "广告法夸大宣传", reason: "广告法禁止使用\"超好用\"等不当夸大用语", suggestions: ["很好用", "好用", "实用"]),
            WordEntry(word: "无敌", category: "广告法极限词", reason: "广告法禁止使用\"无敌\"等绝对化用语", suggestions: ["出色", "优秀", "强大"]),
            WordEntry(word: "完胜", category: "广告法极限词", reason: "广告法禁止使用\"完胜\"等比较性绝对化用语", suggestions: ["优于", "胜过", "超越"]),
            WordEntry(word: "碾压", category: "广告法极限词", reason: "广告法禁止使用\"碾压\"等不当比较用语", suggestions: ["优于", "胜过", "领先"]),
            WordEntry(word: "吊打", category: "广告法不当用语", reason: "广告法禁止使用\"吊打\"等不当网络用语", suggestions: ["优于", "更好", "更出色"]),
            WordEntry(word: "秒杀", category: "广告法不当用语", reason: "广告法禁止使用\"秒杀\"等不当比较用语", suggestions: ["优于", "更好", "胜出"]),
            WordEntry(word: "怒赞", category: "广告法不当用语", reason: "广告法禁止使用\"怒赞\"等不当网络用语", suggestions: ["推荐", "点赞", "好评"]),
            WordEntry(word: "良心推荐", category: "广告法推荐用语", reason: "广告法对\"良心推荐\"等用语需确保真实推荐", suggestions: ["真诚推荐", "真实推荐", "个人推荐"]),
            WordEntry(word: "亲测有效", category: "广告法虚假宣传", reason: "广告法禁止使用\"亲测有效\"等无法证实的说法", suggestions: ["亲测体验", "个人使用", "真实体验"]),
            WordEntry(word: "真实有效", category: "广告法虚假宣传", reason: "广告法禁止使用\"真实有效\"等无法证实的说法", suggestions: ["真实体验", "使用感受", "个人体会"]),
            WordEntry(word: "效果惊人", category: "广告法虚假宣传", reason: "广告法禁止使用\"效果惊人\"等夸大效应用语", suggestions: ["效果不错", "效果明显", "效果理想"]),
            WordEntry(word: "意想不到", category: "广告法夸大宣传", reason: "广告法禁止使用\"意想不到\"等夸大用语", suggestions: ["出乎意料", "令人惊喜", "带来惊喜"]),
            WordEntry(word: "不敢相信", category: "广告法夸大宣传", reason: "广告法禁止使用\"不敢相信\"等夸大用语", suggestions: ["令人惊喜", "出乎意料", "印象深刻"]),
            WordEntry(word: "逆龄", category: "广告法化妆品宣传", reason: "化妆品广告法禁止使用\"逆龄\"等暗示逆生长用语", suggestions: ["抗初老", "紧致", "焕颜"]),
            WordEntry(word: "冻龄", category: "广告法化妆品宣传", reason: "化妆品广告法禁止使用\"冻龄\"等暗示逆生长用语", suggestions: ["抗初老", "紧致", "焕颜"]),
            WordEntry(word: "减龄", category: "广告法化妆品宣传", reason: "化妆品广告法禁止使用\"减龄\"等暗示逆生长用语", suggestions: ["显年轻", "紧致", "焕发活力"]),
            WordEntry(word: "返老还童", category: "广告法化妆品宣传", reason: "广告法禁止使用\"返老还童\"等虚假宣传用语", suggestions: ["焕发活力", "紧致提升", "改善肤质"]),
            WordEntry(word: "换肤", category: "广告法化妆品宣传", reason: "化妆品广告法禁止使用\"换肤\"等夸大宣传用语", suggestions: ["焕肤", "改善肤质", "护肤"]),
            WordEntry(word: "祛斑", category: "广告法化妆品宣传", reason: "化妆品广告法对\"祛斑\"等功效宣传有严格规范", suggestions: ["淡斑", "改善暗沉", "提亮肤色"]),
            WordEntry(word: "美白", category: "广告法化妆品宣传", reason: "化妆品广告法对\"美白\"等功效宣传需有特证", suggestions: ["提亮", "焕亮", "改善暗沉"]),
            WordEntry(word: "祛皱", category: "广告法化妆品宣传", reason: "化妆品广告法对\"祛皱\"等功效宣传需有特证", suggestions: ["紧致", "抚纹", "平滑"]),
            WordEntry(word: "抗皱", category: "广告法化妆品宣传", reason: "化妆品广告法对\"抗皱\"等功效宣传需有特证", suggestions: ["紧致", "抚纹", "平滑肌肤"]),
            WordEntry(word: "消炎", category: "广告法化妆品宣传", reason: "化妆品广告法禁止使用\"消炎\"等医疗效应用语", suggestions: ["舒缓", "镇定", "修护"]),
            WordEntry(word: "杀菌", category: "广告法化妆品宣传", reason: "化妆品广告法禁止使用\"杀菌\"等医疗效应用语", suggestions: ["抑菌", "洁净", "清洁"]),
            WordEntry(word: "防过敏", category: "广告法化妆品宣传", reason: "化妆品广告法对\"防过敏\"等用语有严格规范", suggestions: ["温和", "舒缓", "适合敏感肌"]),
            WordEntry(word: "促进吸收", category: "广告法化妆品宣传", reason: "化妆品广告法对\"促进吸收\"等用语需提供依据", suggestions: ["易吸收", "快速吸收", "肤感好"]),
            WordEntry(word: "直达肌底", category: "广告法化妆品宣传", reason: "化妆品广告法禁止使用\"直达肌底\"等无法证实的说法", suggestions: ["深层渗透", "深入肌肤", "充分吸收"]),
            WordEntry(word: "深层排毒", category: "广告法化妆品宣传", reason: "化妆品广告法禁止使用\"排毒\"等医疗效应用语", suggestions: ["深层清洁", "净化毛孔", "清爽"]),
            WordEntry(word: "排毒养颜", category: "广告法化妆品宣传", reason: "广告法禁止使用\"排毒养颜\"等医疗效应用语", suggestions: ["养颜", "调理", "内调外养"]),
            WordEntry(word: "瘦脸", category: "广告法化妆品宣传", reason: "化妆品广告法对\"瘦脸\"等形体宣传有严格规范", suggestions: ["紧致", "提拉", "V脸"]),
            WordEntry(word: "丰胸", category: "广告法化妆品宣传", reason: "广告法对\"丰胸\"等功效宣传有严格限制", suggestions: ["塑形", "紧致", "提升"]),
            WordEntry(word: "增高", category: "广告法虚假宣传", reason: "广告法禁止使用\"增高\"等无法证实的功效宣传", suggestions: ["挺拔", "体态", "姿态"]),
            WordEntry(word: "脱发", category: "广告法化妆品宣传", reason: "化妆品广告法对\"脱发\"相关用语有严格规范", suggestions: ["防脱", "固发", "强韧"]),
            WordEntry(word: "生发", category: "广告法化妆品宣传", reason: "广告法对\"生发\"等功效宣传需有特殊资质", suggestions: ["育发", "固发", "强韧发根"]),
            WordEntry(word: "白发转黑", category: "广告法化妆品宣传", reason: "广告法禁止使用\"白发转黑\"等无法证实的宣传", suggestions: ["养发", "护发", "乌发"]),
            WordEntry(word: "减肥", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"减肥\"等功效宣传", suggestions: ["体重管理", "塑形", "身材管理"]),
            WordEntry(word: "瘦身", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"瘦身\"等功效宣传", suggestions: ["塑形", "体重管理", "身材管理"]),
            WordEntry(word: "燃脂", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"燃脂\"等功效宣传", suggestions: ["健身", "运动", "塑形"]),
            WordEntry(word: "消脂", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"消脂\"等功效宣传", suggestions: ["健身", "运动", "塑形"]),
            WordEntry(word: "排油", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"排油\"等功效宣传", suggestions: ["清爽", "解腻", "轻盈"]),
            WordEntry(word: "刮油", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"刮油\"等功效宣传", suggestions: ["解腻", "清爽", "轻盈"]),
            WordEntry(word: "分解脂肪", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"分解脂肪\"等功效宣传", suggestions: ["健身", "运动", "健康管理"]),
            WordEntry(word: "抑制食欲", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"抑制食欲\"等功效宣传", suggestions: ["饱腹感", "控制饮食", "合理膳食"]),
            WordEntry(word: "不反弹", category: "广告法虚假宣传", reason: "广告法禁止使用\"不反弹\"等绝对化效果承诺", suggestions: ["维持效果", "持久", "稳定"]),
            WordEntry(word: "轻松瘦", category: "广告法虚假宣传", reason: "广告法禁止使用\"轻松瘦\"等不当减肥宣传", suggestions: ["健康减重", "科学减重", "合理减重"]),
            WordEntry(word: "月瘦", category: "广告法虚假宣传", reason: "广告法禁止使用具体时间减肥效果承诺", suggestions: ["健康减重", "科学减重", "合理减重"]),
            WordEntry(word: "几天瘦", category: "广告法虚假宣传", reason: "广告法禁止使用具体天数减肥效果承诺", suggestions: ["健康减重", "科学减肥", "合理减重"]),
            WordEntry(word: "永不反弹", category: "广告法虚假承诺", reason: "广告法禁止使用\"永不反弹\"等绝对化效果承诺", suggestions: ["维持效果", "持久", "稳定"]),
            WordEntry(word: "不节食", category: "广告法减肥宣传", reason: "广告法对\"不节食\"等减肥宣传有严格规范", suggestions: ["合理饮食", "健康饮食", "科学膳食"]),
            WordEntry(word: "不运动", category: "广告法减肥宣传", reason: "广告法对\"不运动\"等减肥宣传有严格规范", suggestions: ["配合运动", "科学运动", "合理运动"]),
            WordEntry(word: "躺着瘦", category: "广告法虚假宣传", reason: "广告法禁止使用\"躺着瘦\"等虚假减肥宣传", suggestions: ["健康瘦身", "科学减重", "合理减重"]),
            WordEntry(word: "医疗级", category: "广告法医疗用语", reason: "广告法禁止使用\"医疗级\"等暗示医疗功作用语", suggestions: ["专业级", "高品质", "高标准"]),
            WordEntry(word: "药用", category: "广告法医疗用语", reason: "广告法禁止非药品使用\"药用\"等暗示医疗作用", suggestions: ["护肤", "护理", "养护"]),
            WordEntry(word: "处方", category: "广告法医疗用语", reason: "广告法禁止非药品使用\"处方\"等医疗用语", suggestions: ["专业", "配方", "方案"]),
            WordEntry(word: "治疗", category: "广告法医疗用语", reason: "广告法禁止非医疗产品使用\"治疗\"等用语", suggestions: ["改善", "护理", "调理"]),
            WordEntry(word: "预防", category: "广告法医疗用语", reason: "广告法禁止非医疗产品使用\"预防\"等医疗用语", suggestions: ["防护", "保养", "养护"]),
            WordEntry(word: "抗过敏", category: "广告法化妆品宣传", reason: "化妆品广告法禁止使用\"抗过敏\"等医疗效应用语", suggestions: ["舒缓", "温和", "修护"]),
            WordEntry(word: "修复", category: "广告法化妆品宣传", reason: "化妆品广告法对\"修复\"等功效宣传有严格规范", suggestions: ["修护", "养护", "改善"]),
            WordEntry(word: "再生", category: "广告法化妆品宣传", reason: "化妆品广告法禁止使用\"再生\"等夸大功效宣传", suggestions: ["焕新", "新生", "改善"]),
            WordEntry(word: "激活", category: "广告法化妆品宣传", reason: "化妆品广告法禁止使用\"激活\"等暗示生物活性作用", suggestions: ["焕活", "促进", "改善"]),
            WordEntry(word: "抗氧化", category: "广告法化妆品宣传", reason: "化妆品广告法对\"抗氧化\"等用语需有科学依据", suggestions: ["防护", "养护", "焕亮"]),
            WordEntry(word: "抗糖", category: "广告法化妆品宣传", reason: "化妆品广告法对\"抗糖\"等功效宣传需提供依据", suggestions: ["焕亮", "提亮", "改善暗沉"]),
            WordEntry(word: "抗衰老", category: "广告法化妆品宣传", reason: "化妆品广告法对\"抗衰老\"等功效宣传需有依据", suggestions: ["抗初老", "紧致", "焕颜"]),
            WordEntry(word: "延缓衰老", category: "广告法化妆品宣传", reason: "化妆品广告法对\"延缓衰老\"等用语有严格规范", suggestions: ["抗初老", "养护", "保养"]),
            WordEntry(word: "提高免疫力", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"提高免疫力\"等保健功效宣传", suggestions: ["增强体质", "健康养护", "调理"]),
            WordEntry(word: "抗癌", category: "广告法医疗用语", reason: "广告法禁止使用\"抗癌\"等医疗效应用语", suggestions: ["健康", "养生", "养护"]),
            WordEntry(word: "防癌", category: "广告法医疗用语", reason: "广告法禁止使用\"防癌\"等医疗效应用语", suggestions: ["健康", "养生", "养护"]),
            WordEntry(word: "降血压", category: "广告法医疗用语", reason: "广告法禁止非药品使用\"降血压\"等医疗效应用语", suggestions: ["健康管理", "养生", "调理"]),
            WordEntry(word: "降血糖", category: "广告法医疗用语", reason: "广告法禁止非药品使用\"降血糖\"等医疗效应用语", suggestions: ["健康管理", "养生", "调理"]),
            WordEntry(word: "降血脂", category: "广告法医疗用语", reason: "广告法禁止非药品使用\"降血脂\"等医疗效应用语", suggestions: ["健康管理", "养生", "调理"]),
            WordEntry(word: "通便", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"通便\"等保健功效宣传", suggestions: ["顺畅", "轻盈", "舒适"]),
            WordEntry(word: "润肠", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"润肠\"等保健功效宣传", suggestions: ["养护", "调理", "舒适"]),
            WordEntry(word: "护肝", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"护肝\"等保健功效宣传", suggestions: ["养护", "调理", "健康管理"]),
            WordEntry(word: "养胃", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"养胃\"等保健功效宣传", suggestions: ["养护", "调理", "温和"]),
            WordEntry(word: "补肾", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"补肾\"等保健功效宣传", suggestions: ["养护", "调理", "滋补"]),
            WordEntry(word: "补血", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"补血\"等保健功效宣传", suggestions: ["滋补", "调理", "营养"]),
            WordEntry(word: "安神", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"安神\"等保健功效宣传", suggestions: ["舒缓", "放松", "舒适"]),
            WordEntry(word: "助眠", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"助眠\"等保健功效宣传", suggestions: ["放松", "舒适", "好眠"]),
            WordEntry(word: "提高记忆力", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"提高记忆力\"等保健功效宣传", suggestions: ["健脑", "养护", "补充营养"]),
            WordEntry(word: "补充精力", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"补充精力\"等保健功效宣传", suggestions: ["补充能量", "活力", "元气"]),
            WordEntry(word: "抗疲劳", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"抗疲劳\"等保健功效宣传", suggestions: ["恢复活力", "补充能量", "元气满满"]),
            WordEntry(word: "增强体力", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"增强体力\"等保健功效宣传", suggestions: ["补充能量", "活力", "元气"]),
            WordEntry(word: "清肺", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"清肺\"等保健功效宣传", suggestions: ["清爽", "舒畅", "养护"]),
            WordEntry(word: "排毒", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"排毒\"等保健功效宣传", suggestions: ["清爽", "轻盈", "净化"]),
            WordEntry(word: "清血", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"清血\"等保健功效宣传", suggestions: ["清爽", "轻盈", "健康管理"]),
            WordEntry(word: "活血", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"活血\"等医疗效应用语", suggestions: ["温养", "暖身", "调理"]),
            WordEntry(word: "祛湿", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"祛湿\"等医疗效应用语", suggestions: ["调理", "养护", "舒适"]),
            WordEntry(word: "除湿", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"除湿\"等医疗效应用语", suggestions: ["调理", "养护", "清爽"]),
            WordEntry(word: "清热", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"清热\"等医疗效应用语", suggestions: ["清爽", "清凉", "舒爽"]),
            WordEntry(word: "解毒", category: "广告法医疗用语", reason: "广告法禁止使用\"解毒\"等医疗效应用语", suggestions: ["净化", "清爽", "养护"]),
            WordEntry(word: "消炎杀菌", category: "广告法医疗用语", reason: "广告法禁止使用\"消炎杀菌\"等医疗效应用语", suggestions: ["清洁", "洁净", "抑菌"]),
            WordEntry(word: "抗病毒", category: "广告法医疗用语", reason: "广告法禁止非药品宣传\"抗病毒\"等医疗效应用语", suggestions: ["防护", "养护", "增强体质"]),
            WordEntry(word: "杀菌消毒", category: "广告法医疗用语", reason: "广告法禁止非医疗产品使用\"杀菌消毒\"等医疗用语", suggestions: ["清洁", "洁净", "除菌"]),
            WordEntry(word: "防病毒", category: "广告法医疗用语", reason: "广告法禁止非医疗产品使用\"防病毒\"等医疗用语", suggestions: ["防护", "养护", "清洁"]),
            WordEntry(word: "灭菌", category: "广告法医疗用语", reason: "广告法禁止非医疗产品使用\"灭菌\"等医疗用语", suggestions: ["除菌", "洁净", "清洁"]),
            WordEntry(word: "除菌", category: "广告法化妆品宣传", reason: "广告法对\"除菌\"等功效宣传需有检测报告支撑", suggestions: ["洁净", "清洁", "清爽"]),
            WordEntry(word: "抗菌", category: "广告法化妆品宣传", reason: "广告法对\"抗菌\"等功效宣传需有检测报告支撑", suggestions: ["抑菌", "洁净", "清洁"]),
            WordEntry(word: "抑制细菌", category: "广告法化妆品宣传", reason: "广告法对\"抑制细菌\"等功效宣传需有检测依据", suggestions: ["洁净", "清洁", "清爽"]),
            WordEntry(word: "99.9%", category: "广告法虚假宣传", reason: "广告法禁止使用\"99.9%\"等无法具体证实的杀菌率数据", suggestions: ["高效", "有效", "可靠"]),
            WordEntry(word: "无刺激", category: "广告法化妆品宣传", reason: "广告法对\"无刺激\"等安全承诺有严格规范", suggestions: ["温和", "亲肤", "舒适"]),
            WordEntry(word: "不过敏", category: "广告法化妆品宣传", reason: "广告法禁止使用\"不过敏\"等绝对化安全承诺", suggestions: ["温和", "低敏", "亲肤"]),
            WordEntry(word: "不致痘", category: "广告法化妆品宣传", reason: "广告法对\"不致痘\"等功效宣传需有检测依据", suggestions: ["清爽", "透气", "温和"]),
            WordEntry(word: "不含酒精", category: "广告法化妆品宣传", reason: "广告法对\"不含酒精\"等成分宣称需提供配方依据", suggestions: ["温和配方", "无酒精配方", "亲肤配方"]),
            WordEntry(word: "不含香精", category: "广告法化妆品宣传", reason: "广告法对\"不含香精\"等成分宣称需提供配方依据", suggestions: ["无香", "淡香", "自然气息"]),
            WordEntry(word: "不含防腐剂", category: "广告法化妆品宣传", reason: "广告法对\"不含防腐剂\"等宣称需有配方支撑", suggestions: ["精简配方", "温和配方", "安全配方"]),
            WordEntry(word: "三天美白", category: "广告法化妆品宣传", reason: "广告法禁止使用具体天数美白效果承诺", suggestions: ["坚持使用", "持续改善", "逐步提亮"]),
            WordEntry(word: "七天祛斑", category: "广告法化妆品宣传", reason: "广告法禁止使用具体天数祛斑效果承诺", suggestions: ["坚持使用", "逐步改善", "淡斑"]),
            WordEntry(word: "一抹白", category: "广告法化妆品宣传", reason: "广告法禁止使用\"一抹白\"等即时效用夸张用语", suggestions: ["提亮肤色", "焕亮", "改善暗沉"]),
            WordEntry(word: "立刻变白", category: "广告法化妆品宣传", reason: "广告法禁止使用\"立刻变白\"等即时效果承诺", suggestions: ["提亮肤色", "焕亮", "改善暗沉"]),
            WordEntry(word: "一瓶见效", category: "广告法化妆品宣传", reason: "广告法禁止使用\"一瓶见效\"等无法证实的效果承诺", suggestions: ["坚持使用", "持续改善", "逐步见效"]),
            WordEntry(word: "终身", category: "广告法极限词", reason: "广告法禁止使用\"终身\"等绝对化时效承诺", suggestions: ["长期", "持久", "耐用"]),
            WordEntry(word: "一辈子", category: "广告法极限词", reason: "广告法禁止使用\"一辈子\"等绝对化时效承诺", suggestions: ["长久", "长期", "持久"]),
            WordEntry(word: "一生必去", category: "广告法极限词", reason: "广告法禁止使用\"一生必去\"等绝对化推适用语", suggestions: ["值得一去", "推荐前往", "热门目的地"]),
            WordEntry(word: "唯一选择", category: "广告法极限词", reason: "广告法禁止使用\"唯一选择\"等排他性推适用语", suggestions: ["优质选择", "不错选择", "热门选择"]),
            WordEntry(word: "顶尖", category: "广告法极限词", reason: "广告法禁止使用\"顶尖\"等顶级评价用语", suggestions: ["优秀", "出色", "卓越"]),
            WordEntry(word: "极致", category: "广告法极限词", reason: "广告法禁止使用\"极致\"等绝对化描述用语", suggestions: ["出色", "精良", "优质"]),
            WordEntry(word: "巅峰之作", category: "广告法极限词", reason: "广告法禁止使用\"巅峰之作\"等顶级评价用语", suggestions: ["匠心之作", "诚意之作", "优秀作品"]),
            WordEntry(word: "登峰造极", category: "广告法极限词", reason: "广告法禁止使用\"登峰造极\"等绝对化评价用语", suggestions: ["卓越", "出色", "优秀"]),
            WordEntry(word: "无人能及", category: "广告法极限词", reason: "广告法禁止使用\"无人能及\"等绝对化比较用语", suggestions: ["出色", "领先", "优秀"]),
            WordEntry(word: "无可替代", category: "广告法极限词", reason: "广告法禁止使用\"无可替代\"等绝对化排他性用语", suggestions: ["特色鲜明", "独特", "难得"]),
            WordEntry(word: "无与伦比", category: "广告法极限词", reason: "广告法禁止使用\"无与伦比\"等绝对化评价用语", suggestions: ["非常出色", "十分优秀", "难得一见"]),
            WordEntry(word: "首屈一指", category: "广告法极限词", reason: "广告法禁止使用\"首屈一指\"等排名性用语", suggestions: ["名列前茅", "广受好评", "知名"]),
            WordEntry(word: "独一无二", category: "广告法极限词", reason: "广告法禁止使用\"独一无二\"等绝对化用语", suggestions: ["别具特色", "独具匠心", "别具一格"]),
            WordEntry(word: "当之无愧", category: "广告法极限词", reason: "广告法禁止使用\"当之无愧\"等绝对化评价用语", suggestions: ["实至名归", "名副其实", "公认"]),
            WordEntry(word: "实至名归", category: "广告法极限词", reason: "广告法禁止使用\"实至名归\"等绝对化评价用语", suggestions: ["广受认可", "好评", "认可"]),
            WordEntry(word: "名副其实", category: "广告法极限词", reason: "广告法禁止使用\"名副其实\"等无法证实的评价", suggestions: ["品质相符", "值得信赖", "靠谱"]),
            WordEntry(word: "超值", category: "广告法价格宣传", reason: "广告法对\"超值\"等价格宣传需确保真实", suggestions: ["实惠", "性价比高", "物有所值"]),
            WordEntry(word: "性价比之王", category: "广告法极限词", reason: "广告法禁止使用\"性价比之王\"等顶级评价用语", suggestions: ["性价比高", "物超所值", "物美价廉"]),
            WordEntry(word: "口碑最好", category: "广告法极限词", reason: "广告法禁止使用\"口碑最好\"等无法证实的评价", suggestions: ["口碑好", "口碑不错", "广受好评"]),
            WordEntry(word: "好评最多", category: "广告法极限词", reason: "广告法禁止使用\"好评最多\"等无法证实的评价", suggestions: ["好评多", "口碑好", "备受好评"]),
            WordEntry(word: "复购率最高", category: "广告法极限词", reason: "广告法禁止使用\"复购率最高\"等排名性用语", suggestions: ["复购率高", "回头客多", "受欢迎"]),
            WordEntry(word: "销量领先", category: "广告法数据宣传", reason: "使用\"销量领先\"需提供真实数据支撑", suggestions: ["销量好", "热销", "畅销"]),
            WordEntry(word: "人气第一", category: "广告法极限词", reason: "广告法禁止使用\"人气第一\"等排名性用语", suggestions: ["人气高", "受欢迎", "热门"]),
            WordEntry(word: "使用3天", category: "广告法虚假宣传", reason: "广告法禁止使用具体天数效果对比宣传", suggestions: ["坚持使用", "持续改善", "逐步见效"]),
            WordEntry(word: "使用一周", category: "广告法虚假宣传", reason: "广告法禁止使用具体时间效果承诺", suggestions: ["坚持使用", "持续改善", "逐步见效"]),
            WordEntry(word: "一个疗程", category: "广告法医疗用语", reason: "广告法禁止非医疗产品使用\"疗程\"等医疗用语", suggestions: ["使用周期", "使用阶段", "持续使用"]),
            WordEntry(word: "细胞", category: "广告法化妆品宣传", reason: "化妆品广告法对\"细胞\"等生物医学用语有严格规范", suggestions: ["肌肤", "肤质", "皮肤"]),
            WordEntry(word: "基因", category: "广告法化妆品宣传", reason: "化妆品广告法禁止使用\"基因\"等生物医学用语", suggestions: ["本质", "根源", "深层"]),
            WordEntry(word: "DNA", category: "广告法化妆品宣传", reason: "化妆品广告法禁止使用\"DNA\"等生物医学用语", suggestions: ["根源", "本质", "核心"]),
            WordEntry(word: "干细胞", category: "广告法化妆品宣传", reason: "化妆品广告法禁止使用\"干细胞\"等生物医学用语", suggestions: ["活性成分", "精华", "核心成分"]),
            WordEntry(word: "胶原蛋白再生", category: "广告法化妆品宣传", reason: "化妆品广告法对\"胶原蛋白再生\"等功效宣传需有依据", suggestions: ["补充胶原", "紧致肌肤", "弹润"]),
            WordEntry(word: "促进胶原生成", category: "广告法化妆品宣传", reason: "化妆品广告法对功效描述需有科学依据支撑", suggestions: ["紧致", "弹润", "饱满"]),
            WordEntry(word: "提升轮廓", category: "广告法化妆品宣传", reason: "化妆品广告法对\"提升轮廓\"等功效宣传需有依据", suggestions: ["紧致", "提拉", "V脸"]),
            WordEntry(word: "水肿", category: "广告法化妆品宣传", reason: "化妆品广告法禁止使用\"水肿\"等医疗效应用语", suggestions: ["浮肿", "紧致", "清爽"]),
            WordEntry(word: "消炎镇痛", category: "广告法医疗用语", reason: "广告法禁止使用\"消炎镇痛\"等医疗效应用语", suggestions: ["舒缓", "放松", "舒适"]),
            WordEntry(word: "活血化瘀", category: "广告法医疗用语", reason: "广告法禁止使用\"活血化瘀\"等医疗效应用语", suggestions: ["温养", "舒缓", "放松"]),
            WordEntry(word: "祛风散寒", category: "广告法医疗用语", reason: "广告法禁止使用\"祛风散寒\"等中医医疗效应用语", suggestions: ["温暖", "舒适", "放松"]),
            WordEntry(word: "补气", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"补气\"等中医保健功效宣传", suggestions: ["滋补", "调理", "养护"]),
            WordEntry(word: "养血", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"养血\"等中医保健功效宣传", suggestions: ["滋补", "调理", "养护"]),
            WordEntry(word: "滋阴", category: "广告法保健食品宣传", reason: "非保健食品禁止使用\"滋阴\"等中医保健功效宣传", suggestions: ["滋补", "调理", "养护"]),
            WordEntry(word: "壮阳", category: "广告法保健食品宣传", reason: "广告法禁止使用\"壮阳\"等不当功效宣传", suggestions: ["滋补", "调理", "养护"]),
            WordEntry(word: "延时", category: "广告法保健食品宣传", reason: "广告法禁止使用\"延时\"等不当功效宣传", suggestions: ["持久", "调理", "养护"]),
            WordEntry(word: "增大", category: "广告法虚假宣传", reason: "广告法禁止使用\"增大\"等无法证实的功效宣传", suggestions: ["改善", "调理", "养护"]),
            WordEntry(word: "增粗", category: "广告法虚假宣传", reason: "广告法禁止使用\"增粗\"等无法证实的功效宣传", suggestions: ["改善", "调理", "养护"]),
        ]
    }

    // MARK: - 敏感词库（小红书限流词等，~250条）

    private static func loadSensitiveWords() -> [WordEntry] {
        [
            // === 小红书限流词 ===
            WordEntry(word: "加微信", category: "小红书限流词", reason: "小红书平台禁止在正文/评论中引导加微信", suggestions: ["关注我", "私信交流", "一起讨论"]),
            WordEntry(word: "私信", category: "小红书限流词", reason: "小红书平台对\"私信\"等引流导向用语进行限流", suggestions: ["留言", "评论", "交流"]),
            WordEntry(word: "引流", category: "小红书限流词", reason: "小红书平台禁止在内容中引导站外引流", suggestions: ["分享", "推荐", "交流"]),
            WordEntry(word: "月入过万", category: "小红书限流词", reason: "小红书平台禁止使用\"月入过万\"等收入诱导用语", suggestions: ["有收入", "有收益", "有回报"]),
            WordEntry(word: "暴利", category: "小红书限流词", reason: "小红书平台禁止使用\"暴利\"等不当收益描述", suggestions: ["利润可观", "收益不错", "回报好"]),
            WordEntry(word: "躺赚", category: "小红书限流词", reason: "小红书平台禁止使用\"躺赚\"等不当收益承诺", suggestions: ["轻松收益", "省心", "便捷"]),
            WordEntry(word: "副业", category: "小红书限流词", reason: "小红书平台对\"副业\"等引流类内容进行限流", suggestions: ["兼职", "额外收入", "增收"]),
            WordEntry(word: "兼职", category: "小红书限流词", reason: "小红书平台对\"兼职\"等招聘类内容进行限流", suggestions: ["工作", "机会", "岗位"]),
            WordEntry(word: "赚钱", category: "小红书限流词", reason: "小红书平台对\"赚钱\"等收益诱导内容进行限流", suggestions: ["增收", "创收", "收益"]),
            WordEntry(word: "薅羊毛", category: "小红书限流词", reason: "小红书平台对\"薅羊毛\"等优惠诱导内容进行限流", suggestions: ["省钱", "优惠", "折扣"]),
            WordEntry(word: "平替", category: "小红书限流词", reason: "小红书平台对\"平替\"等比价类内容进行限流", suggestions: ["替代", "好物", "推荐"]),
            WordEntry(word: "代购", category: "小红书限流词", reason: "小红书平台禁止\"代购\"等交易行为内容", suggestions: ["购买", "选购", "入手"]),
            WordEntry(word: "海淘", category: "小红书限流词", reason: "小红书平台对\"海淘\"等跨境购物内容进行限流", suggestions: ["跨境", "进口", "全球购"]),
            WordEntry(word: "拼单", category: "小红书限流词", reason: "小红书平台禁止\"拼单\"等团购行为内容", suggestions: ["合买", "一起买", "团购"]),
            WordEntry(word: "团购", category: "小红书限流词", reason: "小红书平台对\"团购\"等交易引导内容进行限流", suggestions: ["优惠", "活动", "福利"]),
            WordEntry(word: "转卖", category: "小红书限流词", reason: "小红书平台禁止\"转卖\"等二手交易引导内容", suggestions: ["转让", "闲置处理", "出"]),
            WordEntry(word: "闲置", category: "小红书限流词", reason: "小红书平台禁止\"闲置\"等非官方交易引导", suggestions: ["整理", "收纳", "断舍离"]),
            WordEntry(word: "变现", category: "小红书限流词", reason: "小红书平台禁止\"变现\"等收益转化导流内容", suggestions: ["收益", "转化", "价值"]),
            WordEntry(word: "提现", category: "小红书限流词", reason: "小红书平台禁止\"提现\"等收益引导内容", suggestions: ["领取", "获取", "到账"]),
            WordEntry(word: "价格", category: "小红书限流词", reason: "小红书平台对直接报价内容进行限流", suggestions: ["性价比", "价位", "预算"]),
            WordEntry(word: "多少钱", category: "小红书限流词", reason: "小红书平台对询问价格类内容进行限流", suggestions: ["价位如何", "价格区间", "预算"]),
            WordEntry(word: "便宜", category: "小红书限流词", reason: "小红书平台对\"便宜\"等价格敏感词进行限流", suggestions: ["实惠", "划算", "超值"]),
            WordEntry(word: "免费", category: "小红书限流词", reason: "小红书平台对\"免费\"等诱导性内容进行限流", suggestions: ["赠送", "福利", "惊喜"]),
            WordEntry(word: "赠送", category: "小红书限流词", reason: "小红书平台对\"赠送\"等福利诱导内容进行限流", suggestions: ["分享", "福利", "回馈"]),
            WordEntry(word: "福利", category: "小红书限流词", reason: "小红书平台对\"福利\"等诱导性内容进行限流", suggestions: ["惊喜", "好物", "分享"]),
            WordEntry(word: "抽奖", category: "小红书限流词", reason: "小红书平台对\"抽奖\"等营销活动内容进行限流", suggestions: ["活动", "互动", "回馈"]),
            WordEntry(word: "包邮", category: "小红书限流词", reason: "小红书平台对\"包邮\"等交易诱导内容进行限流", suggestions: ["免运费", "配送", "快递"]),
            WordEntry(word: "满减", category: "小红书限流词", reason: "小红书平台对\"满减\"等促销活动内容进行限流", suggestions: ["优惠活动", "折扣活动", "促销"]),
            WordEntry(word: "打折", category: "小红书限流词", reason: "小红书平台对\"打折\"等促销内容进行限流", suggestions: ["优惠", "特惠", "活动价"]),
            WordEntry(word: "优惠券", category: "小红书限流词", reason: "小红书平台对\"优惠券\"等营销内容进行限流", suggestions: ["优惠", "福利", "活动"]),
            WordEntry(word: "红包", category: "小红书限流词", reason: "小红书平台禁止\"红包\"等诱导分享内容", suggestions: ["福利", "惊喜", "回馈"]),
            WordEntry(word: "返现", category: "小红书限流词", reason: "小红书平台禁止\"返现\"等不当营销内容", suggestions: ["回馈", "福利", "优惠"]),
            WordEntry(word: "刷单", category: "小红书限流词", reason: "小红书平台禁止\"刷单\"等违规行为内容", suggestions: ["下单", "购买", "支持"]),
            WordEntry(word: "刷评", category: "小红书限流词", reason: "小红书平台禁止\"刷评\"等违规行为内容", suggestions: ["评论", "交流", "互动"]),
            WordEntry(word: "互粉", category: "小红书限流词", reason: "小红书平台禁止\"互粉\"等涨粉行为内容", suggestions: ["关注", "交流", "互动"]),
            WordEntry(word: "互关", category: "小红书限流词", reason: "小红书平台禁止\"互关\"等互推行为内容", suggestions: ["关注", "交流", "互动"]),
            WordEntry(word: "互赞", category: "小红书限流词", reason: "小红书平台禁止\"互赞\"等互刷行为内容", suggestions: ["点赞", "互动", "交流"]),
            WordEntry(word: "互评", category: "小红书限流词", reason: "小红书平台禁止\"互评\"等互刷行为内容", suggestions: ["评论", "交流", "互动"]),
            WordEntry(word: "求关注", category: "小红书限流词", reason: "小红书平台禁止\"求关注\"等涨粉行为内容", suggestions: ["关注我", "一起交流", "欢迎互动"]),
            WordEntry(word: "求赞", category: "小红书限流词", reason: "小红书平台禁止\"求赞\"等请求点赞内容", suggestions: ["点赞", "互动", "交流"]),
            WordEntry(word: "求评论", category: "小红书限流词", reason: "小红书平台禁止\"求评论\"等请求评论内容", suggestions: ["评论", "交流", "互动"]),
            WordEntry(word: "求转发", category: "小红书限流词", reason: "小红书平台禁止\"求转发\"等请求分享内容", suggestions: ["分享", "转发", "扩散"]),
            WordEntry(word: "点赞关注", category: "小红书限流词", reason: "小红书平台禁止\"点赞关注\"等涨粉引导内容", suggestions: ["关注我", "欢迎交流", "互动"]),
            WordEntry(word: "三连", category: "小红书限流词", reason: "小红书平台禁止\"三连\"等点赞收藏评论引导", suggestions: ["互动", "交流", "支持"]),
            WordEntry(word: "关注我", category: "小红书限流词", reason: "小红书平台对直接引导关注内容进行限流", suggestions: ["欢迎交流", "一起讨论", "常来看看"]),
            WordEntry(word: "戳我", category: "小红书限流词", reason: "小红书平台禁止\"戳我\"等诱导点击用语", suggestions: ["点击", "查看", "了解"]),
            WordEntry(word: "点我", category: "小红书限流词", reason: "小红书平台禁止\"点我\"等诱导点击用语", suggestions: ["查看", "了解", "进入"]),
            WordEntry(word: "看主页", category: "小红书限流词", reason: "小红书平台禁止\"看主页\"等导流行为", suggestions: ["查看更多", "查看详情", "了解"]),
            WordEntry(word: "私聊", category: "小红书限流词", reason: "小红书平台禁止\"私聊\"等引导私信内容", suggestions: ["交流", "沟通", "联系"]),
            WordEntry(word: "私我", category: "小红书限流词", reason: "小红书平台禁止\"私我\"等引导私信内容", suggestions: ["联系我", "交流", "沟通"]),
            WordEntry(word: "丝我", category: "小红书限流词", reason: "小红书平台禁止\"丝我\"等变体私信引导内容", suggestions: ["联系我", "交流", "沟通"]),
            WordEntry(word: "公众号", category: "小红书限流词", reason: "小红书平台禁止引导至微信公众号", suggestions: ["关注", "平台", "账号"]),
            WordEntry(word: "微博", category: "小红书限流词", reason: "小红书平台禁止引导至微博等竞品平台", suggestions: ["社交平台", "媒体", "平台"]),
            WordEntry(word: "抖音", category: "小红书限流词", reason: "小红书平台禁止引导至抖音等竞品平台", suggestions: ["视频平台", "短视频", "平台"]),
            WordEntry(word: "快手", category: "小红书限流词", reason: "小红书平台禁止引导至快手等竞品平台", suggestions: ["视频平台", "短视频", "平台"]),
            WordEntry(word: "淘宝", category: "小红书限流词", reason: "小红书平台禁止引导至淘宝等电商平台", suggestions: ["电商平台", "购物平台", "商城"]),
            WordEntry(word: "天猫", category: "小红书限流词", reason: "小红书平台禁止引导至天猫等电商平台", suggestions: ["电商平台", "购物平台", "商城"]),
            WordEntry(word: "京东", category: "小红书限流词", reason: "小红书平台禁止引导至京东等电商平台", suggestions: ["电商平台", "购物平台", "商城"]),
            WordEntry(word: "拼多多", category: "小红书限流词", reason: "小红书平台禁止引导至拼多多等电商平台", suggestions: ["电商平台", "购物平台", "商城"]),
            WordEntry(word: "链接", category: "小红书限流词", reason: "小红书平台禁止发布站外链接", suggestions: ["查看", "了解", "搜索"]),
            WordEntry(word: "购买链接", category: "小红书限流词", reason: "小红书平台禁止发布购买链接", suggestions: ["商品", "产品", "好物"]),
            WordEntry(word: "二维码", category: "小红书限流词", reason: "小红书平台禁止发布二维码引导关注或加群", suggestions: ["扫码", "识别", "查看"]),
            WordEntry(word: "扫码", category: "小红书限流词", reason: "小红书平台禁止扫码引流行为", suggestions: ["查看", "关注", "了解"]),
            WordEntry(word: "微信", category: "小红书限流词", reason: "小红书平台禁止引导至微信", suggestions: ["联系", "沟通", "交流"]),
            WordEntry(word: "QQ", category: "小红书限流词", reason: "小红书平台禁止引导至QQ", suggestions: ["联系", "沟通", "交流"]),
            WordEntry(word: "电话号码", category: "小红书限流词", reason: "小红书平台禁止发布电话号码等联系方式", suggestions: ["联系我", "沟通", "交流"]),
            WordEntry(word: "手机号", category: "小红书限流词", reason: "小红书平台禁止发布手机号等联系信息", suggestions: ["联系", "沟通", "交流"]),
            // === 营销敏感词 ===
            WordEntry(word: "带单", category: "营销敏感词", reason: "小红书平台禁止\"带单\"等营销引导内容", suggestions: ["推荐", "分享", "指导"]),
            WordEntry(word: "带人", category: "营销敏感词", reason: "小红书平台禁止\"带人\"等团队招募内容", suggestions: ["指导", "分享经验", "交流"]),
            WordEntry(word: "招代理", category: "营销敏感词", reason: "小红书平台禁止\"招代理\"等阶层营销招募", suggestions: ["合作", "加入", "联系"]),
            WordEntry(word: "招合伙人", category: "营销敏感词", reason: "小红书平台禁止\"招合伙人\"等商业招募内容", suggestions: ["合作", "加入", "联系"]),
            WordEntry(word: "招学员", category: "营销敏感词", reason: "小红书平台禁止\"招学员\"等招募类内容限流", suggestions: ["分享", "教学", "交流"]),
            WordEntry(word: "招加盟", category: "营销敏感词", reason: "小红书平台禁止\"招加盟\"等商业招募内容", suggestions: ["合作", "加盟", "联系"]),
            WordEntry(word: "加盟", category: "营销敏感词", reason: "小红书平台对\"加盟\"等商业推广内容进行限流", suggestions: ["合作", "加入", "联系"]),
            WordEntry(word: "代理", category: "营销敏感词", reason: "小红书平台对\"代理\"等营销模式内容进行限流", suggestions: ["合作", "代表", "经销"]),
            WordEntry(word: "分销", category: "营销敏感词", reason: "小红书平台禁止\"分销\"等多层次营销内容", suggestions: ["分享", "推荐", "推广"]),
            WordEntry(word: "裂变", category: "营销敏感词", reason: "小红书平台禁止\"裂变\"等增长营销内容", suggestions: ["增长", "扩展", "传播"]),
            WordEntry(word: "拉人头", category: "营销敏感词", reason: "小红书平台禁止\"拉人头\"等传销模式内容", suggestions: ["邀请", "推荐", "分享"]),
            WordEntry(word: "发展下线", category: "营销敏感词", reason: "小红书平台禁止\"发展下线\"等传销用语", suggestions: ["扩展", "增长", "壮大"]),
            WordEntry(word: "团队", category: "营销敏感词", reason: "小红书平台对\"团队\"等团队招募内容进行限流", suggestions: ["小组", "伙伴", "大家"]),
            WordEntry(word: "上家", category: "营销敏感词", reason: "小红书平台禁止\"上家\"等传销层级用语", suggestions: ["上级", "引路人", "推荐人"]),
            WordEntry(word: "下家", category: "营销敏感词", reason: "小红书平台禁止\"下家\"等传销层级用语", suggestions: ["下级", "新成员", "新伙伴"]),
            WordEntry(word: "直推", category: "营销敏感词", reason: "小红书平台禁止\"直推\"等直销层级用语", suggestions: ["推荐", "邀请", "分享"]),
            WordEntry(word: "间推", category: "营销敏感词", reason: "小红书平台禁止\"间推\"等直销层级用语", suggestions: ["推荐", "分享", "邀请"]),
            // === 收入敏感词 ===
            WordEntry(word: "被动收入", category: "收入敏感词", reason: "小红书平台禁止\"被动收入\"等不当收入宣传", suggestions: ["收入", "收益", "回报"]),
            WordEntry(word: "睡后收入", category: "收入敏感词", reason: "小红书平台禁止\"睡后收入\"等不当收入描述", suggestions: ["收入", "收益", "回报"]),
            WordEntry(word: "管道收入", category: "收入敏感词", reason: "小红书平台禁止\"管道收入\"等不当收入描述", suggestions: ["收入", "收益", "回报"]),
            WordEntry(word: "复利", category: "收入敏感词", reason: "小红书平台禁止\"复利\"等金融理财诱导用语", suggestions: ["收益", "增长", "积累"]),
            WordEntry(word: "理财", category: "收入敏感词", reason: "小红书平台对\"理财\"等金融内容进行限流", suggestions: ["财务", "资金", "规划"]),
            WordEntry(word: "投资", category: "收入敏感词", reason: "小红书平台对\"投资\"等金融内容进行限流", suggestions: ["投入", "配置", "规划"]),
            WordEntry(word: "股票", category: "收入敏感词", reason: "小红书平台对\"股票\"等金融内容进行限流", suggestions: ["证券", "市场", "金融"]),
            WordEntry(word: "基金", category: "收入敏感词", reason: "小红书平台对\"基金\"等金融推荐内容进行限流", suggestions: ["理财", "投资", "配置"]),
            WordEntry(word: "比特币", category: "收入敏感词", reason: "小红书平台禁止\"比特币\"等数字货币相关内容", suggestions: ["数字资产", "加密资产", "虚拟资产"]),
            WordEntry(word: "区块链", category: "收入敏感词", reason: "小红书平台对\"区块链\"等概念类内容进行限流", suggestions: ["技术", "分布式", "互联网"]),
            WordEntry(word: "挖矿", category: "收入敏感词", reason: "小红书平台禁止\"挖矿\"等数字货币相关行为", suggestions: ["获取", "参与", "贡献"]),
            WordEntry(word: "炒币", category: "收入敏感词", reason: "小红书平台禁止\"炒币\"等数字货币交易内容", suggestions: ["投资", "交易", "参与"]),
            WordEntry(word: "数字货币", category: "收入敏感词", reason: "小红书平台对\"数字货币\"等金融内容进行限流", suggestions: ["数字资产", "加密资产", "虚拟资产"]),
            // === 医疗健康敏感词 ===
            WordEntry(word: "医疗", category: "医疗健康敏感词", reason: "小红书平台对\"医疗\"等专业医疗内容有严格审核", suggestions: ["健康", "养生", "护理"]),
            WordEntry(word: "医院", category: "医疗健康敏感词", reason: "小红书平台对推荐特定医院内容进行限流", suggestions: ["医疗机构", "就诊", "就医"]),
            WordEntry(word: "医生", category: "医疗健康敏感词", reason: "小红书平台对推荐特定医生内容进行限流", suggestions: ["医师", "专家", "专业人士"]),
            WordEntry(word: "手术", category: "医疗健康敏感词", reason: "小红书平台对\"手术\"等医疗内容有严格审核", suggestions: ["操作", "治疗", "方案"]),
            WordEntry(word: "整容", category: "医疗健康敏感词", reason: "小红书平台对\"整容\"等医美内容进行限流", suggestions: ["医美", "变美", "改善"]),
            WordEntry(word: "整形", category: "医疗健康敏感词", reason: "小红书平台对\"整形\"等医美内容进行限流", suggestions: ["医美", "改善", "调整"]),
            WordEntry(word: "隆鼻", category: "医疗健康敏感词", reason: "小红书平台对\"隆鼻\"等医美项目内容进行限流", suggestions: ["鼻部改善", "鼻部调整", "鼻型"]),
            WordEntry(word: "割双眼皮", category: "医疗健康敏感词", reason: "小红书平台对\"割双眼皮\"等医美项目进行限流", suggestions: ["眼部改善", "眼妆", "眼型"]),
            WordEntry(word: "抽脂", category: "医疗健康敏感词", reason: "小红书平台对\"抽脂\"等医美手术内容进行限流", suggestions: ["塑形", "减脂", "体态管理"]),
            WordEntry(word: "美白针", category: "医疗健康敏感词", reason: "小红书平台对\"美白针\"等医美项目内容进行限流", suggestions: ["美白", "提亮", "焕亮"]),
            WordEntry(word: "瘦脸针", category: "医疗健康敏感词", reason: "小红书平台对\"瘦脸针\"等医美项目内容进行限流", suggestions: ["V脸", "紧致", "提拉"]),
            WordEntry(word: "玻尿酸", category: "医疗健康敏感词", reason: "小红书平台对\"玻尿酸\"等医美产品内容进行限流", suggestions: ["填充", "保湿", "补水"]),
            WordEntry(word: "肉毒素", category: "医疗健康敏感词", reason: "小红书平台对\"肉毒素\"等医美药品内容进行限流", suggestions: ["除皱", "放松", "改善"]),
            WordEntry(word: "水光针", category: "医疗健康敏感词", reason: "小红书平台对\"水光针\"等医美项目内容进行限流", suggestions: ["补水", "保湿", "护肤"]),
            WordEntry(word: "热玛吉", category: "医疗健康敏感词", reason: "小红书平台对\"热玛吉\"等医美仪器内容进行限流", suggestions: ["紧致", "提拉", "抗衰"]),
            WordEntry(word: "超声刀", category: "医疗健康敏感词", reason: "小红书平台对\"超声刀\"等医美项目内容进行限流", suggestions: ["紧致", "提拉", "抗衰"]),
            // === 金融敏感词 ===
            WordEntry(word: "网贷", category: "金融敏感词", reason: "小红书平台禁止\"网贷\"等金融借贷推广内容", suggestions: ["贷款", "借款", "金融"]),
            WordEntry(word: "借贷", category: "金融敏感词", reason: "小红书平台对\"借贷\"等金融产品推广进行限流", suggestions: ["贷款", "借款", "金融"]),
            WordEntry(word: "贷款", category: "金融敏感词", reason: "小红书平台对\"贷款\"等金融推广内容进行限流", suggestions: ["借款", "资金", "金融"]),
            WordEntry(word: "信用卡", category: "金融敏感词", reason: "小红书平台对\"信用卡\"等金融推广内容进行限流", suggestions: ["银行卡", "支付", "消费"]),
            WordEntry(word: "套现", category: "金融敏感词", reason: "小红书平台禁止\"套现\"等违规金融行为内容", suggestions: ["取现", "提取", "使用"]),
            WordEntry(word: "花呗", category: "金融敏感词", reason: "小红书平台对\"花呗\"等金融产品推广进行限流", suggestions: ["支付", "信用支付", "分期"]),
            WordEntry(word: "借呗", category: "金融敏感词", reason: "小红书平台对\"借呗\"等金融产品推广进行限流", suggestions: ["借款", "贷款", "资金"]),
            WordEntry(word: "白条", category: "金融敏感词", reason: "小红书平台对\"白条\"等金融产品推广进行限流", suggestions: ["信用支付", "分期", "支付"]),
            // === 平台竞品词 ===
            WordEntry(word: "传销", category: "平台竞品词", reason: "小红书平台禁止\"传销\"等违规商业行为内容", suggestions: ["模式", "营销", "商业"]),
            WordEntry(word: "直销", category: "平台竞品词", reason: "小红书平台对\"直销\"等营销模式内容进行限流", suggestions: ["销售", "营销", "推广"]),
            WordEntry(word: "微商", category: "平台竞品词", reason: "小红书平台对\"微商\"等社交电商内容进行限流", suggestions: ["社交电商", "电商", "线上销售"]),
            WordEntry(word: "社交电商", category: "平台竞品词", reason: "小红书平台对\"社交电商\"等竞品模式内容进行限流", suggestions: ["电商", "线上", "购物"]),
            // === 内容安全敏感词 ===
            WordEntry(word: "政治", category: "内容安全", reason: "小红书平台禁止涉及不当政治内容讨论", suggestions: ["政策", "规则", "制度"]),
            WordEntry(word: "敏感词", category: "内容安全", reason: "小红书平台对讨论敏感词本身的内容进行限流", suggestions: ["关键词", "违禁词", "规范词"]),
            WordEntry(word: "封号", category: "内容安全", reason: "小红书平台禁止讨论\"封号\"等平台处罚相关内容", suggestions: ["违规", "处罚", "规范"]),
            WordEntry(word: "限流", category: "内容安全", reason: "小红书平台禁止讨论\"限流\"等平台算法相关内容", suggestions: ["推荐", "流量", "曝光"]),
            WordEntry(word: "屏蔽", category: "内容安全", reason: "小红书平台禁止讨论\"屏蔽\"等平台审核相关内容", suggestions: ["过滤", "审核", "规范"]),
            WordEntry(word: "举报", category: "内容安全", reason: "小红书平台对\"举报\"等投诉相关内容进行限流", suggestions: ["反馈", "投诉", "建议"]),
            WordEntry(word: "删除", category: "内容安全", reason: "小红书平台对讨论内容删除相关话题进行限流", suggestions: ["移除", "下架", "调整"]),
            WordEntry(word: "违规", category: "内容安全", reason: "小红书平台对讨论违规相关内容进行限流", suggestions: ["规范", "规则", "标准"]),
            WordEntry(word: "审核", category: "内容安全", reason: "小红书平台对讨论审核机制相关内容进行限流", suggestions: ["检查", "规范", "标准"]),
            // === 搬运/抄袭敏感词 ===
            WordEntry(word: "搬运", category: "内容规范", reason: "小红书平台禁止\"搬运\"等非原创内容行为", suggestions: ["分享", "整理", "收集"]),
            WordEntry(word: "抄袭", category: "内容规范", reason: "小红书平台对抄袭相关内容进行限流", suggestions: ["参考", "借鉴", "学习"]),
            WordEntry(word: "洗稿", category: "内容规范", reason: "小红书平台禁止洗稿等伪原创行为", suggestions: ["改写", "整理", "再创作"]),
            WordEntry(word: "伪原创", category: "内容规范", reason: "小红书平台对伪原创内容进行降权处理", suggestions: ["原创", "创作", "分享"]),
            // === 用户行为敏感词 ===
            WordEntry(word: "取关", category: "用户行为", reason: "小红书平台对\"取关\"等负面互动内容进行限流", suggestions: ["取消关注", "不再关注", "移除"]),
            WordEntry(word: "拉黑", category: "用户行为", reason: "小红书平台对\"拉黑\"等用户行为内容进行限流", suggestions: ["屏蔽", "过滤", "管理"]),
            WordEntry(word: "黑粉", category: "用户行为", reason: "小红书平台对\"黑粉\"等负面内容进行限流", suggestions: ["观众", "用户", "粉丝"]),
            WordEntry(word: "喷子", category: "用户行为", reason: "小红书平台对\"喷子\"等负面内容进行限流", suggestions: ["评论", "网友", "用户"]),
            WordEntry(word: "杠精", category: "用户行为", reason: "小红书平台对\"杠精\"等负面内容进行限流", suggestions: ["评论", "网友", "讨论"]),
            WordEntry(word: "键盘侠", category: "用户行为", reason: "小红书平台对\"键盘侠\"等负面内容进行限流", suggestions: ["网友", "用户", "评论者"]),
            // === 数据/流量敏感词 ===
            WordEntry(word: "流量", category: "流量敏感词", reason: "小红书平台对讨论\"流量\"相关内容进行限流", suggestions: ["曝光", "阅读量", "浏览量"]),
            WordEntry(word: "粉丝", category: "流量敏感词", reason: "小红书平台对\"粉丝\"增长相关内容进行限流", suggestions: ["关注者", "读者", "用户"]),
            WordEntry(word: "涨粉", category: "流量敏感词", reason: "小红书平台禁止\"涨粉\"等粉丝增长诱导内容", suggestions: ["增长", "关注", "互动"]),
            WordEntry(word: "数据", category: "流量敏感词", reason: "小红书平台对分享账号数据内容进行限流", suggestions: ["效果", "结果", "反馈"]),
            WordEntry(word: "播放量", category: "流量敏感词", reason: "小红书平台对\"播放量\"等数据内容进行限流", suggestions: ["观看", "浏览", "阅读"]),
            WordEntry(word: "阅读量", category: "流量敏感词", reason: "小红书平台对\"阅读量\"等数据内容进行限流", suggestions: ["阅读", "浏览", "查看"]),
            WordEntry(word: "曝光量", category: "流量敏感词", reason: "小红书平台对\"曝光量\"等数据内容进行限流", suggestions: ["曝光", "展示", "推荐"]),
            WordEntry(word: "转化率", category: "流量敏感词", reason: "小红书平台对\"转化率\"等商业数据内容进行限流", suggestions: ["效果", "结果", "反馈"]),
            WordEntry(word: "ROI", category: "流量敏感词", reason: "小红书平台对\"ROI\"等商业数据内容进行限流", suggestions: ["回报", "效果", "收益"]),
            WordEntry(word: "投产比", category: "流量敏感词", reason: "小红书平台对\"投产比\"等商业数据内容进行限流", suggestions: ["效果", "回报", "收益"]),
            // === 社交诱导敏感词 ===
            WordEntry(word: "拉群", category: "社交诱导", reason: "小红书平台禁止\"拉群\"等组织群聊行为", suggestions: ["群聊", "交流", "讨论"]),
            WordEntry(word: "建群", category: "社交诱导", reason: "小红书平台禁止\"建群\"等群组组织行为", suggestions: ["交流", "讨论", "互动"]),
            WordEntry(word: "进群", category: "社交诱导", reason: "小红书平台禁止引导\"进群\"等私域导流", suggestions: ["加入", "交流", "讨论"]),
            WordEntry(word: "扫码进群", category: "社交诱导", reason: "小红书平台禁止扫码进群等私域导流行为", suggestions: ["加入群聊", "交流", "讨论"]),
            WordEntry(word: "加群", category: "社交诱导", reason: "小红书平台禁止\"加群\"等群组引导行为", suggestions: ["交流群", "讨论", "互动"]),
            // === 敏感品牌词 ===
            WordEntry(word: "爱马仕", category: "敏感品牌", reason: "小红书平台对高端品牌涉及假货鉴别等内容有严格审核", suggestions: ["奢侈品牌", "高端品牌", "大牌"]),
            WordEntry(word: "香奈儿", category: "敏感品牌", reason: "小红书平台对奢侈品牌鉴别相关内容进行审核", suggestions: ["奢侈品牌", "高端品牌", "大牌"]),
            WordEntry(word: "LV", category: "敏感品牌", reason: "小红书平台对奢侈品牌鉴别相关内容进行审核", suggestions: ["奢侈品牌", "高端品牌", "大牌"]),
            WordEntry(word: "古驰", category: "敏感品牌", reason: "小红书平台对奢侈品牌鉴别相关内容进行审核", suggestions: ["奢侈品牌", "高端品牌", "大牌"]),
            WordEntry(word: "劳力士", category: "敏感品牌", reason: "小红书平台对高端腕表鉴别相关内容进行审核", suggestions: ["腕表", "手表", "高端品牌"]),
            // === 负面情绪词 ===
            WordEntry(word: "差评", category: "负面评价", reason: "小红书平台对\"差评\"等负面评价内容进行限流", suggestions: ["评价", "反馈", "意见"]),
            WordEntry(word: "踩雷", category: "负面评价", reason: "小红书平台对\"踩雷\"等负面内容进行限流", suggestions: ["不推荐", "避雷", "注意"]),
            WordEntry(word: "避雷", category: "负面评价", reason: "小红书平台对\"避雷\"等负面引导内容进行限流", suggestions: ["注意", "提醒", "谨慎选择"]),
            WordEntry(word: "翻车", category: "负面评价", reason: "小红书平台对\"翻车\"等负面内容进行限流", suggestions: ["意外", "问题", "不完美"]),
            WordEntry(word: "智商税", category: "负面评价", reason: "小红书平台对\"智商税\"等负面评价内容进行限流", suggestions: ["性价比", "价值", "价格"]),
            WordEntry(word: "割韭菜", category: "负面评价", reason: "小红书平台对\"割韭菜\"等负面商业评价进行限流", suggestions: ["商业模式", "营销", "价格"]),
            WordEntry(word: "套路", category: "负面评价", reason: "小红书平台对\"套路\"等负面营销评价进行限流", suggestions: ["方法", "技巧", "策略"]),
            WordEntry(word: "踩坑", category: "负面评价", reason: "小红书平台对\"踩坑\"等负面经验分享进行限流", suggestions: ["经验", "教训", "注意"]),
            WordEntry(word: "后悔", category: "负面评价", reason: "小红书平台对\"后悔\"等负面情绪内容进行限流", suggestions: ["感受", "体验", "反思"]),
            WordEntry(word: "失败", category: "负面评价", reason: "小红书平台对\"失败\"等负面内容进行限流", suggestions: ["尝试", "经历", "经验"]),
            // === 促销活动敏感词 ===
            WordEntry(word: "促销", category: "促销敏感词", reason: "小红书平台对\"促销\"等营销活动内容进行限流", suggestions: ["活动", "优惠", "特惠"]),
            WordEntry(word: "特价", category: "促销敏感词", reason: "小红书平台对\"特价\"等价格促销内容进行限流", suggestions: ["优惠价", "活动价", "好价"]),
            WordEntry(word: "清仓", category: "促销敏感词", reason: "小红书平台对\"清仓\"等促销内容进行限流", suggestions: ["特惠", "优惠", "活动"]),
            WordEntry(word: "甩卖", category: "促销敏感词", reason: "小红书平台对\"甩卖\"等不当促销内容进行限流", suggestions: ["优惠", "特惠", "折扣"]),
            WordEntry(word: "大促", category: "促销敏感词", reason: "小红书平台对\"大促\"等大型促销内容进行限流", suggestions: ["活动", "优惠", "促销活动"]),
            WordEntry(word: "双十一", category: "促销敏感词", reason: "小红书平台对\"双十一\"等电商大促活动内容有限流规则", suggestions: ["购物节", "大促活动", "优惠活动"]),
            WordEntry(word: "618", category: "促销敏感词", reason: "小红书平台对\"618\"等电商大促活动内容有限流规则", suggestions: ["购物节", "大促活动", "优惠活动"]),
            WordEntry(word: "买一送一", category: "促销敏感词", reason: "小红书平台对\"买一送一\"等具体促销内容进行限流", suggestions: ["超值优惠", "多买多送", "赠品"]),
            // === 其他平台提及词 ===
            WordEntry(word: "知乎", category: "竞品平台", reason: "小红书平台禁止引导至知乎等竞品平台", suggestions: ["内容平台", "知识平台", "问答平台"]),
            WordEntry(word: "B站", category: "竞品平台", reason: "小红书平台禁止引导至B站等竞品平台", suggestions: ["视频平台", "内容平台", "社区"]),
            WordEntry(word: "bilibili", category: "竞品平台", reason: "小红书平台禁止引导至bilibili等竞品平台", suggestions: ["视频平台", "内容平台", "社区"]),
            WordEntry(word: "小红书", category: "平台自指", reason: "小红书平台对在内容中过度提及\"小红书\"本身进行限流", suggestions: ["平台", "这里", "这个APP"]),
            WordEntry(word: "西瓜视频", category: "竞品平台", reason: "小红书平台禁止引导至西瓜视频等竞品平台", suggestions: ["视频平台", "内容平台", "社区"]),
            WordEntry(word: "视频号", category: "竞品平台", reason: "小红书平台禁止引导至视频号等竞品平台", suggestions: ["视频平台", "内容平台", "社区"]),
            // === 交易行为敏感词 ===
            WordEntry(word: "出物", category: "交易行为", reason: "小红书平台禁止\"出物\"等非官方交易引导", suggestions: ["转让", "分享", "推荐"]),
            WordEntry(word: "出闲置", category: "交易行为", reason: "小红书平台禁止个人闲置交易引导", suggestions: ["转让", "断舍离", "整理"]),
            WordEntry(word: "换物", category: "交易行为", reason: "小红书平台禁止\"换物\"等非官方交换行为", suggestions: ["交换", "分享", "互赠"]),
            WordEntry(word: "收物", category: "交易行为", reason: "小红书平台禁止\"收物\"等非官方收购行为", suggestions: ["求购", "寻找", "想买"]),
            WordEntry(word: "询价", category: "交易行为", reason: "小红书平台禁止\"询价\"等交易沟通内容", suggestions: ["了解", "咨询", "关注"]),
            WordEntry(word: "定价", category: "交易行为", reason: "小红书平台禁止\"定价\"等交易相关内容", suggestions: ["价格", "价位", "行情"]),
            WordEntry(word: "成交", category: "交易行为", reason: "小红书平台禁止\"成交\"等交易成功内容", suggestions: ["交易", "完成", "售出"]),
            WordEntry(word: "已出", category: "交易行为", reason: "小红书平台禁止\"已出\"等交易状态更新内容", suggestions: ["已转让", "已处理", "已售"]),
            WordEntry(word: "已售", category: "交易行为", reason: "小红书平台禁止\"已售\"等交易状态内容", suggestions: ["已出", "已转让", "已处理"]),
            // === 招聘敏感词 ===
            WordEntry(word: "招聘", category: "招聘敏感词", reason: "小红书平台对\"招聘\"等人才招募内容进行限流", suggestions: ["招人", "岗位", "机会"]),
            WordEntry(word: "招人", category: "招聘敏感词", reason: "小红书平台对\"招人\"等招聘内容进行限流", suggestions: ["招募", "岗位", "机会"]),
            WordEntry(word: "找工作", category: "招聘敏感词", reason: "小红书平台对\"找工作\"等求职内容进行限流", suggestions: ["求职", "职业", "岗位"]),
            WordEntry(word: "求职", category: "招聘敏感词", reason: "小红书平台对\"求职\"等内容进行限流", suggestions: ["找工作", "岗位", "职业"]),
            WordEntry(word: "内推", category: "招聘敏感词", reason: "小红书平台对\"内推\"等招聘推荐内容进行限流", suggestions: ["推荐", "岗位", "机会"]),
            // === 活动引导敏感词 ===
            WordEntry(word: "点赞", category: "互动引导", reason: "小红书平台对\"点赞\"等互动引导内容进行限流", suggestions: ["互动", "支持", "认可"]),
            WordEntry(word: "收藏", category: "互动引导", reason: "小红书平台对\"收藏\"等互动引导内容进行限流", suggestions: ["保存", "留存", "备忘"]),
            WordEntry(word: "评论", category: "互动引导", reason: "小红书平台对\"评论\"等互动引导内容进行限流", suggestions: ["交流", "讨论", "互动"]),
            WordEntry(word: "转发", category: "互动引导", reason: "小红书平台对\"转发\"等互动引导内容进行限流", suggestions: ["分享", "传播", "推荐"]),
            WordEntry(word: "关注", category: "互动引导", reason: "小红书平台对\"关注\"等涨粉引导内容进行限流", suggestions: ["订阅", "追随", "支持"]),
            // === 营销活动敏感词 ===
            WordEntry(word: "活动", category: "营销活动", reason: "小红书平台对\"活动\"等营销推广内容进行限流", suggestions: ["福利", "惊喜", "回馈"]),
            WordEntry(word: "奖品", category: "营销活动", reason: "小红书平台对\"奖品\"等营销活动内容进行限流", suggestions: ["礼物", "福利", "回馈"]),
            WordEntry(word: "礼品", category: "营销活动", reason: "小红书平台对\"礼品\"等营销内容进行限流", suggestions: ["礼物", "福利", "伴手礼"]),
            WordEntry(word: "送礼物", category: "营销活动", reason: "小红书平台对\"送礼物\"等营销活动内容进行限流", suggestions: ["分享", "回馈", "福利"]),
            WordEntry(word: "有奖", category: "营销活动", reason: "小红书平台对\"有奖\"等营销活动内容进行限流", suggestions: ["福利", "活动", "回馈"]),
            WordEntry(word: "中奖", category: "营销活动", reason: "小红书平台对\"中奖\"等抽奖活动内容进行限流", suggestions: ["获奖", "幸运", "好运"]),
            // === 生活方式敏感词 ===
            WordEntry(word: "酒精", category: "内容敏感", reason: "小红书平台对酒精相关内容有年龄限制和审核规则", suggestions: ["饮品", "微醺", "酒"]),
            WordEntry(word: "香烟", category: "内容敏感", reason: "小红书平台禁止香烟等烟草类产品推广", suggestions: ["商品", "产品", "物品"]),
            WordEntry(word: "电子烟", category: "内容敏感", reason: "小红书平台禁止电子烟相关内容推广", suggestions: ["替代品", "健康", "戒烟"]),
            WordEntry(word: "赌博", category: "内容敏感", reason: "小红书平台禁止赌博相关内容", suggestions: ["游戏", "娱乐", "休闲"]),
            WordEntry(word: "彩票", category: "内容敏感", reason: "小红书平台禁止彩票相关内容推广", suggestions: ["游戏", "娱乐", "抽奖"]),
            // === 引流变体词 ===
            WordEntry(word: "V我", category: "引流变体", reason: "小红书平台禁止\"V我\"等变体私信引导", suggestions: ["联系我", "找我", "沟通"]),
            WordEntry(word: "戳我头像", category: "引流变体", reason: "小红书平台禁止\"戳我头像\"等变体导流行为", suggestions: ["查看资料", "了解", "关注"]),
            WordEntry(word: "看置顶", category: "引流变体", reason: "小红书平台禁止\"看置顶\"等引导浏览主页行为", suggestions: ["查看", "了解", "搜索"]),
            WordEntry(word: "主页自取", category: "引流变体", reason: "小红书平台禁止\"主页自取\"等引导浏览主页行为", suggestions: ["查看", "了解", "搜索"]),
            WordEntry(word: "粉丝群", category: "引流变体", reason: "小红书平台禁止\"粉丝群\"等建群导流行为", suggestions: ["交流", "互动", "社群"]),
            // === 额外小红书限流词补充 ===
            WordEntry(word: "赚钱项目", category: "小红书限流词", reason: "小红书平台禁止\"赚钱项目\"等收益诱导内容", suggestions: ["项目", "机会", "方向"]),
            WordEntry(word: "日赚", category: "小红书限流词", reason: "小红书平台禁止\"日赚\"等具体收益承诺", suggestions: ["收益", "收入", "回报"]),
            WordEntry(word: "月入", category: "小红书限流词", reason: "小红书平台禁止\"月入\"等具体金额收益诱导", suggestions: ["收益", "收入", "回报"]),
            WordEntry(word: "年入百万", category: "小红书限流词", reason: "小红书平台禁止\"年入百万\"等夸大收入宣传", suggestions: ["高收入", "好收益", "丰厚回报"]),
            WordEntry(word: "财务自由", category: "小红书限流词", reason: "小红书平台禁止\"财务自由\"等不当收益承诺", suggestions: ["财务规划", "资产配置", "理财规划"]),
            WordEntry(word: "人生赢家", category: "小红书限流词", reason: "小红书平台禁止\"人生赢家\"等不当成功学用语", suggestions: ["成功人士", "优秀", "成功"]),
            WordEntry(word: "成功案例", category: "小红书限流词", reason: "小红书平台禁止\"成功案例\"等营销宣传用语", suggestions: ["案例", "实例", "经历"]),
            WordEntry(word: "真实案例", category: "小红书限流词", reason: "小红书平台禁止\"真实案例\"等无法证实的案例宣传", suggestions: ["案例", "实例", "经历"]),
            WordEntry(word: "学员案例", category: "小红书限流词", reason: "小红书平台禁止\"学员案例\"等培训宣传内容", suggestions: ["案例", "实例", "成果"]),
            WordEntry(word: "实操", category: "小红书限流词", reason: "小红书平台禁止\"实操\"等培训类营销内容", suggestions: ["操作", "实践", "动手"]),
            WordEntry(word: "手把手", category: "小红书限流词", reason: "小红书平台禁止\"手把手\"等培训诱导用语", suggestions: ["指导", "教学", "带教"]),
            WordEntry(word: "一对一", category: "小红书限流词", reason: "小红书平台禁止\"一对一\"等私教培训导流", suggestions: ["个性化", "专属", "定制"]),
            WordEntry(word: "保姆级", category: "小红书限流词", reason: "小红书平台禁止\"保姆级\"等过度承诺教学用语", suggestions: ["详细", "细致", "全面"]),
            WordEntry(word: "零基础", category: "小红书限流词", reason: "小红书平台禁止\"零基础\"等培训诱导用语", suggestions: ["入门", "新手", "初学者"]),
            WordEntry(word: "小白", category: "小红书限流词", reason: "小红书平台禁止\"小白\"等培训诱导用语", suggestions: ["新手", "初学者", "入门"]),
            WordEntry(word: "速成", category: "小红书限流词", reason: "小红书平台禁止\"速成\"等培训类效果承诺", suggestions: ["高效", "快速", "系统"]),
            WordEntry(word: "秘籍", category: "小红书限流词", reason: "小红书平台禁止\"秘籍\"等不当营销用语", suggestions: ["技巧", "方法", "心得"]),
            WordEntry(word: "干货", category: "小红书限流词", reason: "小红书平台对\"干货\"等过度营销用语进行限流", suggestions: ["经验", "分享", "技巧"]),
            WordEntry(word: "必看", category: "小红书限流词", reason: "小红书平台禁止\"必看\"等强制推适用语", suggestions: ["推荐看", "值得看", "建议看"]),
            WordEntry(word: "强烈推荐", category: "小红书限流词", reason: "小红书平台禁止\"强烈推荐\"等过度推适用语", suggestions: ["推荐", "值得推荐", "不错"]),
            WordEntry(word: "宝藏", category: "小红书限流词", reason: "小红书平台对\"宝藏\"等过度营销用语进行限流", suggestions: ["好物", "优质", "精品"]),
            WordEntry(word: "绝绝子", category: "小红书限流词", reason: "小红书平台对\"绝绝子\"等过度营销用语进行限流", suggestions: ["非常棒", "太赞了", "超喜欢"]),
            WordEntry(word: "YYDS", category: "小红书限流词", reason: "小红书平台对\"YYDS\"等网络夸赞用语进行限流", suggestions: ["太棒了", "非常好", "赞不绝口"]),
            WordEntry(word: "天花板", category: "小红书限流词", reason: "小红书平台禁止\"天花板\"等顶级评价用语", suggestions: ["顶尖", "一流", "非常出色"]),
            WordEntry(word: "封神", category: "小红书限流词", reason: "小红书平台禁止\"封神\"等过度评价用语", suggestions: ["出色", "优秀", "卓越"]),
        ]
    }
}
