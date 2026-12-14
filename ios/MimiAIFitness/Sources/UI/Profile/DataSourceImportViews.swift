import SwiftUI
import UniformTypeIdentifiers
import PhotosUI
#if canImport(Vision)
import Vision
#endif

struct UniversalFileImportSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    let targetSourceId: String
    let targetSourceName: String

    @State private var selectedFormat: ImportFileFormat = .csv
    @State private var rawText = ""
    @State private var preview: FileImportPreviewResult?
    @State private var showFileImporter = false
    @State private var statusMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("文件格式与来源") {
                    LabeledContent("目标来源", value: targetSourceName)
                    Picker("文件格式", selection: $selectedFormat) {
                        ForEach(ImportFileFormat.allCases) { fmt in
                            Text(fmt.rawValue).tag(fmt)
                        }
                    }
                    .pickerStyle(.segmented)

                    Button {
                        showFileImporter = true
                    } label: {
                        Label("从「文件」选择 \(selectedFormat.rawValue) 文件", systemImage: "folder.badge.plus")
                    }
                }

                Section("支持格式说明（或直接粘贴内容测试）") {
                    Text("• CSV：支持宽表（date, weight, body_fat, steps）或长表（metric, value, unit, date）\n• JSON：支持对象数组 [{\"metric\":\"weight\",\"value\":75.2,\"unit\":\"kg\",\"date\":\"2026-12-14\"}]\n• TXT：按行识别（如 \"体重: 75.2 kg\"）\n• 支持单位自动换算（lbs→kg、m→km、mg/dL→mmol/L）与重复检测")
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    TextEditor(text: $rawText)
                        .frame(minHeight: 100)
                        .font(.caption.monospaced())

                    Button("解析并预览（暂不入库）") {
                        preview = UniversalFileImportService.parseAndPreview(
                            text: rawText,
                            format: selectedFormat,
                            sourceId: targetSourceId,
                            sourceName: targetSourceName,
                            repository: appState.repository
                        )
                    }
                    .disabled(rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                if let p = preview {
                    Section("导入预览（新增 \(p.newRowCount) 条 · 重复 \(p.duplicateCount) 条 · 跳过 \(p.skippedLineCount) 行）") {
                        if p.rows.isEmpty {
                            Text("未识别到有效指标字段，请检查列名或格式。").font(.caption).foregroundStyle(.secondary)
                        } else {
                            ForEach(p.rows) { row in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(row.metricType.displayName): \(row.metricType.formatted(row.normalizedValue))")
                                            .font(.subheadline.bold())
                                        Text("原始: \(String(format: "%.2f", row.rawValue)) \(row.rawUnit) · \(row.measuredAt.formatted(date: .abbreviated, time: .shortened))")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if row.isDuplicate {
                                        Text("重复已拦截")
                                            .font(.caption2.bold())
                                            .foregroundStyle(MimiTheme.accentAmber)
                                    } else {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(MimiTheme.accentEmerald)
                                    }
                                }
                            }
                        }
                    }
                }

                if let statusMessage {
                    Section {
                        Text(statusMessage).font(.caption).foregroundStyle(MimiTheme.accentCyan)
                    }
                }
            }
            .navigationTitle("通用文件导入")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("关闭") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("确认导入") {
                        guard let p = preview else { return }
                        do {
                            let inserted = try UniversalFileImportService.commitPreview(p, deviceName: "\(targetSourceName) 文件导入", repository: appState.repository)
                            appState.reloadAll()
                            statusMessage = "导入完成，新增 \(inserted) 条记录！"
                            dismiss()
                        } catch {
                            statusMessage = "导入失败: \(error.localizedDescription)"
                        }
                    }
                    .disabled((preview?.newRowCount ?? 0) == 0)
                }
            }
            .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.commaSeparatedText, .json, .plainText, .text]) { result in
                if case .success(let url) = result {
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    if let content = try? String(contentsOf: url, encoding: .utf8) {
                        rawText = content
                        preview = UniversalFileImportService.parseAndPreview(
                            text: content,
                            format: selectedFormat,
                            sourceId: targetSourceId,
                            sourceName: targetSourceName,
                            repository: appState.repository
                        )
                    }
                }
            }
        }
    }
}

