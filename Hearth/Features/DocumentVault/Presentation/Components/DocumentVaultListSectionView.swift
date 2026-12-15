import SwiftUI

/// 【职责说明】：文档金库列表浏览工作区片段，提供分级容量统计、孤儿文件清理、到期通知授权条、全文关键字检索、类型/资产/标签/临期筛选、时间线分组及空态归档引导。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 外观消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct DocumentVaultListSectionView: View {
    @Environment(\.hearthTheme) private var theme

    private let viewModel: DocumentVaultViewModel
    private let onSelectDocument: (UUID) -> Void
    private let onArchiveNew: () -> Void

    /// 【业务意图】：构造文档金库浏览列表片段。
    /// 【边界条件】：所有交互动作通过回调透传给宿主。
    /// 【副作用说明】：无直接持久化写入副作用。
    public init(
        viewModel: DocumentVaultViewModel,
        onSelectDocument: @escaping (UUID) -> Void,
        onArchiveNew: @escaping () -> Void
    ) {
        self.viewModel = viewModel
        self.onSelectDocument = onSelectDocument
        self.onArchiveNew = onArchiveNew
    }

    /// 【业务意图】：渲染金库容量仪表、到期通知提示条、多维检索筛选栏与分组（含时间线）列表。
    /// 【边界条件】：无文档或无匹配结果时显示清晰蓝图空态并支持一键清空筛选或新建归档。
    /// 【副作用说明】：点击清理孤儿文件触发沙盒扫描释放未引用空间。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let metrics = viewModel.vaultMetrics
        let sections = viewModel.groupedSections
        let diskBytes = viewModel.storageStats?.totalBytes ?? metrics.totalBytes
        let formattedSize = ByteCountFormatter.string(fromByteCount: diskBytes, countStyle: .file)

        VStack(alignment: .leading, spacing: spacing.md) {
            if viewModel.isLoading && viewModel.documents.isEmpty {
                BlueprintSkeletonList(cardCount: 3)
            } else {
                // 卡 1：金库容量统计、分级占用与孤儿文件清理
                BlueprintCard(
                    figureCode: "VAULT-01",
                    title: "家庭加密文档金库",
                    badgeText: metrics.totalCount == 0 ? "EMPTY" : "\(metrics.totalCount) FILES",
                    badgeTone: metrics.totalCount == 0 ? .neutral : .patina
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        HStack(spacing: spacing.xs) {
                            MetricReadout(
                                code: "DOCS",
                                label: "归档原件 / 总页数",
                                value: String(format: "%02d", metrics.totalCount),
                                unit: "\(metrics.totalPageCount)P · PDF \(metrics.pdfCount)",
                                accentCopper: true,
                                footnote: metrics.expiringCount + metrics.expiredCount > 0
                                    ? "临期 \(metrics.expiringCount) · 已过期 \(metrics.expiredCount)"
                                    : "维保联动 \(metrics.linkedMaintenanceDocCount) 份"
                            )
                            MetricReadout(
                                code: "STORAGE",
                                label: "沙盒实际占用容量",
                                value: diskBytes == 0 ? "0 KB" : formattedSize,
                                footnote: storageBreakdownFootnote()
                            )
                        }

                        if (metrics.expiringCount + metrics.expiredCount > 0)
                            && !viewModel.notificationAuthStatus.canDeliverNotifications {
                            BlueprintBanner(
                                code: "NTF-DOC",
                                title: "文档到期提醒尚未开启系统通知",
                                message: "当前有 \(metrics.expiringCount + metrics.expiredCount) 份带到期日档案，点击开启可在到期前准时提醒。",
                                tone: .brass,
                                actionTitle: "立即开启"
                            ) {
                                Task { @MainActor in
                                    await viewModel.requestNotificationPermission()
                                }
                            }
                        }

                        HStack(spacing: spacing.xs) {
                            TactileActionButton(
                                code: "ARCH+",
                                title: "采集 / 建档新文档",
                                systemImage: "doc.badge.plus",
                                variant: .primaryCopper,
                                size: .compact
                            ) {
                                onArchiveNew()
                            }
                            .accessibilityIdentifier("documentVault.inlineAddButton")

                            TactileActionButton(
                                code: "GC",
                                title: "清理孤儿文件",
                                systemImage: "sparkles",
                                variant: .blueprintOutline,
                                size: .compact
                            ) {
                                Task { @MainActor in
                                    await viewModel.cleanupOrphanFiles()
                                }
                            }
                            .frame(width: 146)
                            .accessibilityIdentifier("documentVault.cleanupOrphansButton")
                        }
                    }
                }

                if viewModel.documents.isEmpty {
                    BlueprintEmptyStateView(
                        figureCode: "DOC-00",
                        systemImage: "archivebox",
                        title: "文档金库暂无归档凭证",
                        message: "将设备的电子发票、PDF 说明书、家庭保单、装修图纸与维保工单集中归档到私有加密沙盒，支持多页扫描与到期提醒。",
                        primaryActionTitle: "立即归档第一份文档",
                        primaryActionCode: "ADD",
                        primaryActionSymbol: "doc.badge.plus",
                        onPrimaryAction: {
                            onArchiveNew()
                        },
                        secondaryActionTitle: "装载家庭示例数据",
                        onSecondaryAction: {
                            Task { @MainActor in
                                await viewModel.loadSampleData()
                            }
                        }
                    )
                } else {
                    // 卡 2：检索、分类、资产、标签与临期筛选控制栏
                    filterAndGroupingCard(colors: colors, typo: typo, spacing: spacing)

                    let groupingBinding = Binding<DocumentBrowseGrouping>(
                        get: { viewModel.browseGrouping },
                        set: { viewModel.browseGrouping = $0 }
                    )

                    BlueprintSegmentedControl(
                        options: DocumentBrowseGrouping.allCases.map {
                            BlueprintSegmentOption(value: $0, title: $0.title)
                        },
                        selection: groupingBinding
                    )

                    if sections.isEmpty {
                        BlueprintEmptyStateView(
                            figureCode: "DOC-HIT-0",
                            systemImage: "doc.text.magnifyingglass",
                            title: "没有符合条件的归档文档",
                            message: "尝试清空检索关键词或重置文档分类、标签与临期筛选条件。",
                            primaryActionTitle: "重置筛选条件",
                            primaryActionCode: "RST",
                            primaryActionSymbol: HearthSymbolCatalog.Action.refresh
                        ) {
                            viewModel.criteria = DocumentFilterCriteria()
                        }
                    } else {
                        ForEach(sections) { section in
                            BlueprintCard(
                                figureCode: section.code,
                                title: section.title,
                                subtitle: section.subtitle,
                                badgeText: "\(section.documents.count) 份",
                                badgeTone: .patina
                            ) {
                                VStack(spacing: 0) {
                                    ForEach(Array(section.documents.enumerated()), id: \.element.id) { idx, doc in
                                        documentCell(doc: doc, isLast: idx == section.documents.count - 1)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func documentCell(doc: DocumentRecordEntity, isLast: Bool) -> some View {
        let assetLabel = viewModel.assetName(for: doc.linkedAssetID)
        let sizeLabel = doc.isManualMetadataOnly
            ? "纯建档"
            : ByteCountFormatter.string(fromByteCount: doc.fileSizeBytes, countStyle: .file)
        let dateLabel = HouseholdSnapshotProjector.formatShortDate(doc.issueDate)
        let tagSnippet = doc.tags.isEmpty ? "" : " · #\(doc.tags.prefix(2).joined(separator: " #"))"
        let expBadge = expirationBadge(for: doc)

        BlueprintListCell(
            systemImage: HearthSymbolCatalog.symbol(for: doc.documentType),
            title: doc.title,
            subtitle: "\(doc.effectiveCategoryName) · \(assetLabel) · \(dateLabel)\(tagSnippet)",
            trailingValue: sizeLabel,
            badgeText: expBadge.text,
            badgeTone: expBadge.tone,
            showsChevron: true,
            showsDivider: !isLast
        ) {
            onSelectDocument(doc.id)
        }
    }

    private func expirationBadge(for doc: DocumentRecordEntity) -> (text: String, tone: TechnicalBadge.Tone) {
        switch doc.expirationStatus(asOf: viewModel.container.clock.now()) {
        case .expired(let overdue):
            return ("已过期 \(overdue)d", .alert)
        case .expiringSoon(let remaining):
            return ("\(remaining)d 到期", .copper)
        case .valid, .none:
            if doc.pages.count > 1 {
                return ("\(doc.pages.count)P", .patina)
            }
            if doc.isPDF {
                return ("PDF", doc.linkedMaintenanceLogID != nil ? .patina : .neutral)
            }
            if doc.isImage {
                return ("IMG", doc.linkedMaintenanceLogID != nil ? .patina : .neutral)
            }
            return ("META", .neutral)
        }
    }

    private func storageBreakdownFootnote() -> String {
        guard let stats = viewModel.storageStats, stats.fileCount > 0 else {
            return "含原图与缩略图分级缓存"
        }
        let orig = ByteCountFormatter.string(fromByteCount: stats.originalsBytes, countStyle: .file)
        let thumb = ByteCountFormatter.string(fromByteCount: stats.thumbnailsBytes, countStyle: .file)
        return "原图 \(orig) · 缩略图 \(thumb)"
    }

    @ViewBuilder
    private func filterAndGroupingCard(
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let searchBinding = Binding<String>(
            get: { viewModel.criteria.searchText },
            set: { viewModel.criteria.searchText = $0 }
        )

        BlueprintCard(
            figureCode: "FLT-DOC",
            title: "全文检索与多维筛选",
            badgeText: viewModel.sortOption.shortCode,
            badgeTone: viewModel.criteria.hasActiveFilters ? .copper : .neutral
        ) {
            VStack(alignment: .leading, spacing: spacing.sm) {
                BlueprintSearchBar(
                    text: searchBinding,
                    code: "DOC",
                    placeholder: "搜索标题、备注、标签、自定义分类或设备..."
                )

                // 类型与状态筛选行
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: spacing.xs) {
                        BlueprintTagChip(
                            code: "ALL",
                            title: "全部",
                            isSelected: !viewModel.criteria.hasActiveFilters
                        ) {
                            viewModel.criteria = DocumentFilterCriteria()
                        }

                        BlueprintTagChip(
                            code: "EXP",
                            title: "临期/过期",
                            systemImage: "bell.badge",
                            isSelected: viewModel.criteria.onlyExpiring
                        ) {
                            viewModel.criteria.onlyExpiring.toggle()
                        }

                        BlueprintTagChip(
                            code: "MNT",
                            title: "维保凭证",
                            systemImage: "wrench.and.screwdriver",
                            isSelected: viewModel.criteria.onlyMaintenanceLinked
                        ) {
                            viewModel.criteria.onlyMaintenanceLinked.toggle()
                        }

                        ForEach(DocumentKind.allCases, id: \.rawValue) { kind in
                            BlueprintTagChip(
                                code: kind.shortCode,
                                title: kind.displayName,
                                isSelected: viewModel.criteria.kind == kind
                            ) {
                                viewModel.criteria.kind = (viewModel.criteria.kind == kind) ? nil : kind
                            }
                        }
                    }
                }

                // 关联资产筛选行
                if !viewModel.assets.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: spacing.xs) {
                            Text("资产")
                                .font(typo.microStamp)
                                .foregroundStyle(colors.mutedInk)

                            BlueprintTagChip(
                                code: "ANY",
                                title: "全部资产",
                                isSelected: viewModel.criteria.assetID == nil
                            ) {
                                viewModel.criteria.assetID = nil
                            }

                            ForEach(viewModel.assets) { asset in
                                BlueprintTagChip(
                                    code: "AST",
                                    title: asset.name,
                                    isSelected: viewModel.criteria.assetID == asset.id
                                ) {
                                    viewModel.criteria.assetID = (viewModel.criteria.assetID == asset.id) ? nil : asset.id
                                }
                            }
                        }
                    }
                }

                // 标签筛选行
                let availableTags = viewModel.allAvailableTags
                if !availableTags.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: spacing.xs) {
                            Text("标签")
                                .font(typo.microStamp)
                                .foregroundStyle(colors.mutedInk)

                            ForEach(availableTags, id: \.self) { tag in
                                BlueprintTagChip(
                                    code: "#",
                                    title: tag,
                                    isSelected: viewModel.criteria.tag?.caseInsensitiveCompare(tag) == .orderedSame
                                ) {
                                    if viewModel.criteria.tag?.caseInsensitiveCompare(tag) == .orderedSame {
                                        viewModel.criteria.tag = nil
                                    } else {
                                        viewModel.criteria.tag = tag
                                    }
                                }
                            }
                        }
                    }
                }

                // 排序行
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: spacing.xs) {
                        Text("排序")
                            .font(typo.microStamp)
                            .foregroundStyle(colors.mutedInk)

                        ForEach(DocumentSortOption.allCases, id: \.rawValue) { option in
                            BlueprintTagChip(
                                code: option.shortCode,
                                title: option.title,
                                isSelected: viewModel.sortOption == option
                            ) {
                                viewModel.sortOption = option
                            }
                        }
                    }
                }
            }
        }
    }
}
