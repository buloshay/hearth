import Foundation

/// 【职责说明】：集中承担领域纯值实体与 SwiftData `@Model` 持久化对象之间的无损双向映射，确保 ORM 细节不泄露到领域层。
/// 【设计模式】：数据映射器模式 (Data Mapper)。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)，避免模型层与仓储层散落重复转换代码。
enum PersistenceRecordMappers {
    /// 【业务意图】：将 `RoomRecord` 转换为不可变的 `RoomEntity`。
    /// 【边界条件】：若枚举原始值无法识别（如未来降级读取），安全回退 `.other`。
    /// 【副作用说明】：纯内存映射，无副作用。
    static func toDomain(_ record: RoomRecord) -> RoomEntity {
        RoomEntity(
            id: record.id,
            name: record.name,
            floorLabel: record.floorLabel,
            areaSquareMeters: record.areaSquareMeters,
            category: RoomCategory(rawValue: record.categoryRaw) ?? .other,
            sortOrder: record.sortOrder,
            notes: record.notes,
            createdAt: record.createdAt,
            updatedAt: record.updatedAt,
            parentRoomID: record.parentRoomID,
            iconSystemName: record.iconSystemName,
            accentTone: RoomAccentTone(rawValue: record.accentToneRaw) ?? .copper
        )
    }

    /// 【业务意图】：将 `RoomEntity` 字段同步写入 `RoomRecord`（支持新建与原地更新）。
    /// 【边界条件】：保持 `record.id` 与领域实体一致。
    /// 【副作用说明】：修改传入 `record` 的可变属性。
    static func apply(_ entity: RoomEntity, to record: RoomRecord) {
        record.id = entity.id
        record.parentRoomID = entity.parentRoomID
        record.name = entity.name
        record.floorLabel = entity.floorLabel
        record.areaSquareMeters = entity.areaSquareMeters
        record.categoryRaw = entity.category.rawValue
        record.iconSystemName = entity.iconSystemName
        record.accentToneRaw = entity.accentTone.rawValue
        record.sortOrder = entity.sortOrder
        record.notes = entity.notes
        record.createdAt = entity.createdAt
        record.updatedAt = entity.updatedAt
    }

    /// 【业务意图】：将 `AssetRecord` 转换为领域 `AssetEntity`。
    /// 【边界条件】：若关联 `room` 存在则优先取 `room.id`，否则回退 `roomID` 标量；JSON 解码异常安全回退空数组。
    /// 【副作用说明】：纯内存映射，无副作用。
    static func toDomain(_ record: AssetRecord) -> AssetEntity {
        let price: MonetaryAmount? = record.purchasePriceMinorUnits.map {
            MonetaryAmount(minorUnits: $0, currencyCode: record.purchaseCurrencyCode)
        }
        return AssetEntity(
            id: record.id,
            roomID: record.room?.id ?? record.roomID,
            name: record.name,
            brand: record.brand,
            modelNumber: record.modelNumber,
            serialNumber: record.serialNumber,
            category: AssetCategory(rawValue: record.categoryRaw) ?? .other,
            lifecycleState: AssetLifecycleState(rawValue: record.lifecycleStateRaw) ?? .inService,
            purchaseDate: record.purchaseDate,
            purchasePrice: price,
            expectedLifespanMonths: record.expectedLifespanMonths,
            depreciationMethod: DepreciationMethodKind(rawValue: record.depreciationMethodRaw) ?? .straightLine,
            notes: record.notes,
            createdAt: record.createdAt,
            updatedAt: record.updatedAt,
            subcategory: record.subcategory,
            purchaseChannel: record.purchaseChannel,
            orderNumber: record.orderNumber,
            storageLocation: record.storageLocation,
            salvageRate: record.salvageRate,
            tags: decodeStringArray(from: record.tagsJSON),
            photos: decodePhotos(from: record.photosJSON),
            warrantyDurationMonths: record.warrantyDurationMonths,
            warrantyExpirationDate: record.warrantyExpirationDate,
            primaryWarrantyID: record.primaryWarrantyID,
            warrantyProviderHint: record.warrantyProviderHint,
            isArchived: record.isArchived,
            archivedAt: record.archivedAt
        )
    }

