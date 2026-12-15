import Foundation
import Observation
import UIKit

/// 【职责说明】：保修追踪模块主视图模型，协调保修规则推算、持久化加载、五态巡检、通知调度、单/批量可撤销命令、照片凭证缓存与资产持有成本关联。
/// 【设计模式】：MVVM 视图模型 + 命令调度消费端 + 外观消费端。
/// 【设计原则】：遵循单一职责原则(SRP)、依赖倒置原则(DIP)与迪米特法则(LoD)。
@MainActor
@Observable
public final class WarrantyViewModel {
    /// 全局依赖组装容器。
    public let container: AppDependencyContainer
    /// 全屋房间列表。
    public private(set) var rooms: [RoomEntity] = []
    /// 全屋资产列表。
    public private(set) var assets: [AssetEntity] = []
    /// 全屋保修档案列表。
    public private(set) var warranties: [WarrantyRecordEntity] = []
    /// 全屋关联文档列表（供保修详情页预留电子保单/发票挂载展示）。
    public private(set) var documents: [DocumentRecordEntity] = []
    /// 全量保修规则列表（用户自定义优先 + 内置法定/品牌规则）。
    public private(set) var rules: [WarrantyRule] = []
    /// 首次装载态。
    public private(set) var isLoading: Bool = true
    /// 当前搜索与组合筛选条件。
    public var criteria: WarrantyFilterCriteria = WarrantyFilterCriteria()
    /// 保修总览当前分组视角。
    public var browseGrouping: WarrantyBrowseGrouping = .byStatus
    /// 保修列表排序规则。
    public var sortOption: WarrantySortOption = .expirationAscending
    /// 当前本地通知授权状态。
    public private(set) var notificationAuthStatus: WarrantyNotificationAuthStatus = .notDetermined
    /// 当前等待触发的保修通知数量。
    public private(set) var pendingReminderCount: Int = 0
    /// 是否存在可撤销命令。
    public private(set) var canUndo: Bool = false
    /// 是否存在可重做命令。
    public private(set) var canRedo: Bool = false

    private var thumbnailMemoryCache: [UUID: Data] = [:]
    private let queryEngine: WarrantyQueryEngine

    /// 【业务意图】：注入全局依赖容器构建保修追踪视图模型。
    /// 【边界条件】：复用容器中注入的 `IWarrantyEvaluationStrategy` 与 `IWarrantyRuleCatalog`。
    /// 【副作用说明】：无立即 I/O 副作用，由视图 `.task` 触发 `reload(showToast:)`。
    public init(container: AppDependencyContainer) {
        self.container = container
        self.queryEngine = WarrantyQueryEngine(evaluationStrategy: container.warrantyEvaluationStrategy)
        self.rules = container.warrantyRuleCatalog.allRules()
    }

    // MARK: - 派生投影与查询

    /// 经实时评估后的全量保修条目。
    public var evaluatedWarranties: [WarrantyEvaluatedItem] {
        queryEngine.evaluateItems(
            from: warranties,
            assets: assets,
            rooms: rooms,
            asOf: container.clock.now()
        )
    }

    /// 经当前筛选条件过滤后的保修条目。
    public var filteredWarranties: [WarrantyEvaluatedItem] {
        queryEngine.filterItems(evaluatedWarranties, criteria: criteria)
    }

    /// 经当前筛选与排序后的保修条目。
    public var sortedFilteredWarranties: [WarrantyEvaluatedItem] {
        queryEngine.sortItems(filteredWarranties, by: sortOption)
    }

    /// 按五态分组分桶的保修条目。
    public var statusBuckets: WarrantyStatusBuckets {
        queryEngine.buildStatusBuckets(from: sortedFilteredWarranties)
    }

    /// 按资产品类分组的保修列表。
    public var categoryGroups: [WarrantyCategoryGroup] {
        queryEngine.groupByCategory(from: filteredWarranties, sortOption: sortOption)
    }

