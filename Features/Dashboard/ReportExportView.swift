import SwiftUI
import UniformTypeIdentifiers

struct ReportExportView: View {
    @Environment(\.dismiss) private var dismiss

    let onExport: (Data) -> Void

    @State private var isGenerating = false
    @State private var generatingType = ""
    @State private var exportProgress: Double = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                headerSection

                if isGenerating {
                    generatingState
                } else {
                    exportOptions
                }
            }
            .padding(24)
            .navigationTitle("导出报表")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") {
                        dismiss()
                    }
                    .foregroundColor(.orange)
                }
            }
        }
    }

    private var headerSection: some View {
        VStack(spacing: 8) {
            Image(systemName: "doc.text.fill")
                .font(.system(size: 40))
                .foregroundColor(.orange)

            Text("选择报表类型")
                .font(.title3)
                .fontWeight(.semibold)

            Text("系统将自动生成数据报表并提供分享")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var exportOptions: some View {
        VStack(spacing: 16) {
            Button(action: {
                generateReport(type: "周报")
            }) {
                HStack(spacing: 14) {
                    Image(systemName: "calendar.badge.clock")
                        .font(.system(size: 24))
                        .foregroundColor(.orange)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("生成周报")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.primary)
                        Text("近7天的数据汇总分析")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color(.systemGray6))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.orange.opacity(0.2), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            Button(action: {
                generateReport(type: "月报")
            }) {
                HStack(spacing: 14) {
                    Image(systemName: "calendar")
                        .font(.system(size: 24))
                        .foregroundColor(.blue)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("生成月报")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.primary)
                        Text("近30天的完整数据报告")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color(.systemGray6))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.blue.opacity(0.2), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }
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
                .progressViewStyle(LinearProgressViewStyle(tint: .orange))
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
                .foregroundColor(.orange)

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