    /// 【业务意图】：将 `AssetEntity` 的字段同步至 `AssetRecord`。
    /// 【边界条件】：房间对象关系 `record.room` 由调用仓储按 `entity.roomID` 显式解析并绑定。
    /// 【副作用说明】：修改传入 `record` 的属性。
    static func apply(_ entity: AssetEntity, to record: AssetRecord, room: RoomRecord?) {
        record.id = entity.id
        record.roomID = entity.roomID
        record.room = room
        record.name = entity.name
        record.brand = entity.brand
        record.modelNumber = entity.modelNumber
        record.serialNumber = entity.serialNumber
        record.categoryRaw = entity.category.rawValue
        record.subcategory = entity.subcategory
        record.lifecycleStateRaw = entity.lifecycleState.rawValue
        record.purchaseDate = entity.purchaseDate
        record.purchasePriceMinorUnits = entity.purchasePrice?.minorUnits
        record.purchaseCurrencyCode = entity.purchasePrice?.currencyCode ?? "CNY"
        record.purchaseChannel = entity.purchaseChannel
        record.orderNumber = entity.orderNumber
        record.storageLocation = entity.storageLocation
        record.expectedLifespanMonths = entity.expectedLifespanMonths
        record.depreciationMethodRaw = entity.depreciationMethod.rawValue
        record.salvageRate = entity.salvageRate
        record.tagsJSON = encodeStringArray(entity.tags)
        record.photosJSON = encodePhotos(entity.orderedPhotos)
        record.warrantyDurationMonths = entity.warrantyDurationMonths
        record.warrantyExpirationDate = entity.warrantyExpirationDate
        record.primaryWarrantyID = entity.primaryWarrantyID
        record.warrantyProviderHint = entity.warrantyProviderHint
        record.isArchived = entity.isArchived
        record.archivedAt = entity.archivedAt
        record.notes = entity.notes
        record.createdAt = entity.createdAt
        record.updatedAt = entity.updatedAt
    }

    /// 【业务意图】：将 `MaintenanceTaskRecord` 转换为 `MaintenanceTaskEntity`。
    /// 【边界条件】：JSON 反序列化失败时安全回退空数组，未知枚举安全回退默认值。
    /// 【副作用说明】：纯内存映射，无副作用。
    static func toDomain(_ record: MaintenanceTaskRecord) -> MaintenanceTaskEntity {
        MaintenanceTaskEntity(
            id: record.id,
            assetID: record.asset?.id ?? record.assetID,
            roomID: record.roomID,
            title: record.title,
            templateCode: record.templateCode,
            state: MaintenanceTaskState(rawValue: record.stateRaw) ?? .scheduled,
            recurrenceRule: MaintenanceRecurrenceRule(
                unit: RecurrenceUnit(rawValue: record.recurrenceUnitRaw) ?? .months,
                interval: record.recurrenceInterval
            ),
            nextDueDate: record.nextDueDate,
            lastCompletedAt: record.lastCompletedAt,
            reminderLeadDays: record.reminderLeadDays,
            checklistSteps: decodeStringArray(from: record.checklistStepsJSON),
            createdAt: record.createdAt,
            updatedAt: record.updatedAt,
            category: MaintenanceCategory(rawValue: record.categoryRaw) ?? .appliance,
            estimatedDurationMinutes: record.estimatedDurationMinutes,
            guidanceNote: record.guidanceNote,
            requiredToolsAndConsumables: decodeStringArray(from: record.requiredToolsJSON),
            isReminderEnabled: record.isReminderEnabled,
            reminderHour: record.reminderHour,
            reminderMinute: record.reminderMinute,
            anchorDayOfMonth: record.anchorDayOfMonth,
            notes: record.notes
        )
    }

    /// 【业务意图】：将 `MaintenanceTaskEntity` 字段写入 `MaintenanceTaskRecord`。
    /// 【边界条件】：步骤清单与工具耗材通过 JSON 编码写入字符串列。
    /// 【副作用说明】：修改传入 `record` 属性。
    static func apply(_ entity: MaintenanceTaskEntity, to record: MaintenanceTaskRecord, asset: AssetRecord?) {
        record.id = entity.id
        record.assetID = entity.assetID
        record.asset = asset
        record.roomID = entity.roomID
        record.title = entity.title
        record.templateCode = entity.templateCode
        record.stateRaw = entity.state.rawValue
        record.recurrenceUnitRaw = entity.recurrenceRule.unit.rawValue
        record.recurrenceInterval = entity.recurrenceRule.interval
        record.nextDueDate = entity.nextDueDate
        record.lastCompletedAt = entity.lastCompletedAt
        record.reminderLeadDays = entity.reminderLeadDays
        record.checklistStepsJSON = encodeStringArray(entity.checklistSteps)
        record.createdAt = entity.createdAt
        record.updatedAt = entity.updatedAt
        record.categoryRaw = entity.category.rawValue
        record.estimatedDurationMinutes = entity.estimatedDurationMinutes
        record.guidanceNote = entity.guidanceNote
        record.requiredToolsJSON = encodeStringArray(entity.requiredToolsAndConsumables)
        record.isReminderEnabled = entity.isReminderEnabled
        record.reminderHour = entity.reminderHour
        record.reminderMinute = entity.reminderMinute
        record.anchorDayOfMonth = entity.anchorDayOfMonth
        record.notes = entity.notes
    }