    /// 尚未登记保修单的在役资产清单（支持当前搜索与品类过滤）。
    public var uninsuredAssets: [UninsuredAssetItem] {
        queryEngine.findUninsuredAssets(
            assets: assets,
            warranties: warranties,
            rooms: rooms,
            criteria: criteria
        )
    }

    /// 全屋保修覆盖态势、健康度评分与总保障价值汇总指标。
    public var metricsSummary: WarrantyMetricsSummary {
        let allUninsuredCount = queryEngine.findUninsuredAssets(
            assets: assets,
            warranties: warranties,
            rooms: rooms
        ).count
        return queryEngine.summarizeMetrics(
            from: evaluatedWarranties,
            uninsuredAssetCount: allUninsuredCount
        )
    }

    /// 【业务意图】：按 ID 读取单个已评估保修条目。
    /// 【边界条件】：未命中返回 `nil`。
    /// 【副作用说明】：纯内存查询。
    public func evaluatedWarranty(byID id: UUID) -> WarrantyEvaluatedItem? {
        evaluatedWarranties.first { $0.id == id }
    }

    /// 【业务意图】：获取指定资产名下的所有已评估保修条目。
    /// 【边界条件】：无关联时返回空数组。
    /// 【副作用说明】：纯内存查询。
    public func evaluatedWarranties(forAssetID assetID: UUID) -> [WarrantyEvaluatedItem] {
        evaluatedWarranties.filter { $0.record.assetID == assetID }
    }

    /// 【业务意图】：统计指定资产累计售后报修自付维修费用。
    /// 【边界条件】：无费用记录返回 0 元。
    /// 【副作用说明】：纯内存计算。
    public func totalRepairSpend(forAssetID assetID: UUID) -> MonetaryAmount {
        let minor = warranties
            .filter { $0.assetID == assetID }
            .reduce(into: Int64(0)) { $0 += $1.totalClaimCost.minorUnits }
        return MonetaryAmount(minorUnits: minor)
    }

    /// 【业务意图】：查询与保修单关联的电子文档（优先匹配 `linkedDocumentIDs` 与 `linkedWarrantyID`，补充匹配所属资产保单）。
    /// 【边界条件】：按主键去重返回。
    /// 【副作用说明】：纯内存查询。
    public func linkedDocuments(for warranty: WarrantyRecordEntity) -> [DocumentRecordEntity] {
        let explicitIDs = Set(warranty.linkedDocumentIDs)
        var seen: Set<UUID> = []
        var result: [DocumentRecordEntity] = []
        for doc in documents {
            let matched = explicitIDs.contains(doc.id)
                || doc.linkedWarrantyID == warranty.id
                || (doc.linkedAssetID == warranty.assetID && doc.documentType == .warrantyPolicy)
            if matched, !seen.contains(doc.id) {
                seen.insert(doc.id)
                result.append(doc)
            }
        }
        return result
    }

    /// 【业务意图】：实时预览表单中的起保/凭证日与保障月数对应的推算结果。
    /// 【边界条件】：纯计算，不写入仓储。
    /// 【副作用说明】：无副作用。
    public func previewEvaluation(for draft: WarrantyRecordEntity) -> WarrantyEvaluationResult {
        container.warrantyTrackingService.evaluate(draft, asOf: container.clock.now())
    }

    /// 【业务意图】：调用规则引擎为选定资产解析匹配的法定/品牌保修规则及起止日期。
    /// 【边界条件】：纯计算，不写入仓储。
    /// 【副作用说明】：无副作用。
    public func resolveRule(
        forAsset asset: AssetEntity?,
        receiptDate: Date? = nil,
        customDurationMonths: Int? = nil,
        customExtendedMonths: Int? = nil
    ) -> WarrantyRuleResolution {
        container.warrantyTrackingService.resolveRule(
            forAsset: asset,
            receiptDate: receiptDate,
            customDurationMonths: customDurationMonths,
            customExtendedMonths: customExtendedMonths
        )
    }

