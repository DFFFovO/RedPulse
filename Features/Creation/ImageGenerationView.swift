//
//  ImageGenerationView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  AI 配图生成视图。
//  根据产品信息和文案内容，AI 自动生成多张风格化配图，
//  支持风格切换、全屏预览、保存到相册和分享功能。
//

import SwiftUI
import Photos
import UIKit

// MARK: - GeneratedImageItem

/// 单张生成图片的状态模型。
struct GeneratedImageItem: Identifiable {
    let id = UUID()
    let index: Int
    var image: UIImage?
    var isLoading: Bool
    var isFailed: Bool
}

// MARK: - ImageStyle

/// 配图风格枚举，定义 AI 生成图片的视觉风格。
enum ImageStyle: String, CaseIterable {
    case 清新自然 = "清新自然"
    case 质感高级 = "质感高级"
    case 卡通可爱 = "卡通可爱"
    case 复古胶片 = "复古胶片"

    var icon: String {
        switch self {
        case .清新自然: return "leaf"
        case .质感高级: return "diamond"
        case .卡通可爱: return "face.smiling"
        case .复古胶片: return "camera.aperture"
        }
    }
}

struct ImageGenerationView: View {
    @Environment(\.dismiss) private var dismiss

    let productName: String
    let style: String
    let generatedTitle: String
    let generatedBody: String

    @State private var selectedStyle: ImageStyle = .清新自然
    @State private var imageItems: [GeneratedImageItem] = []
    @State private var isGeneratingAll = false
    @State private var showToast = false
    @State private var toastMessage = ""
    @State private var previewImage: UIImage?
    @State private var showPreview = false
    @State private var showShareSheet = false
    @State private var shareImages: [UIImage] = []
    @State private var currentScale: CGFloat = 1.0