    /// 【业务意图】：将 `MaintenanceLogRecord` 转换为 `MaintenanceLogEntity`。
    /// 【边界条件】：无效 UUID 字符串条目在反序列化时会被安全过滤；旧记录默认映射为 `.completed`。
    /// 【副作用说明】：纯内存映射，无副作用。
    static func toDomain(_ record: MaintenanceLogRecord) -> MaintenanceLogEntity {
        let cost: MonetaryAmount? = record.costMinorUnits.map {
            MonetaryAmount(minorUnits: $0, currencyCode: record.costCurrencyCode)
        }
        let docIDs = decodeStringArray(from: record.attachmentDocumentIDsJSON).compactMap { UUID(uuidString: $0) }
        return MaintenanceLogEntity(
            id: record.id,
            taskID: record.task?.id ?? record.taskID,
            completedAt: record.completedAt,
            cost: cost,
            performerNote: record.performerNote,
            attachmentDocumentIDs: docIDs,
            consumablesUsed: record.consumablesUsed,
            photos: decodePhotos(from: record.photosJSON),
            logKind: MaintenanceLogKind(rawValue: record.logKindRaw) ?? .completed,
            durationMinutes: record.durationMinutes
        )
    }

    /// 【业务意图】：将 `MaintenanceLogEntity` 写入 `MaintenanceLogRecord`。
    /// 【边界条件】：需要绑定所属 `MaintenanceTaskRecord`。
    /// 【副作用说明】：修改传入 `record` 属性。
    static func apply(_ entity: MaintenanceLogEntity, to record: MaintenanceLogRecord, task: MaintenanceTaskRecord?) {
        record.id = entity.id
        record.taskID = entity.taskID
        record.task = task
        record.completedAt = entity.completedAt
        record.costMinorUnits = entity.cost?.minorUnits
        record.costCurrencyCode = entity.cost?.currencyCode ?? "CNY"
        record.performerNote = entity.performerNote
        record.attachmentDocumentIDsJSON = encodeStringArray(entity.attachmentDocumentIDs.map(\.uuidString))
        record.consumablesUsed = entity.consumablesUsed
        record.photosJSON = encodePhotos(entity.photos)
        record.logKindRaw = entity.logKind.rawValue
        record.durationMinutes = entity.durationMinutes
    }

    /// 【业务意图】：将 `MaintenanceTemplateRecord` 转换为 `MaintenanceTemplateEntity`。
    /// 【边界条件】：未知枚举字符串安全回退默认分类与周期。
    /// 【副作用说明】：纯内存映射，无副作用。
    static func toDomain(_ record: MaintenanceTemplateRecord) -> MaintenanceTemplateEntity {
        let assetCategories = decodeStringArray(from: record.suggestedAssetCategoriesJSON)
            .compactMap { AssetCategory(rawValue: $0) }
        return MaintenanceTemplateEntity(
            id: record.id,
            code: record.code,
            title: record.title,
            category: MaintenanceCategory(rawValue: record.categoryRaw) ?? .appliance,
            defaultRecurrenceRule: MaintenanceRecurrenceRule(
                unit: RecurrenceUnit(rawValue: record.recurrenceUnitRaw) ?? .months,
                interval: record.recurrenceInterval
            ),
            estimatedDurationMinutes: record.estimatedDurationMinutes,
            reminderLeadDays: record.reminderLeadDays,
            guidanceNote: record.guidanceNote,
            requiredToolsAndConsumables: decodeStringArray(from: record.requiredToolsJSON),
            checklistSteps: decodeStringArray(from: record.checklistStepsJSON),
            suggestedAssetCategories: assetCategories,
            isBuiltIn: record.isBuiltIn,
            isEnabled: record.isEnabled,
            createdAt: record.createdAt,
            updatedAt: record.updatedAt
        )
    }

