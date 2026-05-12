import SwiftUI
import SwiftData

struct RiskDashboardView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \AlertCacheModel.timestamp, order: .reverse)
    private var alerts: [AlertCacheModel]

    @State private var isRefreshing = false

    private var severeCount: Int {
        alerts.filter { $0.severity == "严重" && !$0.isProcessed }.count
    }

    private var moderateCount: Int {
        alerts.filter { $0.severity == "中度" && !$0.isProcessed }.count
    }

    var body: some View {
        VStack(spacing: 0) {
            statsSection
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

            if alerts.isEmpty {
                emptyStateView
            } else {
                alertListView
            }
        }
        .navigationTitle("实时监控")
    }

    private var statsSection: some View {
        HStack(spacing: 12) {
            severityBlock(
                title: "严重",
                count: severeCount,
                color: .red,
                icon: "exclamationmark.triangle.fill"
            )
            .frame(maxWidth: .infinity)

            severityBlock(
                title: "中度",
                count: moderateCount,
                color: .orange,
                icon: "exclamationmark.circle.fill"
            )
            .frame(maxWidth: .infinity)

            severityBlock(
                title: "已处理",
                count: alerts.filter(\.isProcessed).count,
                color: .green,
                icon: "checkmark.circle.fill"
            )
            .frame(maxWidth: .infinity)
        }
    }

    private func severityBlock(title: String, count: Int, color: Color, icon: String) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 12))
                Text(title)
                    .font(.caption)
                    .fontWeight(.medium)
            }
            .foregroundColor(color)

            Text("\(count)")
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(color)
        }
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(color.opacity(0.08))
        )
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: "shield.checkered")
                .font(.system(size: 64))
                .foregroundColor(.green.opacity(0.7))

            Text("今日暂无风险，可安心摸鱼")
                .font(.headline)
                .foregroundColor(.secondary)

            Text("系统将持续监控小红书上的用户反馈")
                .font(.subheadline)
                .foregroundColor(.secondary.opacity(0.7))

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var alertListView: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(alerts) { alert in
                    NavigationLink(destination: AlertDetailView(alert: alert)) {
                        AlertCardView(alert: alert)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .refreshable {
            await refreshAlerts()
        }
    }

    private func refreshAlerts() async {
        isRefreshing = true
        defer { isRefreshing = false }

        let syncService = SyncService(modelContext: modelContext)
        await syncService.pullAlerts()
    }
}

struct AlertCardView: View {
    let alert: AlertCacheModel

    private var severityColor: Color {
        alert.severity == "严重" ? .red : .orange
    }

    private var severityIcon: String {
        alert.severity == "严重" ? "exclamationmark.triangle.fill" : "exclamationmark.circle.fill"
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: severityIcon)
                .font(.system(size: 20))
                .foregroundColor(severityColor)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(alert.productName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)

                    Spacer()

                    if !alert.isProcessed {
                        Text("未处理")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(severityColor)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(severityColor.opacity(0.1))
                            .clipShape(Capsule())
                    } else {
                        Text("已处理")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.green)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.green.opacity(0.1))
                            .clipShape(Capsule())
                    }
                }

                Text(alert.comment)
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
                    .lineLimit(2)

                HStack(spacing: 8) {
                    Image(systemName: "clock")
                        .font(.system(size: 10))
                    Text(alert.timestamp, format: .dateTime.month().day().hour().minute())
                        .font(.system(size: 11))
                }
                .foregroundColor(.secondary.opacity(0.7))
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(.systemGray6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(severityColor.opacity(0.15), lineWidth: alert.isProcessed ? 0 : 1)
        )
    }
}

#Preview {
    NavigationStack {
        RiskDashboardView()
    }
}