    /// 【业务意图】：基于选定资产与规则引擎创建预填好购入日、推荐月数、官方售后、渠道与序列号的保修草稿。
    /// 【边界条件】：资产为空时使用当前时间与默认规则。
    /// 【副作用说明】：无持久写入副作用。
    public func makeDraft(forAsset asset: AssetEntity?) -> WarrantyRecordEntity {
        container.warrantyTrackingService.makeDraft(forAsset: asset, referenceDate: container.clock.now())
    }

    // MARK: - 凭证与报修照片存储辅助

    /// 【业务意图】：保存上传的保修凭证截图或报修现场照片至沙盒图片金库。
    /// 【边界条件】：非法图片数据抛出错误。
    /// 【副作用说明】：写入图片沙盒并预热内存缩略图缓存。
    public func storeProofPhoto(data: Data, caption: String, sortOrder: Int) async throws -> AssetPhotoReference {
        let ref = try await container.assetPhotoStore.savePhoto(
            imageData: data,
            preferredExtension: "jpg",
            caption: caption,
            sortOrder: sortOrder
        )
        if let thumb = try? await container.assetPhotoStore.loadThumbnailData(for: ref) {
            thumbnailMemoryCache[ref.id] = thumb
        }
        return ref
    }

    /// 【业务意图】：为保修单或报修记录生成一张原创工业蓝图样图凭证（便于无实体照片时测试演示）。
    /// 【边界条件】：直接落盘沙盒照片仓储。
    /// 【副作用说明】：写入沙盒照片文件。
    public func generateBlueprintProofPhoto(title: String, subtitle: String, sortOrder: Int) async -> AssetPhotoReference? {
        let data = BlueprintDemoPhotoGenerator.generateBlueprintPhotoData(
            title: title,
            subtitle: subtitle,
            figureCode: "WRT.IMG"
        )
        return try? await storeProofPhoto(data: data, caption: title, sortOrder: sortOrder)
    }

    /// 【业务意图】：异步读取照片缩略图字节数据（优先命中内存 LRU 缓存）。
    /// 【边界条件】：失败或缺失返回 `nil`。
    /// 【副作用说明】：读取沙盒磁盘并更新内存缓存。
    public func loadThumbnailData(for photo: AssetPhotoReference) async -> Data? {
        if let cached = thumbnailMemoryCache[photo.id] {
            return cached
        }
        guard let loaded = try? await container.assetPhotoStore.loadThumbnailData(for: photo) else {
            return nil
        }
        thumbnailMemoryCache[photo.id] = loaded
        return loaded
    }

    /// 【业务意图】：读取凭证原图字节数据供全屏预览。
    /// 【边界条件】：文件缺失返回 `nil`。
    /// 【副作用说明】：只读沙盒文件。
    public func loadOriginalPhotoData(for photo: AssetPhotoReference) async -> Data? {
        try? await container.assetPhotoStore.loadFullImageData(for: photo)
    }

    // MARK: - 加载与本地通知权限

    /// 【业务意图】：全量加载空间、资产、保修档案、规则库与文档索引，并执行五态巡检与通知队列刷新。
    /// 【边界条件】：加载异常时弹出错误 Toast 不崩溃。
    /// 【副作用说明】：刷新视图状态、同步状态机与通知队列。
    public func reload(showToast: Bool) async {
        do {
            async let fetchedRooms = container.roomRepository.fetchAll()
            async let fetchedAssets = container.assetRepository.fetchAll()
            async let refreshedWarranties = container.warrantyTrackingService.refreshStatusesAndDetectExpiringSoon(
                asOf: container.clock.now()
            )
            async let fetchedDocs = container.documentRepository.fetchAll()

            rooms = try await fetchedRooms
            assets = try await fetchedAssets
            warranties = try await refreshedWarranties
            documents = try await fetchedDocs
            rules = container.warrantyRuleCatalog.allRules()

            await refreshNotificationStatus()
            await refreshCommandCapabilities()
            isLoading = false

            if showToast {
                container.toastCenter.show(
                    code: "SYNC",
                    message: "保修台账与临期预警状态已校准",
                    tone: .info
                )
            }
        } catch {
            isLoading = false
            container.toastCenter.show(
                code: "ERR",
                message: "加载保修档案失败：\(error.localizedDescription)",
                tone: .error
            )
        }
    }