    /// 【业务意图】：将 `MaintenanceTemplateEntity` 写入 `MaintenanceTemplateRecord`。
    /// 【边界条件】：数组字段以 JSON 字符串保存。
    /// 【副作用说明】：修改传入 `record` 属性。
    static func apply(_ entity: MaintenanceTemplateEntity, to record: MaintenanceTemplateRecord) {
        record.id = entity.id
        record.code = entity.code
        record.title = entity.title
        record.categoryRaw = entity.category.rawValue
        record.recurrenceUnitRaw = entity.defaultRecurrenceRule.unit.rawValue
        record.recurrenceInterval = entity.defaultRecurrenceRule.interval
        record.estimatedDurationMinutes = entity.estimatedDurationMinutes
        record.reminderLeadDays = entity.reminderLeadDays
        record.guidanceNote = entity.guidanceNote
        record.requiredToolsJSON = encodeStringArray(entity.requiredToolsAndConsumables)
        record.checklistStepsJSON = encodeStringArray(entity.checklistSteps)
        record.suggestedAssetCategoriesJSON = encodeStringArray(entity.suggestedAssetCategories.map(\.rawValue))
        record.isBuiltIn = entity.isBuiltIn
        record.isEnabled = entity.isEnabled
        record.createdAt = entity.createdAt
        record.updatedAt = entity.updatedAt
    }

    /// 【业务意图】：将 `WarrantyPersistenceRecord` 转换为 `WarrantyRecordEntity`。
    /// 【边界条件】：枚举值缺失或 JSON 损坏时安全回退默认值，防止历史数据迁移崩溃。
    /// 【副作用说明】：纯内存映射，无副作用。
    static func toDomain(_ record: WarrantyPersistenceRecord) -> WarrantyRecordEntity {
        let linkedDocIDs = decodeStringArray(from: record.linkedDocumentIDsJSON).compactMap { UUID(uuidString: $0) }
        return WarrantyRecordEntity(
            id: record.id,
            assetID: record.asset?.id ?? record.assetID,
            providerName: record.providerName,
            policyNumber: record.policyNumber,
            coverageType: WarrantyCoverageType(rawValue: record.coverageTypeRaw) ?? .manufacturerStandard,
            startDate: record.startDate,
            durationMonths: record.durationMonths,
            supportContact: record.supportContact,
            serviceClaimNotes: record.serviceClaimNotes,
            createdAt: record.createdAt,
            updatedAt: record.updatedAt,
            coverageScopeAndTerms: record.coverageScopeAndTerms,
            purchaseChannel: record.purchaseChannel,
            serialNumber: record.serialNumber,
            extendedMonths: record.extendedMonths,
            reminderLeadDays: record.reminderLeadDays,
            isReminderEnabled: record.isReminderEnabled,
            reminderHour: record.reminderHour,
            reminderMinute: record.reminderMinute,
            coverageState: WarrantyCoverageState(rawValue: record.coverageStateRaw) ?? .active,
            claims: decodeWarrantyClaims(from: record.claimsJSON),
            receiptDate: record.receiptDate,
            appliedRuleCode: record.appliedRuleCode,
            isCustomDurationOverride: record.isCustomDurationOverride,
            orderNumber: record.orderNumber,
            linkedDocumentIDs: linkedDocIDs,
            proofPhotos: decodePhotos(from: record.proofPhotosJSON)
        )
    }

