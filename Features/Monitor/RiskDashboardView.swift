//
//  RiskDashboardView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  实时监控主视图。
//  展示当前预警的严重/中度/已处理统计数据，
//  以及按时间倒序排列的预警卡片列表，支持下拉刷新。
//

import SwiftUI
import SwiftData

// MARK: - RiskDashboardView

/// 实时风险监控视图，展示舆情预警的全局概览。
///
/// 页面结构：
/// - **顶部统计栏**：三个指标块分别显示严重、中度、已处理的预警数量
/// - **空状态**：当无预警时展示安全状态提示
/// - **预警列表**：`AlertCardView` 卡片列表，点击跳转 `AlertDetailView`
/// - **下拉刷新**：触发 `SyncService.pullAlerts()` 从服务端同步最新预警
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
        ZStack {
            RPColor.background.ignoresSafeArea()
            VStack(spacing: 0) {
                statsSection
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 16)

                if alerts.isEmpty {
                    emptyStateView
                } else {
                    alertListView
                }
            }
        }
        .navigationTitle("实时监控")
    }

    private var statsSection: some View {
        HStack(spacing: 12) {
            severityBlock(
                title: "严重",
                count: severeCount,
                color: RPColor.danger,
                icon: "exclamationmark.triangle.fill"
            )
            .frame(maxWidth: .infinity)

            severityBlock(
                title: "中度",
                count: moderateCount,
                color: RPColor.brand,
                icon: "exclamationmark.circle.fill"
            )
            .frame(maxWidth: .infinity)

            severityBlock(
                title: "已处理",
                count: alerts.filter(\.isProcessed).count,
                color: RPColor.success,
                icon: "checkmark.circle.fill"
            )
            .frame(maxWidth: .infinity)
        }
    }

    private func severityBlock(title: String, count: Int, color: Color, icon: String) -> some View {
        VStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(color.opacity(0.12))
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(color)
            }
            .frame(width: 32, height: 32)

            Text("\(count)")
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(RPColor.textPrimary)

            Text(title)
                .font(.system(size: 11))
                .foregroundColor(RPColor.textSecondary)
        }
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(RPColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: RPRadius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RPRadius.lg, style: .continuous)
                .stroke(RPColor.border, lineWidth: 1)
        )
    }

    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Spacer()

            ZStack {
                Circle()
                    .fill(RPColor.success.opacity(0.12))
                    .frame(width: 96, height: 96)
                Image(systemName: "shield.checkered")
                    .font(.system(size: 38))
                    .foregroundColor(RPColor.success)
            }

            VStack(spacing: 8) {
                Text("今日暂无风险，可安心摸鱼")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(RPColor.textPrimary)
                Text("系统将持续监控小红书上的用户反馈")
                    .font(.system(size: 13))
                    .foregroundColor(RPColor.textSecondary)
            }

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
        alert.severity == "严重" ? RPColor.danger : RPColor.brand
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
                            .foregroundColor(RPColor.success)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(RPColor.success.opacity(0.1))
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
        .background(RPColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous)
                .stroke(alert.isProcessed ? RPColor.border : severityColor.opacity(0.3), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.03), radius: 6, x: 0, y: 2)
    }
}

#Preview {
    NavigationStack {
        RiskDashboardView()
    }
}