    /// 【业务意图】：一键装载全套示范家庭数据（含 5 条保修与报修记录）。
    /// 【边界条件】：幂等写入。
    /// 【副作用说明】：写入演示数据并广播全局刷新信号。
    public func loadSampleData() async {
        do {
            let report = try await container.sampleDataSeeder.loadSampleData()
            container.experienceState.isDemoBannerDismissed = false
            container.experienceState.markDataChanged()
            await reload(showToast: false)
            container.toastCenter.show(
                code: "SEED",
                message: "已装载 \(report.warrantiesCount) 份示例保修档案与 \(report.assetsCount) 件设备",
                tone: .success
            )
        } catch {
            container.toastCenter.show(
                code: "ERR",
                message: "示例数据装载失败：\(error.localizedDescription)",
                tone: .error
            )
        }
    }

    /// 【业务意图】：申请系统本地通知权限并在授权后全量排程临期与到期通知。
    /// 【边界条件】：无。
    /// 【副作用说明】：首次请求时可能弹出系统授权弹窗。
    public func requestNotificationPermission() async {
        let status = await container.warrantyNotificationScheduler.requestAuthorization()
        notificationAuthStatus = status
        if status.canDeliverNotifications {
            let assetNames = Dictionary(uniqueKeysWithValues: assets.map { ($0.id, $0.name) })
            await container.warrantyNotificationScheduler.syncAllReminders(
                for: warranties,
                assetNamesByID: assetNames
            )
            await refreshNotificationStatus()
            container.toastCenter.show(
                code: "NOTIFY",
                message: "保修到期本地提醒已就绪（共 \(pendingReminderCount) 条待触发）",
                tone: .success
            )
        } else {
            container.toastCenter.show(
                code: "DENIED",
                message: "通知权限未开启，可前往系统设置开启以接收保修临期预警",
                tone: .warning
            )
        }
    }

    /// 【业务意图】：打开系统应用通知设置页面。
    /// 【边界条件】：在主线程调起 `UIApplication.shared`。
    /// 【副作用说明】：跳转至系统设置应用。
    public func openSystemNotificationSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    // MARK: - 自定义保修规则管理

    /// 【业务意图】：保存或更新用户自定义品类/品牌保修规则覆盖。
    /// 【边界条件】：校验失败弹出错误提示返回 `false`。
    /// 【副作用说明】：写入规则目录并刷新 `rules`。
    @discardableResult
    public func saveCustomRule(_ rule: WarrantyRule) -> Bool {
        do {
            try WarrantyValidator.validateRule(rule)
            try container.warrantyRuleCatalog.saveCustomRule(rule)
            rules = container.warrantyRuleCatalog.allRules()
            container.sensoryCoordinator.emit(.taskComplete)
            container.toastCenter.show(code: "RULE+", message: "已保存自定义规则「\(rule.code)」", tone: .success)
            return true
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
            return false
        }
    }

    /// 【业务意图】：删除指定的自定义规则覆盖并恢复内置默认标准。
    /// 【边界条件】：内置规则不可删。
    /// 【副作用说明】：更新规则目录并刷新 `rules`。
    public func deleteCustomRule(id: UUID) {
        do {
            try container.warrantyRuleCatalog.deleteCustomRule(id: id)
            rules = container.warrantyRuleCatalog.allRules()
            container.sensoryCoordinator.emit(.buttonTap)
            container.toastCenter.show(code: "RULE", message: "已移除自定义覆盖规则", tone: .info)
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
        }
    }