    /// 【业务意图】：将 `WarrantyRecordEntity` 写入 `WarrantyPersistenceRecord`。
    /// 【边界条件】：关联资产对象由调用仓储绑定；报修记录集合、关联文档 ID 与凭证照片均序列化为 JSON。
    /// 【副作用说明】：修改传入 `record` 属性。
    static func apply(_ entity: WarrantyRecordEntity, to record: WarrantyPersistenceRecord, asset: AssetRecord?) {
        record.id = entity.id
        record.assetID = entity.assetID
        record.asset = asset
        record.providerName = entity.providerName
        record.policyNumber = entity.policyNumber
        record.coverageTypeRaw = entity.coverageType.rawValue
        record.startDate = entity.startDate
        record.receiptDate = entity.receiptDate
        record.durationMonths = entity.durationMonths
        record.supportContact = entity.supportContact
        record.serviceClaimNotes = entity.serviceClaimNotes
        record.coverageScopeAndTerms = entity.coverageScopeAndTerms
        record.purchaseChannel = entity.purchaseChannel
        record.orderNumber = entity.orderNumber
        record.serialNumber = entity.serialNumber
        record.extendedMonths = entity.extendedMonths
        record.appliedRuleCode = entity.appliedRuleCode
        record.isCustomDurationOverride = entity.isCustomDurationOverride
        record.reminderLeadDays = entity.reminderLeadDays
        record.isReminderEnabled = entity.isReminderEnabled
        record.reminderHour = entity.reminderHour
        record.reminderMinute = entity.reminderMinute
        record.coverageStateRaw = entity.coverageState.rawValue
        record.claimsJSON = encodeWarrantyClaims(entity.orderedClaims)
        record.linkedDocumentIDsJSON = encodeStringArray(entity.linkedDocumentIDs.map(\.uuidString))
        record.proofPhotosJSON = encodePhotos(entity.orderedProofPhotos)
        record.createdAt = entity.createdAt
        record.updatedAt = entity.updatedAt
    }

    /// 【业务意图】：将 `DocumentPersistenceRecord` 转换为 `DocumentRecordEntity`。
    /// 【边界条件】：未知文档类型安全回退 `.other`，JSON 损坏安全回退空数组。
    /// 【副作用说明】：纯内存映射，无副作用。
    static func toDomain(_ record: DocumentPersistenceRecord) -> DocumentRecordEntity {
        DocumentRecordEntity(
            id: record.id,
            linkedAssetID: record.asset?.id ?? record.linkedAssetID,
            linkedWarrantyID: record.linkedWarrantyID,
            title: record.title,
            documentType: DocumentKind(rawValue: record.documentTypeRaw) ?? .other,
            relativeStoragePath: record.relativeStoragePath,
            mimeType: record.mimeType,
            fileSizeBytes: record.fileSizeBytes,
            checksumSHA256: record.checksumSHA256,
            createdAt: record.createdAt,
            linkedMaintenanceLogID: record.linkedMaintenanceLogID,
            notes: record.notes,
            archivedDate: record.archivedDate,
            updatedAt: record.updatedAt,
            customCategory: record.customCategory,
            issueDate: record.issueDate,
            expirationDate: record.expirationDate,
            isExpirationReminderEnabled: record.isExpirationReminderEnabled,
            reminderLeadDays: record.reminderLeadDays,
            reminderHour: record.reminderHour,
            reminderMinute: record.reminderMinute,
            tags: decodeStringArray(from: record.tagsJSON),
            pages: decodeDocumentPages(from: record.pagesJSON)
        )
    }

    /// 【业务意图】：将 `DocumentRecordEntity` 写入 `DocumentPersistenceRecord`。
    /// 【边界条件】：关联资产由仓储按 `linkedAssetID` 绑定。
    /// 【副作用说明】：修改传入 `record` 属性。
    static func apply(_ entity: DocumentRecordEntity, to record: DocumentPersistenceRecord, asset: AssetRecord?) {
        record.id = entity.id
        record.linkedAssetID = entity.linkedAssetID
        record.asset = asset
        record.linkedWarrantyID = entity.linkedWarrantyID
        record.linkedMaintenanceLogID = entity.linkedMaintenanceLogID
        record.title = entity.title
        record.documentTypeRaw = entity.documentType.rawValue
        record.customCategory = entity.customCategory
        record.relativeStoragePath = entity.relativeStoragePath
        record.mimeType = entity.mimeType
        record.fileSizeBytes = entity.fileSizeBytes
        record.checksumSHA256 = entity.checksumSHA256
        record.notes = entity.notes
        record.issueDate = entity.issueDate
        record.expirationDate = entity.expirationDate
        record.isExpirationReminderEnabled = entity.isExpirationReminderEnabled
        record.reminderLeadDays = entity.reminderLeadDays
        record.reminderHour = entity.reminderHour
        record.reminderMinute = entity.reminderMinute
        record.tagsJSON = encodeStringArray(entity.tags)
        record.pagesJSON = encodeDocumentPages(entity.orderedPages)
        record.archivedDate = entity.archivedDate
        record.createdAt = entity.createdAt
        record.updatedAt = entity.updatedAt
    }