struct GeneralOCRImportSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var reportKind = "体脂秤报告"
    @State private var selectedItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var isRecognizing = false
    @State private var recognizedText = ""
    @State private var parsedRows: [FileImportPreviewRow] = []

    private let reportKinds = ["体脂秤报告", "体检报告", "健康检查报告", "食物营养标签", "运动报告"]

    var body: some View {
        NavigationStack {
            Form {
                Section("选择报告类型与图片来源") {
                    Picker("报告类型", selection: $reportKind) {
                        ForEach(reportKinds, id: \.self) { k in Text(k).tag(k) }
                    }
                    PhotosPicker(selection: $selectedItem, matching: .images) {
                        Label("从相册选择图片", systemImage: "photo.on.rectangle")
                    }
                    Button { showCamera = true } label: {
                        Label("使用相机拍摄", systemImage: "camera")
                    }
                }

                if isRecognizing {
                    Section {
                        HStack { ProgressView(); Text("正在使用 Apple Vision 本地识别...") }
                    }
                }

                if !recognizedText.isEmpty {
                    Section("识别文本与提取指标（需确认后入库）") {
                        Text(recognizedText).font(.caption2).foregroundStyle(.secondary)
                        ForEach(parsedRows) { row in
                            HStack {
                                Text(row.metricType.displayName)
                                Spacer()
                                Text(row.metricType.formatted(row.normalizedValue)).font(.subheadline.monospacedDigit())
                            }
                        }
                    }
                }
            }
            .navigationTitle("图片 OCR 识别")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("关闭") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("确认入库 (\(parsedRows.count))") {
                        let samples = parsedRows.map { row in
                            MetricSample(
                                metricType: row.metricType,
                                value: row.normalizedValue,
                                unit: row.normalizedUnit,
                                measuredAt: Date(),
                                sourceId: DataSourceID.visionOCR.rawValue,
                                sourceName: "图片 OCR (\(reportKind))",
                                deviceName: "Apple Vision OCR",
                                sourceRecordId: row.sourceRecordId,
                                importMethod: .ocr,
                                confidence: 0.88,
                                isManual: false,
                                isVerified: true
                            )
                        }
                        try? appState.repository.insertMetricSamples(samples)
                        appState.reloadAll()
                        dismiss()
                    }
                    .disabled(parsedRows.isEmpty)
                }
            }
            .onChange(of: selectedItem) { newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) {
                        await recognize(img)
                    }
                }
            }
            .sheet(isPresented: $showCamera) {
                ImagePickerView(sourceType: .camera) { img in
                    Task { await recognize(img) }
                }
            }
        }
    }

    private func recognize(_ image: UIImage) async {
        isRecognizing = true
        defer { isRecognizing = false }
        #if canImport(Vision)
        guard let cgImage = image.cgImage else { return }
        let lines: [String] = await withCheckedContinuation { continuation in
            let req = VNRecognizeTextRequest { request, _ in
                let obs = request.results as? [VNRecognizedTextObservation] ?? []
                continuation.resume(returning: obs.compactMap { $0.topCandidates(1).first?.string })
            }
            req.recognitionLanguages = ["zh-Hans", "en-US"]
            req.recognitionLevel = .accurate
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            DispatchQueue.global(qos: .userInitiated).async {
                try? handler.perform([req])
                if req.results == nil { continuation.resume(returning: []) }
            }
        }
        recognizedText = lines.joined(separator: "\n")
        let parsed = UniversalFileImportService.parseAndPreview(
            text: recognizedText,
            format: .txt,
            sourceId: DataSourceID.visionOCR.rawValue,
            sourceName: "图片 OCR",
            repository: appState.repository
        )
        parsedRows = parsed.rows
        #endif
    }
}
