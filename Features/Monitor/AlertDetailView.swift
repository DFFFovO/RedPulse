//
//  AlertDetailView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  预警详情视图。
//  展示单条预警的完整信息，包括严重度标签、原文内容、
//  AI 回复建议卡片（三种方案），以及标记已处理/忽略的操作栏。
//

import SwiftUI
import SwiftData

// MARK: - AlertDetailView

/// 预警详情视图，展示单条舆情预警的全部信息和处置工具。
///
/// 页面结构：
/// - **头部区域**：严重度徽章、产品名称和时间戳
/// - **原文区域**：展示用户评论原文，附带来源标签和「查看原笔记」跳转
/// - **AI 回复建议**：水平滚动的三张回复方案卡片，支持一键复制
/// - **底部操作栏**：「标记已处理」和「忽略此条」两个操作按钮
struct AlertDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var alert: AlertCacheModel

    @State private var showToast = false
    @State private var toastMessage = ""
    @State private var isProcessing = false

    private var severityColor: Color {
        alert.severity == "严重" ? RPColor.danger : RPColor.brand
    }

    private var severityIcon: String {
        alert.severity == "严重" ? "exclamationmark.triangle.fill" : "exclamationmark.circle.fill"
    }

    let replySuggestions: [ReplySuggestion] = [
        ReplySuggestion(
            title: "方案1：真诚道歉型",
            subtitle: "适用于明确的产品问题或服务失误",
            content: "亲爱的用户，非常抱歉给您带来了不好的体验！您反馈的问题我们已经收到，团队正在全力排查和优化。感谢您的宝贵意见，我们会持续改进产品和服务。如有进一步问题，欢迎随时联系我们～"
        ),
        ReplySuggestion(
            title: "方案2：专业解释型",
            subtitle: "适用于误解或需要澄清的情况",
            content: "感谢您的反馈！关于您提到的这个问题，想跟您解释一下：我们的产品在设计时考虑了多方面因素，您提到的情况可能是因为个体差异导致。建议您尝试我们的官方推荐使用方法，如有疑问可以私信我们的客服团队，会为您一对一解答哦～"
        ),
        ReplySuggestion(
            title: "方案3：引导私聊型",
            subtitle: "适用于需要进一步沟通的复杂情况",
            content: "您好，看到您的反馈我们非常重视！为了更好地帮您解决问题，建议您通过私信方式联系我们的客服团队，提供更多详细信息，我们会尽快为您处理。感谢您的理解和支持！"
        )
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                headerSection
                commentSection
                aiReplySection
            }
            .padding(16)
        }
        .background(RPColor.background)
        .navigationTitle("预警详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if alert.isProcessed {
                    Text("已处理")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(RPColor.success)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RPColor.success.opacity(0.1))
                        .clipShape(Capsule())
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            bottomActionBar
        }
        .overlay(alignment: .bottom) {
            if showToast {
                toastView
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .padding(.bottom, 100)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: showToast)
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                HStack(spacing: 4) {
                    Image(systemName: severityIcon)
                        .font(.system(size: 14))
                    Text(alert.severity)
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundColor(severityColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(severityColor.opacity(0.1))
                .clipShape(Capsule())

                Text(alert.productName)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.primary)

                Spacer()
            }

            HStack(spacing: 4) {
                Image(systemName: "clock")
                    .font(.system(size: 11))
                Text(alert.timestamp, format: .dateTime.year().month().day().hour().minute())
                    .font(.system(size: 12))
            }
            .foregroundColor(.secondary)
        }
    }

    private var commentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("原文内容")
                    .font(.headline)
                    .foregroundColor(.primary)

                Spacer()

                if !alert.source.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "tag")
                            .font(.system(size: 10))
                        Text(alert.source)
                            .font(.system(size: 11))
                    }
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.secondary.opacity(0.1))
                    .clipShape(Capsule())
                }
            }

            Text(alert.comment)
                .font(.system(size: 14))
                .foregroundColor(.primary)
                .lineSpacing(4)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: {
                openOriginalNote()
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 13))
                    Text("查看原笔记")
                        .font(.system(size: 13, weight: .medium))
                }
                .foregroundColor(RPColor.brand)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(RPColor.brand.opacity(0.1))
                .cornerRadius(8)
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(RPColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous)
                .stroke(RPColor.border, lineWidth: 1)
        )
    }

    private var aiReplySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.system(size: 14))
                    .foregroundColor(RPColor.brand)
                Text("AI回复建议")
                    .font(.headline)
                    .foregroundColor(.primary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(replySuggestions) { suggestion in
                        replyCard(suggestion: suggestion)
                    }
                }
                .padding(.horizontal, 2)
            }
        }
    }

    private func replyCard(suggestion: ReplySuggestion) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(suggestion.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.primary)

                Text(suggestion.subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }

            Divider()

            Text(suggestion.content)
                .font(.system(size: 12))
                .foregroundColor(.primary)
                .lineSpacing(3)
                .lineLimit(10)

            Spacer()

            Button(action: {
                copyToClipboard(suggestion.content)
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 11))
                    Text("一键复制")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundColor(RPColor.brand)
                .frame(maxWidth: .infinity)
                .frame(height: 32)
                .background(RPColor.brand.opacity(0.1))
                .cornerRadius(8)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .frame(width: 260)
        .frame(maxHeight: 320)
        .background(RPColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous)
                .stroke(RPColor.border, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 2)
    }

    private var bottomActionBar: some View {
        HStack(spacing: 14) {
            Button(action: {
                markAsProcessed()
            }) {
                HStack(spacing: 6) {
                    if isProcessing {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    } else {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 15))
                        Text("标记已处理")
                            .font(.system(size: 14, weight: .semibold))
                    }
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(alert.isProcessed ? RPColor.textTertiary : RPColor.success)
                )
            }
            .disabled(alert.isProcessed || isProcessing)
            .buttonStyle(.plain)

            Button(action: { ignoreAlert() }) {
                Text("忽略此条")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(RPColor.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous)
                            .stroke(RPColor.borderStrong, lineWidth: 1)
                    )
            }
            .disabled(isProcessing)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.regularMaterial)
    }

    private var toastView: some View {
        Text(toastMessage)
            .font(.system(size: 14, weight: .medium))
            .foregroundColor(.white)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(Capsule().fill(Color.black.opacity(0.8)))
    }

    private func copyToClipboard(_ text: String) {
        UIPasteboard.general.string = text
        showToastMessage("已复制到剪贴板")
    }

    private func markAsProcessed() {
        isProcessing = true
        alert.isProcessed = true
        try? modelContext.save()

        let alertId = alert.id.uuidString.lowercased()
        Task {
            // Notify server that this alert has been read (fire-and-forget style,
            // but we still wait so we can clear isProcessing afterwards).
            struct MarkReadEndpoint: Endpoint {
                let alertId: String
                nonisolated var path: String { "/v1/alerts/\(alertId)/read" }
                nonisolated var method: HTTPMethod { .PATCH }
            }
            struct MarkReadResponse: Codable { let message: String }
            _ = try? await APIClient.shared.request(
                MarkReadEndpoint(alertId: alertId),
                type: MarkReadResponse.self
            )

            isProcessing = false
            showToastMessage("已标记为处理")
        }
    }

    private func ignoreAlert() {
        alert.isProcessed = true
        try? modelContext.save()
        showToastMessage("已忽略此条预警")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            dismiss()
        }
    }

    private func openOriginalNote() {
        showToastMessage("演示模式：跳转至原笔记功能即将上线")
    }

    private func showToastMessage(_ message: String) {
        toastMessage = message
        showToast = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            showToast = false
        }
    }
}

struct ReplySuggestion: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let content: String
}

#Preview {
    NavigationStack {
        AlertDetailView(alert: AlertCacheModel(
            productName: "测试产品",
            severity: "严重",
            comment: "这是一个测试评论内容，模拟用户反馈的问题描述",
            source: "小红书笔记",
            timestamp: Date()
        ))
    }
}