    /// 【业务意图】：将 `ValuationSnapshotRecord` 转换为纯领域 `ValuationSnapshotEntity`。
    /// 【边界条件】：未知档位回退 `.recommendedReplacement`，损坏 JSON 安全回退空数组。
    /// 【副作用说明】：纯内存映射，无副作用。
    static func toDomain(_ record: ValuationSnapshotRecord) -> ValuationSnapshotEntity {
        let currency = record.baseCurrencyCode.isEmpty ? "CNY" : record.baseCurrencyCode
        let tier = InsuranceCoverageTier(rawValue: record.insuranceTierRaw) ?? .recommendedReplacement
        return ValuationSnapshotEntity(
            id: record.id,
            capturedAt: record.capturedAt,
            reportCode: record.reportCode,
            baseCurrencyCode: currency,
            insuranceTier: tier,
            includeArchived: record.includeArchived,
            includedAssetCount: record.includedAssetCount,
            roomCount: record.roomCount,
            zeroPricedAssetCount: record.zeroPricedAssetCount,
            totalOriginalValue: MonetaryAmount(minorUnits: record.totalOriginalMinorUnits, currencyCode: currency),
            totalResidualValue: MonetaryAmount(minorUnits: record.totalResidualMinorUnits, currencyCode: currency),
            totalReplacementCost: MonetaryAmount(minorUnits: record.totalReplacementMinorUnits, currencyCode: currency),
            recommendedInsuredTotal: MonetaryAmount(minorUnits: record.recommendedInsuredMinorUnits, currencyCode: currency),
            totalAccumulatedDepreciation: MonetaryAmount(minorUnits: record.totalDepreciatedMinorUnits, currencyCode: currency),
            totalMaintenanceSpend: MonetaryAmount(minorUnits: record.totalMaintenanceSpendMinorUnits, currencyCode: currency),
            totalRepairSpend: MonetaryAmount(minorUnits: record.totalRepairSpendMinorUnits, currencyCode: currency),
            totalTCO: MonetaryAmount(minorUnits: record.totalTCOMinorUnits, currencyCode: currency),
            insuredCoveredValue: MonetaryAmount(minorUnits: record.insuredCoveredMinorUnits, currencyCode: currency),
            retentionRatio: record.retentionRatio,
            roomSummaries: decodeSnapshotSummaries(from: record.roomSummariesJSON),
            categorySummaries: decodeSnapshotSummaries(from: record.categorySummariesJSON),
            warrantyStatusSummaries: decodeSnapshotSummaries(from: record.warrantySummariesJSON),
            maintenanceHealthSummaries: decodeSnapshotSummaries(from: record.maintenanceSummariesJSON),
            note: record.note,
            createdAt: record.createdAt
        )
    }

    /// 【业务意图】：将 `ValuationSnapshotEntity` 写入 `ValuationSnapshotRecord`。
    /// 【边界条件】：四维明细摘要以 JSON 编码写入。
    /// 【副作用说明】：修改传入 `record` 属性。
    static func apply(_ entity: ValuationSnapshotEntity, to record: ValuationSnapshotRecord) {
        record.id = entity.id
        record.capturedAt = entity.capturedAt
        record.reportCode = entity.reportCode
        record.baseCurrencyCode = entity.baseCurrencyCode
        record.insuranceTierRaw = entity.insuranceTier.rawValue
        record.includeArchived = entity.includeArchived
        record.includedAssetCount = entity.includedAssetCount
        record.roomCount = entity.roomCount
        record.zeroPricedAssetCount = entity.zeroPricedAssetCount
        record.totalOriginalMinorUnits = entity.totalOriginalValue.minorUnits
        record.totalResidualMinorUnits = entity.totalResidualValue.minorUnits
        record.totalReplacementMinorUnits = entity.totalReplacementCost.minorUnits
        record.recommendedInsuredMinorUnits = entity.recommendedInsuredTotal.minorUnits
        record.totalDepreciatedMinorUnits = entity.totalAccumulatedDepreciation.minorUnits
        record.totalMaintenanceSpendMinorUnits = entity.totalMaintenanceSpend.minorUnits
        record.totalRepairSpendMinorUnits = entity.totalRepairSpend.minorUnits
        record.totalTCOMinorUnits = entity.totalTCO.minorUnits
        record.insuredCoveredMinorUnits = entity.insuredCoveredValue.minorUnits
        record.retentionRatio = entity.retentionRatio
        record.roomSummariesJSON = encodeSnapshotSummaries(entity.roomSummaries)
        record.categorySummariesJSON = encodeSnapshotSummaries(entity.categorySummaries)
        record.warrantySummariesJSON = encodeSnapshotSummaries(entity.warrantyStatusSummaries)
        record.maintenanceSummariesJSON = encodeSnapshotSummaries(entity.maintenanceHealthSummaries)
        record.note = entity.note
        record.createdAt = entity.createdAt
    }

