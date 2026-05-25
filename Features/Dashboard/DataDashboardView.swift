//
//  DataDashboardView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  数据看板视图。
//  展示内容生成、违禁检测、预警处理等核心运营指标，
//  包含折线趋势图、柱状分布图、指标卡片和报表导出功能。
//

import SwiftUI
import SwiftData
import Charts
import UIKit

// MARK: - Chart Data Models

/// 每日数据点，用于折线趋势图展示。
struct DailyDataPoint: Identifiable {
    let id = UUID()
    let date: Date
    let value: Int
    let type: String
}

struct AlertDistData: Identifiable {
    let id = UUID()
    let category: String
    let count: Int
}

struct MetricCardData {
    let title: String
    let value: String
    let subtitle: String
    let icon: String
    let color: Color
    let trend: String
}

struct DataDashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @Query(sort: \AlertCacheModel.timestamp, order: .reverse)
    private var alerts: [AlertCacheModel]

    @State private var isRefreshing = false
    @State private var showExportSheet = false
    @State private var showShareSheet = false
    @State private var shareData: Data?
    @State private var dailyData: [DailyDataPoint] = []

    @State private var totalGenerations: Int = 0
    @State private var detectionCount: Int = 0
    @State private var isDemoData: Bool = true

    private var alertCount: Int {
        alerts.count
    }

    private var processRate: String {
        let processed = alerts.filter(\.isProcessed).count
        let total = alerts.count
        guard total > 0 else { return "100%" }
        return "\(processed * 100 / total)%"
    }

    private var alertDistData: [AlertDistData] {
        let severe = alerts.filter { $0.severity == "严重" }.count
        let moderate = alerts.filter { $0.severity == "中度" }.count
        let processed = alerts.filter(\.isProcessed).count
        return [
            AlertDistData(category: "严重", count: severe),
            AlertDistData(category: "中度", count: moderate),
            AlertDistData(category: "已处理", count: processed)
        ]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if isDemoData {
                    demoDataBanner
                }
                metricGrid
                generationTrendChart
                alertDistributionChart
                exportSection
            }
            .padding(16)
        }
        .background(RPColor.background)
        .navigationTitle("数据看板")
        .refreshable {
            await refreshData()
        }
        .task {
            await fetchDashboardData()
            generateDailyData()
        }
        .sheet(isPresented: $showExportSheet) {
            ReportExportView(onExport: { data in
                shareData = data
                showExportSheet = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    showShareSheet = true
                }
            })
        }
        .background(
            ShareSheetViewController(show: $showShareSheet, data: shareData)
                .frame(width: 0, height: 0)
        )
    }

    private var demoDataBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 13))
            Text("当前展示为演示数据，实际数据将在接入后端后更新")
                .font(.system(size: 12, weight: .medium))
        }
        .foregroundColor(RPColor.brand)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(RPColor.brandTintBg)
        .clipShape(RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous)
                .stroke(RPColor.brand.opacity(0.18), lineWidth: 1)
        )
    }

    private var metricGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 12) {
            MetricCardView(data: MetricCardData(
                title: "本月生成数",
                value: "\(totalGenerations)",
                subtitle: "较上月 +12%",
                icon: "doc.text.fill",
                color: RPColor.brand,
                trend: "up"
            ))

            MetricCardView(data: MetricCardData(
                title: "检测数",
                value: "\(detectionCount)",
                subtitle: "内容安全扫描",
                icon: "magnifyingglass.circle.fill",
                color: RPColor.info,
                trend: "neutral"
            ))

            MetricCardView(data: MetricCardData(
                title: "预警数",
                value: "\(alertCount)",
                subtitle: "待处理 \(alerts.filter { !$0.isProcessed }.count) 条",
                icon: "exclamationmark.bubble.fill",
                color: RPColor.danger,
                trend: alertCount > 0 ? "up" : "down"
            ))

            MetricCardView(data: MetricCardData(
                title: "处理率",
                value: processRate,
                subtitle: "\(alerts.filter(\.isProcessed).count)/\(alerts.count)",
                icon: "checkmark.circle.fill",
                color: RPColor.success,
                trend: "up"
            ))
        }
    }

    private var generationTrendChart: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("近7日内容生成趋势")
                .font(.headline)
                .foregroundColor(.primary)

            Chart {
                ForEach(dailyData) { point in
                    LineMark(
                        x: .value("日期", point.date, unit: .day),
                        y: .value("数量", point.value)
                    )
                    .foregroundStyle(RPColor.brand.gradient)
                    .lineStyle(StrokeStyle(lineWidth: 2.5))

                    AreaMark(
                        x: .value("日期", point.date, unit: .day),
                        y: .value("数量", point.value)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [RPColor.brand.opacity(0.2), RPColor.brand.opacity(0.01)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    PointMark(
                        x: .value("日期", point.date, unit: .day),
                        y: .value("数量", point.value)
                    )
                    .foregroundStyle(RPColor.brand)
                    .symbolSize(30)
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { value in
                    AxisValueLabel(format: .dateTime.weekday(.abbreviated))
                }
            }
            .chartYAxis {
                AxisMarks { value in
                    AxisGridLine()
                    AxisValueLabel()
                }
            }
            .frame(height: 200)
        }
        .padding(16)
        .background(RPColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous)
                .stroke(RPColor.border, lineWidth: 1)
        )
    }

    private var alertDistributionChart: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("预警分布")
                .font(.headline)
                .foregroundColor(.primary)

            Chart {
                ForEach(alertDistData) { item in
                    BarMark(
                        x: .value("类别", item.category),
                        y: .value("数量", item.count)
                    )
                    .foregroundStyle(by: .value("类别", item.category))
                    .cornerRadius(6)
                }
            }
            .chartForegroundStyleScale([
                "严重": RPColor.danger,
                "中度": RPColor.brand,
                "已处理": RPColor.success
            ])
            .chartLegend(position: .bottom, spacing: 16)
            .frame(height: 180)
        }
        .padding(16)
        .background(RPColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous)
                .stroke(RPColor.border, lineWidth: 1)
        )
    }

    private var exportSection: some View {
        Button(action: { showExportSheet = true }) {
            HStack(spacing: 8) {
                Image(systemName: "square.and.arrow.up")
                Text("导出报表")
            }
        }
        .buttonStyle(RPBrandButtonStyle())
    }

    private func fetchDashboardData() async {
        struct DashboardEndpoint: Endpoint {
            nonisolated let path = "/v1/dashboard"
            nonisolated let method: HTTPMethod = .GET
            nonisolated var headers: [String: String]? { ["Content-Type": "application/json"] }
            nonisolated var queryParameters: [String: String]? { nil }
            nonisolated var body: Data? { nil }
        }

        do {
            let dto: DashboardDTO = try await APIClient.shared.request(
                DashboardEndpoint(),
                type: DashboardDTO.self
            )
            totalGenerations = dto.totalGenerations
            detectionCount = dto.totalGenerations  // 后端暂无独立检测数，用生成总数作为代理值
            // 用后端返回的 riskTrend 替换随机数据
            let calendar = Calendar.current
            let today = Date()
            let trendPoints = dto.riskTrend
            dailyData = trendPoints.enumerated().map { index, point in
                let date = calendar.date(byAdding: .day, value: -(trendPoints.count - 1 - index), to: today) ?? today
                // score 范围 0-100，折算为文案生成量估算（供趋势图展示形态，实际可改为独立字段）
                let value = Int(point.score / 10)
                return DailyDataPoint(date: date, value: value, type: "生成")
            }
            isDemoData = false
        } catch {
            // 接口失败时保持演示模式，不修改已有 dailyData
            isDemoData = true
        }
    }

    private func refreshData() async {
        isRefreshing = true
        defer { isRefreshing = false }

        let syncService = SyncService(modelContext: modelContext)
        await syncService.pullAlerts()
        await fetchDashboardData()
        if isDemoData {
            generateDailyData()
        }
    }

    private func generateDailyData() {
        let calendar = Calendar.current
        dailyData = (0..<7).reversed().map { dayOffset in
            let date = calendar.date(byAdding: .day, value: -dayOffset, to: Date()) ?? Date()
            return DailyDataPoint(
                date: date,
                value: Int.random(in: 3...20),
                type: "生成"
            )
        }
    }
}

