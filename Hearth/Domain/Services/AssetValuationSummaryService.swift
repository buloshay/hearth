import Foundation

/// 【职责说明】：按房间维度聚合的家庭资产估值口径明细。
/// 【设计模式】：只读聚合投影值对象 (Read Projection DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct RoomValuationBreakdown: Identifiable, Hashable, Sendable {
    /// 唯一标识（未分配房间以 `"unassigned"` 区分）。
    public var id: String { roomID?.uuidString ?? "unassigned" }
    /// 房间 ID（`nil` 表示待分配空间的物品）。
    public let roomID: UUID?
    /// 归属该空间的资产件数。
    public let assetCount: Int
    /// 购置原值总计。
    public let originalTotal: MonetaryAmount
    /// 当前折旧残值总计。
    public let residualTotal: MonetaryAmount
    /// 残值保留比率（`0.0...1.0`）。
    public let retentionRatio: Double

    /// 【业务意图】：构造单房间资产估值汇总行。
    /// 【边界条件】：`retentionRatio` 钳位在 `0.0...1.0`。
    /// 【副作用说明】：无副作用。
    public init(
        roomID: UUID?,
        assetCount: Int,
        originalTotal: MonetaryAmount,
        residualTotal: MonetaryAmount,
        retentionRatio: Double
    ) {
        self.roomID = roomID
        self.assetCount = max(0, assetCount)
        self.originalTotal = originalTotal
        self.residualTotal = residualTotal
        self.retentionRatio = min(max(0.0, retentionRatio), 1.0)
    }
}

/// 【职责说明】：按资产分类维度聚合的估值口径明细。
/// 【设计模式】：只读聚合投影值对象 (Read Projection DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct CategoryValuationBreakdown: Identifiable, Hashable, Sendable {
    /// 唯一标识。
    public var id: String { category.rawValue }
    /// 资产分类。
    public let category: AssetCategory
    /// 资产件数。
    public let assetCount: Int
    /// 购置原值总计。
    public let originalTotal: MonetaryAmount
    /// 当前折旧残值总计。
    public let residualTotal: MonetaryAmount
    /// 残值保留比率（`0.0...1.0`）。
    public let retentionRatio: Double

    /// 【业务意图】：构造单分类资产估值汇总行。
    /// 【边界条件】：`retentionRatio` 钳位在 `0.0...1.0`。
    /// 【副作用说明】：无副作用。
    public init(
        category: AssetCategory,
        assetCount: Int,
        originalTotal: MonetaryAmount,
        residualTotal: MonetaryAmount,
        retentionRatio: Double
    ) {
        self.category = category
        self.assetCount = max(0, assetCount)
        self.originalTotal = originalTotal
        self.residualTotal = residualTotal
        self.retentionRatio = min(max(0.0, retentionRatio), 1.0)
    }
}

/// 【职责说明】：单件资产全生命周期持有成本（TCO）聚合快照，将购置原值、折旧损失、维保支出与保修报修自付费用统一口径合算。
/// 【设计模式】：值对象模式 (Value Object DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct AssetHoldingCostSummary: Hashable, Sendable {
    /// 购置含税原值（无原值记为 0）。
    public let purchasePrice: MonetaryAmount
    /// 当前估算折旧残值。
    public let currentResidualValue: MonetaryAmount
    /// 累计折旧摊销额（`purchasePrice - currentResidualValue`）。
    public let accumulatedDepreciation: MonetaryAmount
    /// 周期性维保耗材累计支出。
    public let maintenanceSpend: MonetaryAmount
    /// 保修售后报修自付维修费用累计支出。
    public let repairSpend: MonetaryAmount
    /// 净持有总成本（`accumulatedDepreciation + maintenanceSpend + repairSpend`）。
    public let totalHoldingCost: MonetaryAmount
    /// 现金总支出（`purchasePrice + maintenanceSpend + repairSpend`）。
    public let totalOutlay: MonetaryAmount

    /// 【业务意图】：构造单件资产全生命周期持有成本报告。
    /// 【边界条件】：所有金额字段均采用人民币分整数精度。
    /// 【副作用说明】：无副作用。
    public init(
        purchasePrice: MonetaryAmount,
        currentResidualValue: MonetaryAmount,
        accumulatedDepreciation: MonetaryAmount,
        maintenanceSpend: MonetaryAmount,
        repairSpend: MonetaryAmount,
        totalHoldingCost: MonetaryAmount,
        totalOutlay: MonetaryAmount
    ) {
        self.purchasePrice = purchasePrice
        self.currentResidualValue = currentResidualValue
        self.accumulatedDepreciation = accumulatedDepreciation
        self.maintenanceSpend = maintenanceSpend
        self.repairSpend = repairSpend
        self.totalHoldingCost = totalHoldingCost
        self.totalOutlay = totalOutlay
    }
}

