import SwiftUI
import SwiftData
import Charts
import UIKit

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

    private var totalGenerations: Int {
        128
    }

    private var detectionCount: Int {
        256
    }

    private var isDemoData: Bool {
        true
    }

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
        .navigationTitle("数据看板")
        .refreshable {
            await refreshData()
        }
        .onAppear {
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
        HStack(spacing: 6) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 12))
            Text("当前展示为演示数据，实际数据将在接入后端后更新")
                .font(.caption)
        }
        .foregroundColor(.orange)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var metricGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 12) {
            MetricCardView(data: MetricCardData(
                title: "本月生成数",
                value: "\(totalGenerations)",
                subtitle: "较上月 +12%",
                icon: "doc.text.fill",
                color: .orange,
                trend: "up"
            ))

            MetricCardView(data: MetricCardData(
                title: "检测数",
                value: "\(detectionCount)",
                subtitle: "内容安全扫描",
                icon: "magnifyingglass.circle.fill",
                color: .blue,
                trend: "neutral"
            ))

            MetricCardView(data: MetricCardData(
                title: "预警数",
                value: "\(alertCount)",
                subtitle: "待处理 \(alerts.filter { !$0.isProcessed }.count) 条",
                icon: "exclamationmark.bubble.fill",
                color: .red,
                trend: alertCount > 0 ? "up" : "down"
            ))

            MetricCardView(data: MetricCardData(
                title: "处理率",
                value: processRate,
                subtitle: "\(alerts.filter(\.isProcessed).count)/\(alerts.count)",
                icon: "checkmark.circle.fill",
                color: .green,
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
                    .foregroundStyle(Color.orange.gradient)
                    .lineStyle(StrokeStyle(lineWidth: 2.5))

                    AreaMark(
                        x: .value("日期", point.date, unit: .day),
                        y: .value("数量", point.value)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.orange.opacity(0.2), Color.orange.opacity(0.01)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    PointMark(
                        x: .value("日期", point.date, unit: .day),
                        y: .value("数量", point.value)
                    )
                    .foregroundStyle(.orange)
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
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(.systemGray6))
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
                "严重": Color.red,
                "中度": Color.orange,
                "已处理": Color.green
            ])
            .chartLegend(position: .bottom, spacing: 16)
            .frame(height: 180)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(.systemGray6))
        )
    }

    private var exportSection: some View {
        VStack(spacing: 12) {
            Divider()

            Button(action: {
                showExportSheet = true
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 15))
                    Text("导出报表")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.orange)
                )
            }
            .buttonStyle(.plain)
        }
    }

    private func refreshData() async {
        isRefreshing = true
        defer { isRefreshing = false }

        let syncService = SyncService(modelContext: modelContext)
        await syncService.pullAlerts()
        generateDailyData()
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
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: data.icon)
                    .font(.system(size: 16))
                    .foregroundColor(data.color)

                Spacer()

                Image(systemName: data.trend == "up" ? "arrow.up.right" : data.trend == "down" ? "arrow.down.right" : "minus")
                    .font(.system(size: 10))
                    .foregroundColor(data.trend == "up" ? .green : data.trend == "down" ? .red : .secondary)
            }

            Text(data.value)
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(.primary)

            Text(data.title)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.secondary)

            Text(data.subtitle)
                .font(.system(size: 10))
                .foregroundColor(.secondary.opacity(0.7))
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(.systemGray6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(data.color.opacity(0.15), lineWidth: 1)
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