    /// 【业务意图】：重置全部自定义保修规则，恢复默认中国三包与品牌标准。
    /// 【边界条件】：幂等执行。
    /// 【副作用说明】：清空自定义覆盖键。
    public func resetCustomRules() {
        do {
            try container.warrantyRuleCatalog.resetCustomOverrides()
            rules = container.warrantyRuleCatalog.allRules()
            container.sensoryCoordinator.emit(.warning)
            container.toastCenter.show(code: "RESET", message: "已恢复内置法定三包与品牌规则", tone: .info)
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
        }
    }

    // MARK: - 命令调度 单/批量 CRUD / 延保 / 报修 / 撤销

    /// 【业务意图】：通过可撤销命令新建保修档案。
    /// 【边界条件】：校验失败弹出错误提示返回 `false`。
    /// 【副作用说明】：写入数据库、触发触觉/声学反馈与全球数据刷新。
    @discardableResult
    public func createWarranty(_ warranty: WarrantyRecordEntity) async -> Bool {
        let command = CreateWarrantyCommand(
            warranty: warranty,
            service: container.warrantyTrackingService
        )
        return await dispatchCommand(
            command,
            successCode: "WRT+",
            successMessage: "已登记保修单「\(warranty.providerName)」"
        )
    }

    /// 【业务意图】：通过可撤销批量命令，从同一订单为多件资产一次性批量建立保修档案。
    /// 【边界条件】：空列表返回 `false`。
    /// 【副作用说明】：批量写入数据库、同步通知队列并触发完成触觉反馈。
    @discardableResult
    public func batchCreateWarranties(_ warranties: [WarrantyRecordEntity], orderNumber: String) async -> Bool {
        guard !warranties.isEmpty else {
            container.toastCenter.show(code: "TIP", message: "请至少选择一件物品建立保修", tone: .warning)
            return false
        }
        let command = BatchCreateWarrantiesCommand(
            warranties: warranties,
            orderNumber: orderNumber,
            service: container.warrantyTrackingService
        )
        return await dispatchCommand(
            command,
            successCode: "BATCH+\(warranties.count)",
            successMessage: "已为同订单 \(warranties.count) 件物品批量建立保修档案"
        )
    }

    /// 【业务意图】：通过可撤销命令更新既有保修档案。
    /// 【边界条件】：无。
    /// 【副作用说明】：写入数据库、同步通知并触发刷新。
    @discardableResult
    public func updateWarranty(before: WarrantyRecordEntity, after: WarrantyRecordEntity) async -> Bool {
        let command = UpdateWarrantyCommand(
            before: before,
            after: after,
            service: container.warrantyTrackingService
        )
        return await dispatchCommand(
            command,
            successCode: "SAVE",
            successMessage: "已更新保修档案「\(after.providerName)」"
        )
    }

    /// 【业务意图】：通过可撤销命令删除保修档案（保留快照供 Undo）。
    /// 【边界条件】：无。
    /// 【副作用说明】：删除数据库记录并清理通知。
    @discardableResult
    public func deleteWarranty(_ warranty: WarrantyRecordEntity) async -> Bool {
        let command = DeleteWarrantyCommand(
            warrantyID: warranty.id,
            service: container.warrantyTrackingService
        )
        return await dispatchCommand(
            command,
            successCode: "DEL",
            successMessage: "已移除「\(warranty.providerName)」保修单（可撤销）",
            toastTone: .warning
        )
    }

    /// 【业务意图】：为保修单办理延保（追加保障月数）。
    /// 【边界条件】：`additionalMonths > 0`。
    /// 【副作用说明】：更新仓储并触发成功庆祝触觉/音效。
    @discardableResult
    public func extendWarranty(
        _ warranty: WarrantyRecordEntity,
        additionalMonths: Int,
        termsNote: String? = nil
    ) async -> Bool {
        let command = ExtendWarrantyCommand(
            warrantyID: warranty.id,
            additionalMonths: additionalMonths,
            updatedTermsNote: termsNote,
            service: container.warrantyTrackingService
        )
        return await dispatchCommand(
            command,
            successCode: "EXT+\(additionalMonths)M",
            successMessage: "已延长保障 \(additionalMonths) 个月，状态已同步更新"
        )
    }