/// 【职责说明】：全屋家庭资产统一估值汇总模型，供「资产台账」与「总览」模块共用同一精确统计口径。
/// 【设计模式】：只读聚合根投影 (Aggregate Summary DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct HouseholdAssetValuationSummary: Hashable, Sendable {
    /// 购置原值总计。
    public let totalOriginal: MonetaryAmount
    /// 当前折旧残值总计。
    public let totalResidual: MonetaryAmount
    /// 累计折旧总计（`totalOriginal - totalResidual`）。
    public let totalDepreciated: MonetaryAmount
    /// 全口径净值保留比率（`0.0...1.0`）。
    public let retentionRatio: Double
    /// 纳入汇总的总资产件数。
    public let totalAssetCount: Int
    /// 未归档（在册活跃）资产件数。
    public let activeAssetCount: Int
    /// 已归档资产件数。
    public let archivedAssetCount: Int
    /// 按房间分摊明细（按残值降序）。
    public let byRoom: [RoomValuationBreakdown]
    /// 按分类分摊明细（按残值降序）。
    public let byCategory: [CategoryValuationBreakdown]

    /// 【业务意图】：构造全屋估值汇总口径报告。
    /// 【边界条件】：金额均以整数“分”为单位精确汇总。
    /// 【副作用说明】：无副作用。
    public init(
        totalOriginal: MonetaryAmount,
        totalResidual: MonetaryAmount,
        totalDepreciated: MonetaryAmount,
        retentionRatio: Double,
        totalAssetCount: Int,
        activeAssetCount: Int,
        archivedAssetCount: Int,
        byRoom: [RoomValuationBreakdown],
        byCategory: [CategoryValuationBreakdown]
    ) {
        self.totalOriginal = totalOriginal
        self.totalResidual = totalResidual
        self.totalDepreciated = totalDepreciated
        self.retentionRatio = min(max(0.0, retentionRatio), 1.0)
        self.totalAssetCount = max(0, totalAssetCount)
        self.activeAssetCount = max(0, activeAssetCount)
        self.archivedAssetCount = max(0, archivedAssetCount)
        self.byRoom = byRoom
        self.byCategory = byCategory
    }
}

/// 【职责说明】：家庭资产折旧分析与跨模块统一估值汇总领域服务，对外输出单品折旧报告与按房间/分类汇总口径。
/// 【设计模式】：策略模式消费端 (Strategy Consumer) + 领域服务 (Domain Service)。
/// 【设计原则】：遵循单一职责原则(SRP)、开闭原则(OCP)与依赖倒置原则(DIP)，仅依赖 `IDepreciationStrategy` 抽象映射。
public struct AssetValuationSummaryService: Sendable {
    private let strategies: [DepreciationMethodKind: any IDepreciationStrategy]

    /// 【业务意图】：注入折旧策略映射表构造资产估值服务。
    /// 【边界条件】：未命中算法键时安全回退直线折旧或购入原价。
    /// 【副作用说明】：无副作用。
    public init(strategies: [DepreciationMethodKind: any IDepreciationStrategy]) {
        self.strategies = strategies
    }

    /// 【业务意图】：计算单件资产在指定基准日与折旧策略下的当前估算残值。
    /// 【边界条件】：无购入价返回 `nil`；无购入日期返回购入原价。
    /// 【副作用说明】：纯计算方法，无副作用。
    public func estimateResidualValue(
        for asset: AssetEntity,
        overrideMethod: DepreciationMethodKind? = nil,
        asOf valuationDate: Date
    ) -> MonetaryAmount? {
        guard let purchasePrice = asset.purchasePrice else { return nil }
        let method = overrideMethod ?? asset.depreciationMethod
        guard let strategy = strategies[method] else { return purchasePrice }
        return strategy.estimateResidualValue(
            purchasePrice: purchasePrice,
            purchaseDate: asset.purchaseDate,
            expectedLifespanMonths: asset.expectedLifespanMonths,
            salvageRatioOverride: asset.salvageRate,
            asOf: valuationDate
        ) ?? purchasePrice
    }

