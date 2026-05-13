//
//  HelpCenterView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  帮助中心视图。
//  以手风琴列表形式展示常见问题与解答（FAQ），
//  覆盖产品管理、文案生成、违禁词检测、配图、预警和客服等主题。
//

import SwiftUI

// MARK: - HelpCenterView

/// 帮助中心 FAQ 视图，展示常见问题与解答。
///
/// 使用 `expandedSections` 集合管理各问答条目的展开/折叠状态，
/// 支持动画过渡。涵盖六大常见问题：
/// 1. 如何添加产品
/// 2. 如何生成文案
/// 3. 违禁词检测怎么用
/// 4. 配图生成失败怎么办
/// 5. 如何查看预警信息
/// 6. 如何联系客服
struct HelpCenterView: View {
    @State private var expandedSections: Set<UUID> = []

    private let faqItems: [FAQItem] = [
        FAQItem(
            question: "如何添加产品？",
            answer: """
            1. 打开「产品库」页面
            2. 点击右上角的「+」按钮
            3. 填写产品名称、品类、核心卖点等信息
            4. 点击「保存」即可完成添加

            添加完成后，你可以在产品列表中查看和管理所有产品。
            """
        ),
        FAQItem(
            question: "如何生成文案？",
            answer: """
            1. 在「创作」页面选择一个已添加的产品
            2. 选择想要的文案风格（种草文/测评文/好物分享）
            3. 点击「一键生成」按钮
            4. 等待AI自动生成文案内容
            5. 生成后可以编辑标题、正文和标签

            生成完成后还可以复制全部文案或生成配图。
            """
        ),
        FAQItem(
            question: "违禁词检测怎么用？",
            answer: """
            违禁词检测功能可以帮助你识别文案中的风险内容：

            1. 在「创作」页面生成文案后
            2. 点击「风险检测」按钮
            3. 系统会自动扫描文案中的违禁词和风险内容
            4. 检测结果会显示风险词汇及其分类
            5. 根据检测结果修改文案，确保内容安全合规
            """
        ),
        FAQItem(
            question: "配图生成失败怎么办？",
            answer: """
            如果配图生成失败，请尝试以下方法：

            1. 检查网络连接是否正常
            2. 确认产品名称和文案内容不为空
            3. 尝试更换文案风格重新生成
            4. 避免使用过于复杂或模糊的描述

            如果问题仍然存在，请联系客服获取帮助。
            """
        ),
        FAQItem(
            question: "如何查看预警信息？",
            answer: """
            预警信息功能帮助你及时了解重要动态：

            1. 打开「监控」页面即可查看所有预警
            2. 预警按严重程度分为：高、中、低三个等级
            3. 点击预警条目可查看详细信息
            4. 系统会实时更新最新的预警状态

            建议定期查看预警信息，以便及时应对潜在风险。
            """
        ),
        FAQItem(
            question: "如何联系客服？",
            answer: """
            你可以通过以下方式联系我们的客服团队：

            邮箱：support@redpulse.app
            在线客服：每天 9:00 - 21:00
            客服电话：400-888-0000

            我们会在24小时内回复你的问题。
            """
        )
    ]

    var body: some View {
        List {
            ForEach(faqItems) { item in
                FAQRow(
                    item: item,
                    isExpanded: expandedSections.contains(item.id)
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        if expandedSections.contains(item.id) {
                            expandedSections.remove(item.id)
                        } else {
                            expandedSections.insert(item.id)
                        }
                    }
                }
                .listRowBackground(RPColor.surface)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(RPColor.background)
        .navigationTitle("帮助中心")
        .navigationBarTitleDisplayMode(.large)
    }
}

private struct FAQItem: Identifiable {
    let id = UUID()
    let question: String
    let answer: String
}

private struct FAQRow: View {
    let item: FAQItem
    let isExpanded: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(item.question)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(RPColor.textPrimary)

                Spacer()

                Image(systemName: "chevron.down")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(isExpanded ? RPColor.brand : RPColor.textTertiary)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
            }

            if isExpanded {
                Text(item.answer)
                    .font(.system(size: 13))
                    .foregroundColor(RPColor.textSecondary)
                    .lineSpacing(4)
                    .padding(.top, 4)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.vertical, 6)
    }
}

#Preview {
    NavigationStack {
        HelpCenterView()
    }
}
