import SwiftUI
import SwiftData

struct DraftListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \DraftModel.createdAt, order: .reverse) private var drafts: [DraftModel]
    @State private var searchText = ""
    @State private var showDeleteAlert = false
    @State private var draftToDelete: DraftModel?
    
    var filteredDrafts: [DraftModel] {
        if searchText.isEmpty {
            return drafts
        }
        return drafts.filter { $0.title.localizedCaseInsensitiveContains(searchText) || $0.body.localizedCaseInsensitiveContains(searchText) }
    }
    
    var body: some View {
        NavigationStack {
            Group {
                if filteredDrafts.isEmpty {
                    emptyStateView
                } else {
                    draftList
                }
            }
            .navigationTitle("草稿箱")
            .searchable(text: $searchText, prompt: "搜索草稿")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Text("共\(filteredDrafts.count)条")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .alert("确认删除", isPresented: $showDeleteAlert) {
                Button("取消", role: .cancel) { }
                Button("删除", role: .destructive) {
                    if let draft = draftToDelete {
                        deleteDraft(draft)
                    }
                }
            } message: {
                Text("删除后无法恢复，确定删除此草稿吗？")
            }
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            ZStack {
                Circle()
                    .fill(RPColor.brandTintBg)
                    .frame(width: 96, height: 96)
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.system(size: 36))
                    .foregroundColor(RPColor.brand)
            }

            if searchText.isEmpty {
                VStack(spacing: 8) {
                    Text("还没有草稿")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(RPColor.textPrimary)
                    Text("生成的内容会自动保存在这里")
                        .font(.system(size: 13))
                        .foregroundColor(RPColor.textSecondary)
                }
            } else {
                Text("没有找到匹配的草稿")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(RPColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RPColor.background)
    }

    private var draftList: some View {
        List {
            ForEach(filteredDrafts) { draft in
                NavigationLink {
                    ContentGeneratorView(existingDraft: draft)
                } label: {
                    DraftRowView(draft: draft)
                }
                .listRowBackground(RPColor.surface)
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button(role: .destructive) {
                        draftToDelete = draft
                        showDeleteAlert = true
                    } label: {
                        Label("删除", systemImage: "trash")
                    }
                    .tint(RPColor.danger)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(RPColor.background)
    }
    
    private func deleteDraft(_ draft: DraftModel) {
        modelContext.delete(draft)
        try? modelContext.save()
    }
}

struct DraftRowView: View {
    let draft: DraftModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !draft.title.isEmpty {
                Text(draft.title)
                    .font(.headline)
                    .lineLimit(1)
            } else {
                Text("无标题")
                    .font(.headline)
                    .foregroundColor(.secondary)
            }
            
            if !draft.body.isEmpty {
                Text(draft.body)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
            
            HStack(spacing: 8) {
                Text(draft.createdAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                RPBadge(text: draft.productName.isEmpty ? "未知产品" : draft.productName, kind: .pink)
                
                if draft.isUploaded {
                    Image(systemName: "checkmark.icloud")
                        .font(.caption)
                        .foregroundColor(RPColor.success)
                } else {
                    Image(systemName: "icloud.slash")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