    /// 【业务意图】：为单件资产生成包含残值、累计折旧、月均摊销与寿命曲线点集的完整分析报告。
    /// 【边界条件】：缺少购入价返回 `nil`；支持传入 `overrideMethod` 在详情页实时对比直线与定率递减曲线。
    /// 【副作用说明】：纯计算方法，无外部副作用。
    public func buildReport(
        for asset: AssetEntity,
        overrideMethod: DepreciationMethodKind? = nil,
        asOf valuationDate: Date,
        curveSampleCount: Int = 13
    ) -> AssetDepreciationReport? {
        guard let original = asset.purchasePrice else { return nil }
        let method = overrideMethod ?? asset.depreciationMethod
        let strategy = strategies[method] ?? StraightLineDepreciationStrategy()

        let residual = strategy.estimateResidualValue(
            purchasePrice: original,
            purchaseDate: asset.purchaseDate,
            expectedLifespanMonths: asset.expectedLifespanMonths,
            salvageRatioOverride: asset.salvageRate,
            asOf: valuationDate
        ) ?? original

        let depreciatedMinor = max(0, original.minorUnits - residual.minorUnits)
        let depreciated = MonetaryAmount(minorUnits: depreciatedMinor, currencyCode: original.currencyCode)
        let retention = original.minorUnits > 0
            ? Double(residual.minorUnits) / Double(original.minorUnits)
            : 1.0
        let elapsed = asset.purchaseDate.map {
            StraightLineDepreciationStrategy.monthsBetween(start: $0, end: valuationDate)
        } ?? 0
        let remaining = max(0, asset.expectedLifespanMonths - elapsed)

        let monthlyMinor: Int64
        if elapsed > 0 {
            monthlyMinor = Int64((Double(depreciatedMinor) / Double(elapsed)).rounded())
        } else if asset.expectedLifespanMonths > 0 {
            let totalDepreciable = Double(original.minorUnits) * (1.0 - asset.salvageRate)
            monthlyMinor = method == .none ? 0 : Int64((totalDepreciable / Double(asset.expectedLifespanMonths)).rounded())
        } else {
            monthlyMinor = 0
        }

        let curvePoints = strategy.generateCurvePoints(
            purchasePrice: original,
            purchaseDate: asset.purchaseDate ?? valuationDate,
            expectedLifespanMonths: asset.expectedLifespanMonths,
            salvageRatioOverride: asset.salvageRate,
            sampleCount: curveSampleCount
        )

        return AssetDepreciationReport(
            originalValue: original,
            currentResidualValue: residual,
            accumulatedDepreciation: depreciated,
            retentionRatio: retention,
            depreciatedRatio: 1.0 - retention,
            elapsedMonths: elapsed,
            remainingMonths: remaining,
            monthlyDepreciationEstimate: MonetaryAmount(minorUnits: monthlyMinor, currencyCode: original.currencyCode),
            methodKind: method,
            salvageRate: asset.salvageRate,
            curvePoints: curvePoints
        )
    }

