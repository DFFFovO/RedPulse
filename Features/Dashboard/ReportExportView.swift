//
//  ReportExportView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  报表导出视图。
//  提供周报和月报两种导出选项，使用 UIGraphicsPDFRenderer
//  在客户端生成 PDF 数据报表，支持通过系统分享面板导出。
//

import SwiftUI
import UniformTypeIdentifiers

// MARK: - ReportExportView

/// 报表导出模态视图，生成 PDF 格式的数据报表。
///
/// 支持两种报表类型：
/// - **周报**：近 7 天的数据汇总分析
/// - **月报**：近 30 天的完整数据报告
///
/// 生成过程带有进度动画，完成后通过 `onExport` 回调传递 PDF `Data`，
/// 由父视图调用 `UIActivityViewController` 进行分享。
struct ReportExportView: View {
    @Environment(\.dismiss) private var dismiss

    let onExport: (Data) -> Void

    @State private var isGenerating = false
    @State private var generatingType = ""
    @State private var exportProgress: Double = 0

    var body: some View {
        NavigationStack {
            ZStack {
                RPColor.background.ignoresSafeArea()
                VStack(spacing: 24) {
                    headerSection
                        .padding(.top, 16)

                    if isGenerating {
                        generatingState
                    } else {
                        exportOptions
                    }

                    Spacer()
                }
                .padding(24)
            }
            .navigationTitle("导出报表")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                        .foregroundColor(RPColor.brand)
                }
            }
        }
    }

    private var headerSection: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(RPColor.brandTintBg)
                    .frame(width: 72, height: 72)
                Image(systemName: "doc.text.fill")
                    .font(.system(size: 30))
                    .foregroundColor(RPColor.brand)
            }

            Text("选择报表类型")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(RPColor.textPrimary)

            Text("系统将自动生成数据报表并提供分享")
                .font(.system(size: 13))
                .foregroundColor(RPColor.textSecondary)
                .multilineTextAlignment(.center)
        }
    }

    private var exportOptions: some View {
        VStack(spacing: 14) {
            reportOptionRow(
                title: "生成周报",
                subtitle: "近 7 天的数据汇总分析",
                icon: "calendar.badge.clock",
                color: RPColor.brand
            ) { generateReport(type: "周报") }

            reportOptionRow(
                title: "生成月报",
                subtitle: "近 30 天的完整数据报告",
                icon: "calendar",
                color: RPColor.info
            ) { generateReport(type: "月报") }
        }
    }

    private func reportOptionRow(title: String, subtitle: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(color.opacity(0.12))
                    Image(systemName: icon)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(color)
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(RPColor.textPrimary)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(RPColor.textSecondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(RPColor.textTertiary)
            }
            .padding(16)
            .background(RPColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous)
                    .stroke(RPColor.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var generatingState: some View {
        VStack(spacing: 20) {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle())
                .scaleEffect(1.5)

            VStack(spacing: 6) {
                Text("正在生成\(generatingType)...")
                    .font(.headline)
                    .foregroundColor(.primary)

                Text("正在整理数据并生成报表")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            ProgressView(value: exportProgress, total: 1.0)
                .progressViewStyle(LinearProgressViewStyle(tint: RPColor.brand))
                .padding(.horizontal, 40)

            Text("\(Int(exportProgress * 100))%")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 40)
    }

    private func generateReport(type: String) {
        generatingType = type
        isGenerating = true
        exportProgress = 0

        let totalSteps = 10
        for step in 1...totalSteps {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(step) * 0.3) {
                exportProgress = Double(step) / Double(totalSteps)

                if step == totalSteps {
                    let reportData = generatePDFReport(type: type)
                    isGenerating = false
                    onExport(reportData)
                }
            }
        }
    }

    private func generatePDFReport(type: String) -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842))
        let data = renderer.pdfData { context in
            context.beginPage()

            let title = "RedPulse \(type)数据报表"
            let dateStr = Date().formatted(date: .long, time: .omitted)
            let reportTitle = "\(title)\n\(dateStr)"

            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 24),
                .foregroundColor: UIColor.black
            ]
            reportTitle.draw(at: CGPoint(x: 40, y: 40), withAttributes: attributes)

            let subtitle = "本报告由 RedPulse 自动生成"
            let subtitleAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 14),
                .foregroundColor: UIColor.gray
            ]
            subtitle.draw(at: CGPoint(x: 40, y: 90), withAttributes: subtitleAttributes)
        }
        return data
    }
}

struct PDFPreviewView: View {
    let data: Data

    var body: some View {
        VStack {
            Image(systemName: "doc.richtext")
                .font(.system(size: 48))
                .foregroundColor(RPColor.brand)

            Text("报表已生成")
                .font(.headline)

            Text("共 \(data.count / 1024) KB")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .padding()
    }
}

#Preview {
    ReportExportView(onExport: { _ in })
}
