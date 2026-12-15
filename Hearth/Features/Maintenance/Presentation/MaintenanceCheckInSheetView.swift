import PhotosUI
import SwiftUI

/// 【职责说明】：维保完成打卡与历史记录补录模态流视图，支持交互式清单核对、实耗耗材、精确花费、耗时、现场照片及下轮日期实时预览。
/// 【设计模式】：复合表单视图模式 (Composite Form View) + 命令消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct MaintenanceCheckInSheetView: View {
    /// 打卡表单操作模式。
    public enum Mode: Sendable {
        /// 完成当前周期打卡并推进下次到期日。
        case checkIn
        /// 补录过往历史保养记录。
        case backfill
    }

    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let task: MaintenanceTaskEntity
    private let assetName: String
    private let mode: Mode
    private let viewModel: MaintenanceViewModel

    @State private var completedAt: Date
    @State private var checkedSteps: Set<Int>
    @State private var consumablesText: String
    @State private var costText: String = ""
    @State private var durationText: String
    @State private var noteText: String = ""
    @State private var photos: [AssetPhotoReference] = []
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var isImportingPhotos: Bool = false
    @State private var costError: String?
    @State private var durationError: String?
    @State private var isSubmitting: Bool = false

    /// 【业务意图】：构造完成打卡或历史补录抽屉。
    /// 【边界条件】：补录模式允许选择过往任意日期，默认预设为 1 周前。
    /// 【副作用说明】：提交时通过 `MaintenanceViewModel` 写入日志与任务更新。
    public init(
        task: MaintenanceTaskEntity,
        assetName: String,
        mode: Mode,
        viewModel: MaintenanceViewModel
    ) {
        self.task = task
        self.assetName = assetName
        self.mode = mode
        self.viewModel = viewModel

        let now = viewModel.container.clock.now()
        let defaultDate = (mode == .backfill)
            ? (Calendar(identifier: .gregorian).date(byAdding: .day, value: -7, to: now) ?? now)
            : now
        _completedAt = State(initialValue: defaultDate)
        _checkedSteps = State(initialValue: [])
        _consumablesText = State(initialValue: task.requiredToolsAndConsumables.joined(separator: "、"))
        _durationText = State(initialValue: "\(task.estimatedDurationMinutes)")
    }

    /// 【业务意图】：渲染核对清单、耗时/耗材/费用录入、照片凭证与下周期排期预览。
    /// 【边界条件】：实时校验金额与时长输入。
    /// 【副作用说明】：无直接写入副作用，提交时执行命令。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let predictedNextDue = viewModel.previewNextDueDate(for: task, completedAt: completedAt)

        VStack(spacing: 0) {
            BlueprintModalHeader(
                sheetCode: mode == .checkIn ? "CHK-DONE" : "CHK-BACK",
                title: mode == .checkIn ? "维保完成打卡" : "补录历史维保记录",
                subtitle: "\(assetName) · \(task.title)",
                primaryActionTitle: mode == .checkIn ? "确认打卡" : "确认补录",
                primaryAccessibilityID: "maintenanceCheckIn.submitButton",
                isPrimaryDisabled: isSubmitting,
                onDismiss: { dismiss() },
                onPrimaryAction: {
                    Task { @MainActor in
                        await submit()
                    }
                }
            )
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.md)
            .padding(.bottom, spacing.xs)

            ScrollView {
                VStack(alignment: .leading, spacing: spacing.md) {
                    if mode == .checkIn {
                        BlueprintBanner(
                            code: "NEXT-CYCLE",
                            title: "下轮计划自动推算预览",
                            message: "按 \(task.recurrenceRule.displayText) 推算，本次打卡后下轮到期日为 \(HouseholdSnapshotProjector.formatShortDate(predictedNextDue))。",
                            tone: .patina
                        )
                    }

                    if !task.checklistSteps.isEmpty {
                        BlueprintCard(
                            figureCode: "CHK-STEP",
                            title: "作业步骤核对",
                            badgeText: "\(checkedSteps.count)/\(task.checklistSteps.count)",
                            badgeTone: checkedSteps.count == task.checklistSteps.count ? .patina : .copper
                        ) {
                            VStack(spacing: spacing.xs) {
                                ForEach(0..<task.checklistSteps.count, id: \.self) { idx in
                                    let step = task.checklistSteps[idx]
                                    let isDone = checkedSteps.contains(idx)
                                    Button {
                                        sensory.emit(.buttonTap)
                                        if isDone {
                                            checkedSteps.remove(idx)
                                        } else {
                                            checkedSteps.insert(idx)
                                        }
                                    } label: {
                                        HStack(spacing: spacing.xs) {
                                            Image(systemName: isDone ? "checkmark.square.fill" : "square")
                                                .font(.system(size: 16, weight: .semibold))
                                                .foregroundStyle(isDone ? colors.patinaGreen : colors.mutedInk)
                                            Text("[\(idx + 1)] \(step)")
                                                .font(typo.bodyText)
                                                .foregroundStyle(isDone ? colors.mutedInk : colors.blueprintInk)
                                                .strikethrough(isDone)
                                                .multilineTextAlignment(.leading)
                                            Spacer()
                                        }
                                        .padding(.vertical, 6)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    BlueprintCard(figureCode: "LOG-DATA", title: "执行参数与费用记录") {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            HStack {
                                Text(mode == .checkIn ? "实际打卡日期" : "历史完成日期")
                                    .font(typo.bodyStrong)
                                    .foregroundStyle(colors.blueprintInk)
                                Spacer()
                                DatePicker(
                                    "执行日期",
                                    selection: $completedAt,
                                    in: ...viewModel.container.clock.now(),
                                    displayedComponents: [.date, .hourAndMinute]
                                )
                                .labelsHidden()
                                .tint(colors.hearthCopper)
                            }
                            .padding(.horizontal, spacing.sm)
                            .padding(.vertical, spacing.xs)
                            .background(
                                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                    .fill(colors.recessedSurface.opacity(0.65))
                            )

                            BlueprintTextField(
                                code: "MAT",
                                title: "实耗耗材 / 备件（可选）",
                                text: $consumablesText,
                                placeholder: "例如：原厂 PPC 滤芯 × 1、食品级硅脂",
                                accessibilityID: "maintenanceCheckIn.consumablesField"
                            )

                            BlueprintTextField(
                                code: "COST",
                                title: "本次费用（元，可选）",
                                text: $costText,
                                placeholder: "0 或 149.00",
                                unitLabel: "CNY",
                                errorMessage: costError,
                                keyboardType: .decimalPad,
                                accessibilityID: "maintenanceCheckIn.costField"
                            )

                            BlueprintTextField(
                                code: "MIN",
                                title: "实际花费工时（分钟，可选）",
                                text: $durationText,
                                placeholder: "\(task.estimatedDurationMinutes)",
                                unitLabel: "分钟",
                                errorMessage: durationError,
                                keyboardType: .numberPad
                            )

                            BlueprintTextEditor(
                                code: "NOTE",
                                title: "作业情况与检测数值备注（可选）",
                                text: $noteText,
                                placeholder: "记录例如冲洗后 TDS 值、异响情况或下次备件采购提醒..."
                            )
                        }
                    }

                    BlueprintCard(
                        figureCode: "PHOTO",
                        title: "现场作业凭证照片（可选）",
                        badgeText: "\(photos.count) 张",
                        badgeTone: photos.isEmpty ? .neutral : .patina
                    ) {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            HStack(spacing: spacing.xs) {
                                PhotosPicker(
                                    selection: $pickerItems,
                                    maxSelectionCount: 4,
                                    matching: .images
                                ) {
                                    HStack(spacing: 6) {
                                        Image(systemName: HearthSymbolCatalog.Action.photo)
                                            .font(.system(size: 13, weight: .semibold))
                                        Text(isImportingPhotos ? "导入中..." : "从相册选择照片")
                                            .font(.system(size: 13, weight: .semibold))
                                    }
                                    .foregroundStyle(colors.blueprintInk)
                                    .padding(.horizontal, spacing.sm)
                                    .frame(minHeight: 38)
                                    .background(colors.recessedSurface)
                                    .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                            .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                                    )
                                }
                                .onChange(of: pickerItems) { _, newItems in
                                    guard !newItems.isEmpty else { return }
                                    Task { @MainActor in
                                        await importPickerPhotos(newItems)
                                    }
                                }

                                TactileActionButton(
                                    code: "GEN",
                                    title: "生成蓝图凭证样图",
                                    systemImage: HearthSymbolCatalog.Action.spark,
                                    variant: .blueprintOutline,
                                    size: .compact
                                ) {
                                    Task { @MainActor in
                                        if let ref = await viewModel.generateDemoCheckInPhoto(title: task.title) {
                                            photos.append(ref)
                                        }
                                    }
                                }
                            }

                            if !photos.isEmpty {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: spacing.xs) {
                                        ForEach(photos) { photo in
                                            CheckInPhotoThumbnailTile(photo: photo, viewModel: viewModel) {
                                                photos.removeAll { $0.id == photo.id }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    TactileActionButton(
                        code: mode == .checkIn ? "DONE" : "SAVE",
                        title: mode == .checkIn ? "提交维保完成打卡" : "保存补录历史记录",
                        systemImage: HearthSymbolCatalog.Action.check,
                        variant: .primaryCopper,
                        size: .large,
                        isLoading: isSubmitting
                    ) {
                        Task { @MainActor in
                            await submit()
                        }
                    }
                }
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.sm)
                .padding(.bottom, spacing.xl)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func importPickerPhotos(_ items: [PhotosPickerItem]) async {
        isImportingPhotos = true
        defer {
            isImportingPhotos = false
            pickerItems.removeAll()
        }
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let ref = await viewModel.importPhoto(data: data, caption: "现场打卡记录") {
                photos.append(ref)
            }
        }
    }

    private func submit() async {
        costError = nil
        durationError = nil

        let parsedCost: MonetaryAmount?
        do {
            parsedCost = try MaintenanceValidator.parseCostAmount(from: costText)
        } catch let err as HearthError {
            costError = err.localizedDescription
            sensory.emit(.warning)
            return
        } catch {
            costError = error.localizedDescription
            return
        }

        let parsedDuration: Int?
        do {
            parsedDuration = try MaintenanceValidator.parseOptionalDurationMinutes(from: durationText)
        } catch let err as HearthError {
            durationError = err.localizedDescription
            sensory.emit(.warning)
            return
        } catch {
            durationError = error.localizedDescription
            return
        }

        isSubmitting = true
        defer { isSubmitting = false }

        let input = MaintenanceCheckInInput(
            completedAt: completedAt,
            cost: parsedCost,
            consumablesUsed: consumablesText,
            performerNote: noteText,
            photos: photos,
            durationMinutes: parsedDuration
        )

        let success: Bool
        if mode == .checkIn {
            success = await viewModel.completeTask(task, input: input)
        } else {
            success = await viewModel.backfillLog(for: task, input: input)
        }

        if success {
            dismiss()
        }
    }
}

/// 打卡表单内照片缩略图贴片（含删除钮）。
private struct CheckInPhotoThumbnailTile: View {
    @Environment(\.hearthTheme) private var theme
    let photo: AssetPhotoReference
    let viewModel: MaintenanceViewModel
    let onRemove: () -> Void
    @State private var imageData: Data?

    var body: some View {
        let colors = theme.makeColors()
        let spacing = theme.makeSpacing()

        ZStack(alignment: .topTrailing) {
            Group {
                if let imageData, let uiImage = UIImage(data: imageData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        colors.recessedSurface
                        ProgressView().tint(colors.hearthCopper)
                    }
                }
            }
            .frame(width: 84, height: 68)
            .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                    .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
            )

            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(colors.redPencilAlert)
                    .background(Circle().fill(colors.vellumSurface))
            }
            .buttonStyle(.plain)
            .offset(x: 4, y: -4)
        }
        .task(id: photo.id) {
            imageData = await viewModel.loadThumbnail(for: photo)
        }
    }
}