    /// 【业务意图】：按统一汇总口径计算家庭资产总原值、总残值、分房间明细与分品类明细，供「资产台账」与「总览」模块共用。
    /// 【边界条件】：默认排除已归档资产（`includeArchived == false`）；空集合返回全零汇总。
    /// 【副作用说明】：纯计算函数，无外部副作用。
    public func summarize(
        assets: [AssetEntity],
        includeArchived: Bool = false,
        asOf valuationDate: Date
    ) -> HouseholdAssetValuationSummary {
        let activeCount = assets.filter { !$0.isArchived }.count
        let archivedCount = assets.count - activeCount
        let scopedAssets = includeArchived ? assets : assets.filter { !$0.isArchived }

        var totalOriginalMinor: Int64 = 0
        var totalResidualMinor: Int64 = 0
        var roomAccumulator: [UUID?: (count: Int, original: Int64, residual: Int64)] = [:]
        var categoryAccumulator: [AssetCategory: (count: Int, original: Int64, residual: Int64)] = [:]

        for asset in scopedAssets {
            let origMinor = asset.purchasePrice?.minorUnits ?? 0
            let resMinor = estimateResidualValue(for: asset, asOf: valuationDate)?.minorUnits ?? origMinor

            totalOriginalMinor += origMinor
            totalResidualMinor += resMinor

            var roomBucket = roomAccumulator[asset.roomID] ?? (0, 0, 0)
            roomBucket.count += 1
            roomBucket.original += origMinor
            roomBucket.residual += resMinor
            roomAccumulator[asset.roomID] = roomBucket

            var catBucket = categoryAccumulator[asset.category] ?? (0, 0, 0)
            catBucket.count += 1
            catBucket.original += origMinor
            catBucket.residual += resMinor
            categoryAccumulator[asset.category] = catBucket
        }

        let totalDepreciatedMinor = max(0, totalOriginalMinor - totalResidualMinor)
        let retention = totalOriginalMinor > 0
            ? Double(totalResidualMinor) / Double(totalOriginalMinor)
            : 0.0

        let roomBreakdowns = roomAccumulator.map { roomID, bucket in
            let ratio = bucket.original > 0 ? Double(bucket.residual) / Double(bucket.original) : 0.0
            return RoomValuationBreakdown(
                roomID: roomID,
                assetCount: bucket.count,
                originalTotal: MonetaryAmount(minorUnits: bucket.original),
                residualTotal: MonetaryAmount(minorUnits: bucket.residual),
                retentionRatio: ratio
            )
        }
        .sorted { $0.residualTotal.minorUnits > $1.residualTotal.minorUnits }

        let categoryBreakdowns = categoryAccumulator.map { category, bucket in
            let ratio = bucket.original > 0 ? Double(bucket.residual) / Double(bucket.original) : 0.0
            return CategoryValuationBreakdown(
                category: category,
                assetCount: bucket.count,
                originalTotal: MonetaryAmount(minorUnits: bucket.original),
                residualTotal: MonetaryAmount(minorUnits: bucket.residual),
                retentionRatio: ratio
            )
        }
        .sorted { $0.residualTotal.minorUnits > $1.residualTotal.minorUnits }

        return HouseholdAssetValuationSummary(
            totalOriginal: MonetaryAmount(minorUnits: totalOriginalMinor),
            totalResidual: MonetaryAmount(minorUnits: totalResidualMinor),
            totalDepreciated: MonetaryAmount(minorUnits: totalDepreciatedMinor),
            retentionRatio: retention,
            totalAssetCount: scopedAssets.count,
            activeAssetCount: activeCount,
            archivedAssetCount: archivedCount,
            byRoom: roomBreakdowns,
            byCategory: categoryBreakdowns
        )
    }

    /// 【业务意图】：计算单件资产含维保费用与报修维修费用的全生命周期持有成本（TCO）。
    /// 【边界条件】：资产未录入购入价时原值与残值均记为 0 元，维保与报修花费仍精确计入持有成本。
    /// 【副作用说明】：纯只读计算函数。
    public func computeHoldingCost(
        for asset: AssetEntity,
        maintenanceSpend: MonetaryAmount,
        repairSpend: MonetaryAmount,
        asOf valuationDate: Date
    ) -> AssetHoldingCostSummary {
        let original = asset.purchasePrice ?? MonetaryAmount(minorUnits: 0)
        let residual = estimateResidualValue(for: asset, asOf: valuationDate) ?? original
        let depreciatedMinor = max(0, original.minorUnits - residual.minorUnits)
        let holdingMinor = depreciatedMinor + maintenanceSpend.minorUnits + repairSpend.minorUnits
        let outlayMinor = original.minorUnits + maintenanceSpend.minorUnits + repairSpend.minorUnits

        return AssetHoldingCostSummary(
            purchasePrice: original,
            currentResidualValue: residual,
            accumulatedDepreciation: MonetaryAmount(minorUnits: depreciatedMinor, currencyCode: original.currencyCode),
            maintenanceSpend: maintenanceSpend,
            repairSpend: repairSpend,
            totalHoldingCost: MonetaryAmount(minorUnits: holdingMinor, currencyCode: original.currencyCode),
            totalOutlay: MonetaryAmount(minorUnits: outlayMinor, currencyCode: original.currencyCode)
        )
    }
}