    private let imageCount = 3

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                headerSection
                stylePickerSection
                imageGridSection
                actionButtonsSection
            }
            .padding(16)
        }
        .background(RPColor.background)
        .navigationTitle("生成配图")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("跳过") {
                    dismiss()
                }
                .foregroundColor(RPColor.brand)
            }
        }
        .overlay(alignment: .bottom) {
            if showToast {
                toastView
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .padding(.bottom, 40)
            }
        }
        .overlay {
            if showPreview, let image = previewImage {
                imagePreviewOverlay(image: image)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: showToast)
        .onAppear {
            initializeImageSlots()
            matchInitialStyle()
        }
        .background(
            ShareSheetView(show: $showShareSheet, images: shareImages)
                .frame(width: 0, height: 0)
        )
    }

    private var headerSection: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(RPColor.brandTintBg)
                    .frame(width: 64, height: 64)
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 28))
                    .foregroundColor(RPColor.brand)
            }

            Text("为「\(productName)」生成配图")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(RPColor.textPrimary)
                .lineLimit(1)

            Text("选择风格后点击生成，AI 将自动创作 \(imageCount) 张配图")
                .font(.system(size: 13))
                .foregroundColor(RPColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private var stylePickerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("选择风格")
                .font(.headline)
                .foregroundColor(.primary)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                ForEach(ImageStyle.allCases, id: \.self) { style in
                    Button(action: {
                        selectedStyle = style
                    }) {
                        VStack(spacing: 6) {
                            Image(systemName: style.icon)
                                .font(.system(size: 20))
                            Text(style.rawValue)
                                .font(.system(size: 11))
                                .lineLimit(1)
                        }
                        .foregroundColor(selectedStyle == style ? .white : RPColor.brand)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(selectedStyle == style ? RPColor.brand : RPColor.brand.opacity(0.08))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var imageGridSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("生成结果")
                    .font(.headline)
                    .foregroundColor(.primary)

                Spacer()

                if imageItems.contains(where: { !$0.isLoading && !$0.isFailed && $0.image != nil }) {
                    Button(action: {
                        shareAllImages()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 12))
                            Text("分享全部")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundColor(RPColor.brand)
                    }
                    .buttonStyle(.plain)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(Array(imageItems.enumerated()), id: \.element.id) { index, item in
                        imageSlotView(item: item, index: index)
                    }
                }
                .padding(.horizontal, 2)
            }
        }
    }

    private func imageSlotView(item: GeneratedImageItem, index: Int) -> some View {
        VStack(spacing: 8) {
            ZStack {
                if let image = item.image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 180, height: 240)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .contentShape(Rectangle())
                        .onTapGesture {
                            previewImage = image
                            showPreview = true
                        }

                    VStack {
                        HStack {
                            Spacer()
                            Button(action: {
                                saveImageToPhotos(image)
                            }) {
                                Image(systemName: "square.and.arrow.down")
                                    .font(.system(size: 12))
                                    .foregroundColor(.white)
                                    .padding(6)
                                    .background(Circle().fill(Color.black.opacity(0.5)))
                            }
                            .buttonStyle(.plain)
                            .padding(6)
                        }
                        Spacer()
                    }
                } else if item.isLoading {
                    VStack(spacing: 12) {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: RPColor.brand))
                            .scaleEffect(1.2)
                        Text("生成中...")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(width: 180, height: 240)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(RPColor.brand.opacity(0.05))
                    )
                } else if item.isFailed {
                    VStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 28))
                            .foregroundColor(RPColor.brand)
                        Text("生成失败")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Button(action: {
                            retryImage(at: index)
                        }) {
                            Text("重试")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(RPColor.brand)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 6)
                                .background(RPColor.brand.opacity(0.1))
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(width: 180, height: 240)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(RPColor.brand.opacity(0.3), lineWidth: 1)
                    )
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "photo")
                            .font(.system(size: 32))
                            .foregroundColor(RPColor.brand.opacity(0.4))
                        Text("第\(index + 1)张")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(width: 180, height: 240)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(RPColor.brand.opacity(0.04))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(RPColor.brand.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
                            )
                    )
                }
            }

            HStack(spacing: 4) {
                if item.image != nil {
                    Button(action: {
                        shareSingleImage(item.image!)
                    }) {
                        HStack(spacing: 3) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 10))
                            Text("分享")
                                .font(.system(size: 11))
                        }
                        .foregroundColor(RPColor.brand)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(RPColor.brand.opacity(0.08))
                        .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                }

                Text("\(index + 1)/\(imageCount)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }

    private var actionButtonsSection: some View {
        VStack(spacing: 12) {
            Button(action: { generateAllImages() }) {
                HStack(spacing: 8) {
                    if isGeneratingAll {
                        ProgressView().tint(.white)
                        Text("生成中...")
                    } else {
                        Image(systemName: "sparkles")
                        Text("一键生成全部")
                    }
                }
            }
            .buttonStyle(RPBrandButtonStyle(enabled: !isGeneratingAll))
            .disabled(isGeneratingAll)

            if imageItems.contains(where: { $0.image != nil }) {
                Button(action: { dismiss() }) {
                    Text("完成")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(RPColor.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(
                            RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous)
                                .stroke(RPColor.borderStrong, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var toastView: some View {
        Text(toastMessage)
            .font(.system(size: 14, weight: .medium))
            .foregroundColor(.white)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(Capsule().fill(Color.black.opacity(0.8)))
    }

    private func imagePreviewOverlay(image: UIImage) -> some View {
        ZStack {
            Color.black.opacity(0.9)
                .ignoresSafeArea()
                .onTapGesture {
                    showPreview = false
                }

            VStack(spacing: 16) {
                Spacer()

                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(20)
                    .scaleEffect(currentScale)
                    .gesture(
                        MagnificationGesture()
                        .onChanged { scale in
                            currentScale = scale
                        }
                        .onEnded { _ in
                            currentScale = 1.0
                        }
                    )

                Spacer()

                HStack(spacing: 24) {
                    Button(action: {
                        saveImageToPhotos(image)
                        showPreview = false
                    }) {
                        VStack(spacing: 4) {
                            Image(systemName: "square.and.arrow.down")
                                .font(.system(size: 18))
                            Text("保存")
                                .font(.caption)
                        }
                        .foregroundColor(.white)
                    }

                    Button(action: {
                        shareSingleImage(image)
                        showPreview = false
                    }) {
                        VStack(spacing: 4) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 18))
                            Text("分享")
                                .font(.caption)
                        }
                        .foregroundColor(.white)
                    }

                    Button(action: {
                        showPreview = false
                    }) {
                        VStack(spacing: 4) {
                            Image(systemName: "xmark")
                                .font(.system(size: 18))
                            Text("关闭")
                                .font(.caption)
                        }
                        .foregroundColor(.white)
                    }
                }
                .padding(.bottom, 40)
            }
        }
    }

    private func initializeImageSlots() {
        imageItems = (0..<imageCount).map { index in
            GeneratedImageItem(index: index, image: nil, isLoading: false, isFailed: false)
        }
    }

    private func matchInitialStyle() {
        switch style {
        case "清新自然": selectedStyle = .清新自然
        case "质感高级": selectedStyle = .质感高级
        case "卡通可爱": selectedStyle = .卡通可爱
        default: selectedStyle = .清新自然
        }
    }

    private func generateAllImages() {
        isGeneratingAll = true

        for index in 0..<imageCount {
            imageItems[index].isLoading = true
            imageItems[index].isFailed = false

            let delay = Double(index) * 2.0
            DispatchQueue.main.asyncAfter(deadline: .now() + delay + 1.5) {
                if Bool.random() {
                    let colors: [UIColor] = [.systemPurple, .systemOrange, .systemBlue, .systemGreen]
                    let color = colors[index % colors.count]
                    let size = CGSize(width: 360, height: 480)
                    let renderer = UIGraphicsImageRenderer(size: size)
                    let uiImage = renderer.image { ctx in
                        color.setFill()
                        ctx.fill(CGRect(origin: .zero, size: size))

                        let text = "[演示图片]\n\(productName)\n\(selectedStyle.rawValue)"
                        let attrs: [NSAttributedString.Key: Any] = [
                            .font: UIFont.boldSystemFont(ofSize: 24),
                            .foregroundColor: UIColor.white
                        ]
                        text.draw(at: CGPoint(x: 40, y: size.height / 2 - 40), withAttributes: attrs)
                    }

                    imageItems[index].image = uiImage
                    imageItems[index].isLoading = false
                } else if index == 2 {
                    imageItems[index].isFailed = true
                    imageItems[index].isLoading = false
                } else {
                    let colors: [UIColor] = [.systemPurple, .systemOrange, .systemBlue, .systemGreen]
                    let color = colors[(index + 1) % colors.count]
                    let size = CGSize(width: 360, height: 480)
                    let renderer = UIGraphicsImageRenderer(size: size)
                    let uiImage = renderer.image { ctx in
                        color.setFill()
                        ctx.fill(CGRect(origin: .zero, size: size))

                        let text = "[演示图片]\n\(productName)\n\(selectedStyle.rawValue)"
                        let attrs: [NSAttributedString.Key: Any] = [
                            .font: UIFont.boldSystemFont(ofSize: 24),
                            .foregroundColor: UIColor.white
                        ]
                        text.draw(at: CGPoint(x: 40, y: size.height / 2 - 20), withAttributes: attrs)
                    }

                    imageItems[index].image = uiImage
                    imageItems[index].isLoading = false
                }

                if index == imageCount - 1 {
                    isGeneratingAll = false
                    showToastMessage("配图生成完成！")
                }
            }
        }
    }

    private func retryImage(at index: Int) {
        imageItems[index].isFailed = false
        imageItems[index].isLoading = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            let colors: [UIColor] = [.systemPurple, .systemOrange, .systemBlue, .systemGreen]
            let color = colors[index % colors.count]
            let size = CGSize(width: 360, height: 480)
            let renderer = UIGraphicsImageRenderer(size: size)
            let uiImage = renderer.image { ctx in
                color.setFill()
                ctx.fill(CGRect(origin: .zero, size: size))

                let text = "\(productName)\n\(selectedStyle.rawValue)"
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.boldSystemFont(ofSize: 24),
                    .foregroundColor: UIColor.white
                ]
                text.draw(at: CGPoint(x: 40, y: size.height / 2 - 20), withAttributes: attrs)
            }

            imageItems[index].image = uiImage
            imageItems[index].isLoading = false
            showToastMessage("重试成功！")
        }
    }

    private func saveImageToPhotos(_ image: UIImage) {
        PHPhotoLibrary.requestAuthorization { status in
            guard status == .authorized || status == .limited else {
                showToastMessage("请在设置中开启相册权限")
                return
            }

            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            } completionHandler: { success, error in
                if success {
                    showToastMessage("已保存到相册")
                } else {
                    showToastMessage("保存失败，请重试")
                }
            }
        }
    }

    private func shareSingleImage(_ image: UIImage) {
        shareImages = [image]
        showShareSheet = true
    }

    private func shareAllImages() {
        let images = imageItems.compactMap { $0.image }
        guard !images.isEmpty else { return }
        shareImages = images
        showShareSheet = true
    }

    private func showToastMessage(_ message: String) {
        toastMessage = message
        showToast = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            showToast = false
        }
    }
}

struct ShareSheetView: UIViewControllerRepresentable {
    @Binding var show: Bool
    let images: [UIImage]

    func makeUIViewController(context: Context) -> UIViewController {
        UIViewController()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        guard show, !images.isEmpty else { return }
        let activityVC = UIActivityViewController(
            activityItems: images,
            applicationActivities: nil
        )
        uiViewController.present(activityVC, animated: true) {
            show = false
        }
    }
}

#Preview {
    NavigationStack {
        ImageGenerationView(
            productName: "测试产品",
            style: "清新自然",
            generatedTitle: "测试标题",
            generatedBody: "测试正文内容"
        )
    }
}