    /// 【业务意图】：将估值快照维度摘要集合编码为 JSON 字符串。
    /// 【边界条件】：编码失败回退 `"[]"`。
    /// 【副作用说明】：无副作用。
    private static func encodeSnapshotSummaries(_ items: [ValuationSnapshotDimensionSummary]) -> String {
        guard let data = try? JSONEncoder().encode(items),
              let string = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return string
    }

    /// 【业务意图】：从 JSON 字符串解码估值快照维度摘要数组。
    /// 【边界条件】：非法 JSON 安全回退空数组。
    /// 【副作用说明】：无副作用。
    private static func decodeSnapshotSummaries(from json: String) -> [ValuationSnapshotDimensionSummary] {
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([ValuationSnapshotDimensionSummary].self, from: data) else {
            return []
        }
        return decoded
    }

    /// 【业务意图】：将字符串数组编码为 JSON 字符串用于持久化。
    /// 【边界条件】：编码失败时返回 `"[]"`。
    /// 【副作用说明】：无副作用。
    private static func encodeStringArray(_ items: [String]) -> String {
        guard let data = try? JSONEncoder().encode(items),
              let string = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return string
    }

    /// 【业务意图】：从 JSON 字符串解码为字符串数组。
    /// 【边界条件】：非法 JSON 字符串安全返回空数组。
    /// 【副作用说明】：无副作用。
    private static func decodeStringArray(from json: String) -> [String] {
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return decoded
    }

    /// 【业务意图】：将照片引用数组编码为 JSON 字符串用于持久存储。
    /// 【边界条件】：编码失败返回 `"[]"`。
    /// 【副作用说明】：无副作用。
    private static func encodePhotos(_ photos: [AssetPhotoReference]) -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(photos),
              let string = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return string
    }

    /// 【业务意图】：从 JSON 字符串反序列化资产照片引用数组。
    /// 【边界条件】：格式异常时安全返回空数组。
    /// 【副作用说明】：无副作用。
    private static func decodePhotos(from json: String) -> [AssetPhotoReference] {
        guard let data = json.data(using: .utf8) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([AssetPhotoReference].self, from: data) {
            return decoded.sorted { $0.sortOrder < $1.sortOrder }
        }
        return []
    }

    /// 【业务意图】：将保修售后报修记录集合编码为 ISO8601 JSON 字符串。
    /// 【边界条件】：编码失败返回 `"[]"`。
    /// 【副作用说明】：无副作用。
    private static func encodeWarrantyClaims(_ claims: [WarrantyClaimRecordEntity]) -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(claims),
              let string = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return string
    }

    /// 【业务意图】：从 JSON 字符串解码售后报修记录数组并按时间倒序排列。
    /// 【边界条件】：非法 JSON 安全回退空数组。
    /// 【副作用说明】：无副作用。
    private static func decodeWarrantyClaims(from json: String) -> [WarrantyClaimRecordEntity] {
        guard let data = json.data(using: .utf8) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([WarrantyClaimRecordEntity].self, from: data) {
            return decoded.sorted { $0.reportedAt > $1.reportedAt }
        }
        return []
    }

    /// 【业务意图】：将文档多页影像引用集合编码为 ISO8601 JSON 字符串。
    /// 【边界条件】：编码失败返回 `"[]"`。
    /// 【副作用说明】：无副作用。
    private static func encodeDocumentPages(_ pages: [DocumentPageReference]) -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(pages),
              let string = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return string
    }

    /// 【业务意图】：从 JSON 字符串解码多页文档影像数组并按页序升序排列。
    /// 【边界条件】：非法 JSON 安全回退空数组。
    /// 【副作用说明】：无副作用。
    private static func decodeDocumentPages(from json: String) -> [DocumentPageReference] {
        guard let data = json.data(using: .utf8) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([DocumentPageReference].self, from: data) {
            return decoded.sorted { $0.sortOrder < $1.sortOrder }
        }
        return []
    }
}