    /// 【业务意图】：新增售后报修记录。
    /// 【边界条件】：校验问题描述非空。
    /// 【副作用说明】：写入保修报修时间轴并触发感官反馈。
    @discardableResult
    public func addClaim(to warranty: WarrantyRecordEntity, claim: WarrantyClaimRecordEntity) async -> Bool {
        let command = AddWarrantyClaimCommand(
            warrantyID: warranty.id,
            claim: claim,
            service: container.warrantyTrackingService
        )
        return await dispatchCommand(
            command,
            successCode: "CLAIM+",
            successMessage: "已记录维修日志并同步持有成本"
        )
    }

    /// 【业务意图】：更新售后报修记录。
    /// 【边界条件】：目标存在。
    /// 【副作用说明】：更新记录并触发感官反馈。
    @discardableResult
    public func updateClaim(in warranty: WarrantyRecordEntity, claim: WarrantyClaimRecordEntity) async -> Bool {
        let command = UpdateWarrantyClaimCommand(
            warrantyID: warranty.id,
            claim: claim,
            service: container.warrantyTrackingService
        )
        return await dispatchCommand(
            command,
            successCode: "CLAIM",
            successMessage: "已更新维修日志（\(claim.status.displayName)）"
        )
    }

    /// 【业务意图】：删除售后报修记录。
    /// 【边界条件】：目标存在。
    /// 【副作用说明】：删除报修记录并重算保修状态。
    @discardableResult
    public func deleteClaim(_ claim: WarrantyClaimRecordEntity, from warranty: WarrantyRecordEntity) async -> Bool {
        let command = DeleteWarrantyClaimCommand(
            warrantyID: warranty.id,
            claimID: claim.id,
            service: container.warrantyTrackingService
        )
        return await dispatchCommand(
            command,
            successCode: "DEL",
            successMessage: "已移除该条维修记录（可撤销）",
            toastTone: .warning
        )
    }

    /// 【业务意图】：撤销最近一次操作命令。
    /// 【边界条件】：撤销栈非空。
    /// 【副作用说明】：回滚数据库与通知队列。
    @discardableResult
    public func undoLastCommand() async -> Bool {
        do {
            let didUndo = try await container.commandDispatcher.undo()
            if didUndo {
                container.experienceState.markDataChanged()
                await reload(showToast: false)
                container.toastCenter.show(code: "UNDO", message: "已撤销上一步保修操作", tone: .info)
            }
            return didUndo
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
            return false
        }
    }

    /// 【业务意图】：重做最近一次已撤销命令。
    /// 【边界条件】：重做栈非空。
    /// 【副作用说明】：重新应用数据库变更与通知队列。
    @discardableResult
    public func redoLastCommand() async -> Bool {
        do {
            let didRedo = try await container.commandDispatcher.redo()
            if didRedo {
                container.experienceState.markDataChanged()
                await reload(showToast: false)
                container.toastCenter.show(code: "REDO", message: "已重做保修操作", tone: .info)
            }
            return didRedo
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
            return false
        }
    }

    // MARK: - 内部方法

    private func dispatchCommand(
        _ command: any IHearthCommand,
        successCode: String,
        successMessage: String,
        toastTone: BlueprintToastItem.Tone = .success
    ) async -> Bool {
        do {
            try await container.commandDispatcher.dispatch(command)
            container.experienceState.markDataChanged()
            await reload(showToast: false)
            container.toastCenter.show(code: successCode, message: successMessage, tone: toastTone)
            return true
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
            return false
        }
    }

    private func refreshNotificationStatus() async {
        notificationAuthStatus = await container.warrantyNotificationScheduler.authorizationStatus()
        pendingReminderCount = await container.warrantyNotificationScheduler.pendingReminders().count
    }

    private func refreshCommandCapabilities() async {
        canUndo = await container.commandDispatcher.canUndo
        canRedo = await container.commandDispatcher.canRedo
    }
}