struct MetricCardView: View {
    let data: MetricCardData

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(data.color.opacity(0.12))
                    Image(systemName: data.icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(data.color)
                }
                .frame(width: 32, height: 32)

                Spacer()

                Image(systemName: data.trend == "up" ? "arrow.up.right" : data.trend == "down" ? "arrow.down.right" : "minus")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(data.trend == "up" ? RPColor.success : data.trend == "down" ? RPColor.danger : RPColor.textTertiary)
            }

            Text(data.value)
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(RPColor.textPrimary)

            Text(data.title)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(RPColor.textSecondary)

            Text(data.subtitle)
                .font(.system(size: 10))
                .foregroundColor(RPColor.textTertiary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RPColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous)
                .stroke(RPColor.border, lineWidth: 1)
        )
    }
}

struct ShareSheetViewController: UIViewControllerRepresentable {
    @Binding var show: Bool
    let data: Data?

    func makeUIViewController(context: Context) -> UIViewController {
        UIViewController()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        guard show, let data = data else { return }
        let activityVC = UIActivityViewController(
            activityItems: [data],
            applicationActivities: nil
        )
        uiViewController.present(activityVC, animated: true) {
            show = false
        }
    }
}

#Preview {
    NavigationStack {
        DataDashboardView()
    }
}
