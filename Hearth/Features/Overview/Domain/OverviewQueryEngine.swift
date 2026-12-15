import Foundation

/// 【职责说明】：总览仪表盘纯领域聚合查询引擎，跨资产、房间、维保、保修、文档与估值五大模块计算统一待办、健康度、支出分析及结构分布。
/// 【设计模式】：无状态查询策略引擎 (Stateless Query Engine) + 策略模式消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，零 SwiftData / UIKit 耦合，可直接进行全量边界单元测试。
public struct OverviewQueryEngine: Sendable {
    private let warrantyEvaluationStrategy: any IWarrantyEvaluationStrategy
    private let currencyStrategy: any ICurrencyNormalizationStrategy
    private let calendar: Calendar

    /// 【业务意图】：注入保修评估策略、多币种折算策略与公历策略构造总览查询引擎。
    /// 【边界条件】：默认使用公历以确保跨区月份与自然日边界确定性。
    /// 【副作用说明】：无持久化或外部副作用。
    public init(
        warrantyEvaluationStrategy: any IWarrantyEvaluationStrategy = StandardWarrantyEvaluationStrategy(),
        currencyStrategy: any ICurrencyNormalizationStrategy = StaticCurrencyNormalizationStrategy(),
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) {
        self.warrantyEvaluationStrategy = warrantyEvaluationStrategy
        self.currencyStrategy = currencyStrategy
        self.calendar = calendar
    }

    // MARK: - 1. 统一待办流聚合（维保 + 保修 + 文档）

    /// 【业务意图】：聚合维保临期/逾期、保修临期与文档临期/过期任务，按紧迫度、剩余天数与到期日确定性排序，并装配统一深链。
    /// 【边界条件】：
    /// - 已暂停维保任务不进入待办流；
    /// - 无截止日期或处于有效安全期内的保修与文档不进入待办流；
    /// - 每个待办项附带直达目标模块详情页的 `HearthDeepLink`。
    /// 【副作用说明】：纯计算函数。
    public func buildTodoSummary(
        assets: [AssetEntity],
        rooms: [RoomEntity],
        tasks: [MaintenanceTaskEntity],
        warranties: [WarrantyRecordEntity],
        documents: [DocumentRecordEntity],
        asOf referenceDate: Date
    ) -> OverviewTodoSummary {
        let assetMap = Dictionary(uniqueKeysWithValues: assets.map { ($0.id, $0) })
        let roomMap = Dictionary(uniqueKeysWithValues: rooms.map { ($0.id, $0) })
        let todayStart = calendar.startOfDay(for: referenceDate)

        var collected: [OverviewTodoItem] = []

        // 1) 维保模块：复用了第 4 步 MaintenanceQueryEngine 桶口径（逾期 / 今日 / 本周 / 未来临期窗口）
        let maintenanceEngine = MaintenanceQueryEngine(calendar: calendar)
        let buckets = maintenanceEngine.buildTodoBuckets(from: tasks, asOf: referenceDate)

        let maintenancePairs: [(MaintenanceTaskEntity, OverviewTodoUrgency)] =
            buckets.overdueTasks.map { ($0, .overdue) }
            + buckets.todayTasks.map { ($0, .today) }
            + buckets.thisWeekTasks.map { ($0, .thisWeek) }
            + buckets.upcomingTasks.filter { $0.state == .dueSoon }.map { ($0, .expiringSoon) }

        for (task, urgency) in maintenancePairs {
            let linkedAsset = task.assetID.flatMap { assetMap[$0] }
            let roomName = linkedAsset?.roomID.flatMap { roomMap[$0]?.name }
            let daysDelta: Int
            if let dueDate = task.nextDueDate {
                let dueStart = calendar.startOfDay(for: dueDate)
                daysDelta = calendar.dateComponents([.day], from: todayStart, to: dueStart).day ?? 0
            } else {
                daysDelta = urgency == .overdue ? -1 : 7
            }

            let badge: String
            switch urgency {
            case .overdue:
                badge = daysDelta < 0 ? "逾期 \(-daysDelta) 天" : "已逾期"
            case .today:
                badge = "今日到期"
            case .thisWeek:
                badge = "\(max(1, daysDelta)) 天后"
            case .expiringSoon:
                badge = "即将到期"
            }

            let scopePrefix = [linkedAsset?.name, roomName].compactMap { $0 }.joined(separator: " · ")
            let subtitleText = scopePrefix.isEmpty
                ? "周期维保 · \(task.recurrenceRule.displayText)"
                : "\(scopePrefix) · \(task.recurrenceRule.displayText)"

            collected.append(
                OverviewTodoItem(
                    targetID: task.id,
                    source: .maintenance,
                    urgency: urgency,
                    title: task.title,
                    subtitle: subtitleText,
                    dueDate: task.nextDueDate,
                    daysDelta: daysDelta,
                    badgeText: badge,
                    linkedAssetID: linkedAsset?.id,
                    linkedAssetName: linkedAsset?.name,
                    deepLink: .maintenanceTask(id: task.id)
                )
            )
        }

        // 2) 保修模块：收集处于 .expiringSoon 的保修档案（按剩余天数映射紧迫度）
        for warranty in warranties {
            let eval = warrantyEvaluationStrategy.evaluate(record: warranty, asOf: referenceDate)
            guard eval.coverageState == .expiringSoon else { continue }

            let linkedAsset = assetMap[warranty.assetID]
            let assetName = linkedAsset?.name ?? "家庭设备"
            let urgency: OverviewTodoUrgency
            if eval.remainingDays <= 0 {
                urgency = .today
            } else if eval.remainingDays <= 7 {
                urgency = .thisWeek
            } else {
                urgency = .expiringSoon
            }
            let badge = eval.remainingDays <= 0 ? "今日过保" : "剩 \(eval.remainingDays) 天过保"

            collected.append(
                OverviewTodoItem(
                    targetID: warranty.id,
                    source: .warranty,
                    urgency: urgency,
                    title: "\(assetName) · \(warranty.providerName)",
                    subtitle: "保单 \(warranty.policyNumber.isEmpty ? "已备案" : warranty.policyNumber) · 到期 \(formatShortDate(eval.expirationDate))",
                    dueDate: eval.expirationDate,
                    daysDelta: eval.remainingDays,
                    badgeText: badge,
                    linkedAssetID: linkedAsset?.id ?? warranty.assetID,
                    linkedAssetName: assetName,
                    deepLink: .warrantyRecord(id: warranty.id)
                )
            )
        }

        // 3) 文档库：收集临期与已过期文档（含保单/合同/证书）
        for doc in documents {
            let status = doc.expirationStatus(asOf: referenceDate, calendar: calendar)
            let urgency: OverviewTodoUrgency
            let daysDelta: Int
            let badge: String

            switch status {
            case .expired(let daysOverdue):
                urgency = .overdue
                daysDelta = -max(1, daysOverdue)
                badge = "已过期 \(max(1, daysOverdue)) 天"
            case .expiringSoon(let daysRemaining):
                daysDelta = max(0, daysRemaining)
                if daysRemaining <= 0 {
                    urgency = .today
                    badge = "今日到期"
                } else if daysRemaining <= 7 {
                    urgency = .thisWeek
                    badge = "剩 \(daysRemaining) 天"
                } else {
                    urgency = .expiringSoon
                    badge = "剩 \(daysRemaining) 天"
                }
            case .none, .valid:
                continue
            }

            let linkedAsset = doc.linkedAssetID.flatMap { assetMap[$0] }
            let scopeText = linkedAsset?.name ?? "全屋公共档案"
            let expText = doc.expirationDate.map { "到期 \(formatShortDate($0))" } ?? doc.effectiveCategoryName

            collected.append(
                OverviewTodoItem(
                    targetID: doc.id,
                    source: .document,
                    urgency: urgency,
                    title: doc.title,
                    subtitle: "\(doc.effectiveCategoryName) · \(scopeText) · \(expText)",
                    dueDate: doc.expirationDate,
                    daysDelta: daysDelta,
                    badgeText: badge,
                    linkedAssetID: linkedAsset?.id,
                    linkedAssetName: linkedAsset?.name,
                    deepLink: .documentRecord(id: doc.id)
                )
            )
        }

        let sorted = collected.sorted { lhs, rhs in
            if lhs.urgency != rhs.urgency {
                return lhs.urgency < rhs.urgency
            }
            if lhs.daysDelta != rhs.daysDelta {
                return lhs.daysDelta < rhs.daysDelta
            }
            let d1 = lhs.dueDate ?? .distantFuture
            let d2 = rhs.dueDate ?? .distantFuture
            if d1 != d2 {
                return d1 < d2
            }
            if lhs.source.rawValue != rhs.source.rawValue {
                return lhs.source.rawValue < rhs.source.rawValue
            }
            return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
        }

        return OverviewTodoSummary(items: sorted)
    }

    // MARK: - 2. 家庭健康度三环指标计算

    /// 【业务意图】：计算家庭运行综合健康分与三大核心维保/保修/文档指标比率。
    /// 【边界条件】：
    /// - 维保按期率：无活跃维保计划且有资产时视作尚无逾期（如有资产则需结合，按 `MaintenanceQueryEngine` 口径：无活跃计划返回 `1.0`，全空库返回 `0.0`）；
    /// - 保修覆盖率：`insuredAssetCount / totalAssetCount`，空资产库返回 `0.0`；
    /// - 文档齐备率：已归档凭证资产占比，空资产库时若有公共文档则返回 `1.0` 否则 `0.0`；
    /// - 综合健康分：`0.40 * 维保 + 0.35 * 保修 + 0.25 * 文档` 映射至 `0...100`。
    /// 【副作用说明】：纯计算函数。
    public func buildHealthMetrics(
        liveReport: HouseholdInsuranceValuationReport,
        tasks: [MaintenanceTaskEntity],
        documents: [DocumentRecordEntity],
        asOf referenceDate: Date
    ) -> HouseholdHealthMetrics {
        let totalAssetCount = liveReport.includedAssetCount
        let activeTasks = tasks.filter { $0.state != .paused }
        let overdueTasksCount = activeTasks.filter { $0.state == .overdue }.count
        let onTrackMaintenanceCount = max(0, activeTasks.count - overdueTasksCount)

        let maintenanceComplianceRatio: Double
        if totalAssetCount == 0 && activeTasks.isEmpty {
            maintenanceComplianceRatio = 0.0
        } else if activeTasks.isEmpty {
            maintenanceComplianceRatio = 1.0
        } else {
            maintenanceComplianceRatio = Double(onTrackMaintenanceCount) / Double(activeTasks.count)
        }

        let insuredAssetCount = liveReport.assetItems.filter { $0.isUnderActiveWarranty }.count
        let warrantyCoverageRatio: Double = totalAssetCount > 0
            ? Double(insuredAssetCount) / Double(totalAssetCount)
            : 0.0

        let documentedAssetCount = liveReport.assetItems.filter { $0.attachedDocumentCount > 0 }.count
        let documentCompletenessRatio: Double
        if totalAssetCount > 0 {
            documentCompletenessRatio = Double(documentedAssetCount) / Double(totalAssetCount)
        } else {
            documentCompletenessRatio = documents.isEmpty ? 0.0 : 1.0
        }

        let uninsuredCount = liveReport.assetItems.filter { !$0.isUnderActiveWarranty }.count
        let overdueAssetCount = liveReport.assetItems.filter { $0.maintenanceHealthTier == .overdue }.count
        let attentionDocumentCount = documents.filter {
            $0.expirationStatus(asOf: referenceDate, calendar: calendar).needsAttention
        }.count

        let overallRatio: Double
        if totalAssetCount == 0 && activeTasks.isEmpty && documents.isEmpty {
            overallRatio = 0.0
        } else {
            overallRatio = min(
                max(
                    0.0,
                    maintenanceComplianceRatio * 0.40
                    + warrantyCoverageRatio * 0.35
                    + documentCompletenessRatio * 0.25
                ),
                1.0
            )
        }
        let overallScore = Int((overallRatio * 100.0).rounded())

        return HouseholdHealthMetrics(
            overallScore: overallScore,
            overallRatio: overallRatio,
            maintenanceComplianceRatio: maintenanceComplianceRatio,
            warrantyCoverageRatio: warrantyCoverageRatio,
            documentCompletenessRatio: documentCompletenessRatio,
            activeMaintenanceCount: activeTasks.count,
            onTrackMaintenanceCount: onTrackMaintenanceCount,
            totalAssetCount: totalAssetCount,
            insuredAssetCount: insuredAssetCount,
            documentedAssetCount: documentedAssetCount,
            totalDocumentCount: documents.count,
            uninsuredAssetCount: uninsuredCount,
            overdueAssetCount: overdueAssetCount,
            attentionDocumentCount: attentionDocumentCount
        )
    }

    // MARK: - 3. 家庭支出分析（购入 / 维保耗材 / 维修费用 × 时间 / 品类 / 房间）

    /// 【业务意图】：跨资产购入价、维保执行日志费用与保修报修自付费用汇总家庭支出，输出时间/品类/房间三维分组桶。
    /// 【边界条件】：
    /// - 全部金额按 `currencyStrategy` 折算至 `baseCurrencyCode` 整数分；
    /// - 忽略 `<= 0` 或负金额以及已归档资产；
    /// - `.last6Months` 严格输出最近 6 个自然月，`.last12Months` 严格输出最近 12 个自然月，`.allTime` 输出按年聚合桶（单年跨度时展开有数据月份）。
    /// 【副作用说明】：纯计算函数。
    public func buildExpenseAnalysis(
        rooms: [RoomEntity],
        assets: [AssetEntity],
        maintenanceTasks: [MaintenanceTaskEntity],
        maintenanceLogs: [MaintenanceLogEntity],
        warranties: [WarrantyRecordEntity],
        range: OverviewExpenseTimeRange,
        baseCurrencyCode: String = "CNY",
        asOf referenceDate: Date
    ) -> OverviewExpenseAnalysis {
        let normalizedCurrency = baseCurrencyCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let currency = normalizedCurrency.isEmpty ? "CNY" : normalizedCurrency

        let roomMap = Dictionary(uniqueKeysWithValues: rooms.map { ($0.id, $0) })
        let activeAssets = assets.filter { !$0.isArchived }
        let assetMap = Dictionary(uniqueKeysWithValues: assets.map { ($0.id, $0) })
        let taskMap = Dictionary(uniqueKeysWithValues: maintenanceTasks.map { ($0.id, $0) })

        let startDateBoundary = expenseStartDate(for: range, referenceDate: referenceDate)

        enum ExpenseEntryKind {
            case purchase
            case maintenance
            case repair
        }

        struct NormalizedExpenseEntry {
            let date: Date
            let kind: ExpenseEntryKind
            let minorUnits: Int64
            let categoryKey: String
            let categoryLabel: String
            let categoryCode: String
            let roomKey: String
            let roomLabel: String
            let roomCode: String
        }

        var entries: [NormalizedExpenseEntry] = []

        func resolveRoomInfo(roomID: UUID?) -> (key: String, label: String, code: String) {
            if let roomID, let room = roomMap[roomID] {
                return (room.id.uuidString, room.name, roomShortCode(for: room.category))
            }
            return ("unassigned", "全屋公共 / 未分配", "HOME")
        }

        func resolveCategoryInfo(category: AssetCategory?) -> (key: String, label: String, code: String) {
            let resolved = category ?? .other
            return (resolved.rawValue, HearthSymbolCatalog.label(for: resolved), assetCategoryShortCode(for: resolved))
        }

        func convertPositiveMinor(_ amount: MonetaryAmount?) -> Int64 {
            guard let amount, amount.minorUnits > 0 else { return 0 }
            let result = currencyStrategy.convert(amount, to: currency)
            return max(0, result.converted.minorUnits)
        }

        func isWithinRange(_ date: Date) -> Bool {
            if date > referenceDate {
                return true
            }
            if let startDateBoundary {
                return date >= startDateBoundary
            }
            return true
        }

        // 1) 资产购入支出（锚定 purchaseDate ?? createdAt）
        for asset in activeAssets {
            let minor = convertPositiveMinor(asset.purchasePrice)
            guard minor > 0 else { continue }
            let anchorDate = asset.purchaseDate ?? asset.createdAt
            guard isWithinRange(anchorDate) else { continue }
            let cat = resolveCategoryInfo(category: asset.category)
            let room = resolveRoomInfo(roomID: asset.roomID)
            entries.append(
                NormalizedExpenseEntry(
                    date: anchorDate,
                    kind: .purchase,
                    minorUnits: minor,
                    categoryKey: cat.key,
                    categoryLabel: cat.label,
                    categoryCode: cat.code,
                    roomKey: room.key,
                    roomLabel: room.label,
                    roomCode: room.code
                )
            )
        }

        // 2) 维保耗材支出（经 task.assetID 关联到资产与房间）
        for log in maintenanceLogs {
            let minor = convertPositiveMinor(log.cost)
            guard minor > 0 else { continue }
            guard isWithinRange(log.completedAt) else { continue }
            let task = taskMap[log.taskID]
            let linkedAsset = task?.assetID.flatMap { assetMap[$0] }
            let cat: (key: String, label: String, code: String)
            if let linkedAsset {
                cat = resolveCategoryInfo(category: linkedAsset.category)
            } else if let task {
                cat = (
                    "mnt.\(task.category.rawValue)",
                    task.category.displayName,
                    task.category.shortCode
                )
            } else {
                cat = resolveCategoryInfo(category: .other)
            }
            let room = resolveRoomInfo(roomID: linkedAsset?.roomID)
            entries.append(
                NormalizedExpenseEntry(
                    date: log.completedAt,
                    kind: .maintenance,
                    minorUnits: minor,
                    categoryKey: cat.key,
                    categoryLabel: cat.label,
                    categoryCode: cat.code,
                    roomKey: room.key,
                    roomLabel: room.label,
                    roomCode: room.code
                )
            )
        }

        // 3) 售后维修自付费用（经 warranty.assetID 关联到资产与房间）
        for warranty in warranties {
            let linkedAsset = assetMap[warranty.assetID]
            let cat = resolveCategoryInfo(category: linkedAsset?.category)
            let room = resolveRoomInfo(roomID: linkedAsset?.roomID)
            for claim in warranty.claims {
                let minor = convertPositiveMinor(claim.cost)
                guard minor > 0 else { continue }
                guard isWithinRange(claim.reportedAt) else { continue }
                entries.append(
                    NormalizedExpenseEntry(
                        date: claim.reportedAt,
                        kind: .repair,
                        minorUnits: minor,
                        categoryKey: cat.key,
                        categoryLabel: cat.label,
                        categoryCode: cat.code,
                        roomKey: room.key,
                        roomLabel: room.label,
                        roomCode: room.code
                    )
                )
            }
        }

        // 汇总全局三项费用
        var totalBuy: Int64 = 0
        var totalMnt: Int64 = 0
        var totalRpr: Int64 = 0

        struct MutableAccumulator {
            var code: String
            var label: String
            var buy: Int64 = 0
            var mnt: Int64 = 0
            var rpr: Int64 = 0
        }

        var categoryAcc: [String: MutableAccumulator] = [:]
        var roomAcc: [String: MutableAccumulator] = [:]

        for entry in entries {
            switch entry.kind {
            case .purchase: totalBuy += entry.minorUnits
            case .maintenance: totalMnt += entry.minorUnits
            case .repair: totalRpr += entry.minorUnits
            }

            var cAcc = categoryAcc[entry.categoryKey] ?? MutableAccumulator(code: entry.categoryCode, label: entry.categoryLabel)
            var rAcc = roomAcc[entry.roomKey] ?? MutableAccumulator(code: entry.roomCode, label: entry.roomLabel)
            switch entry.kind {
            case .purchase:
                cAcc.buy += entry.minorUnits
                rAcc.buy += entry.minorUnits
            case .maintenance:
                cAcc.mnt += entry.minorUnits
                rAcc.mnt += entry.minorUnits
            case .repair:
                cAcc.rpr += entry.minorUnits
                rAcc.rpr += entry.minorUnits
            }
            categoryAcc[entry.categoryKey] = cAcc
            roomAcc[entry.roomKey] = rAcc
        }

        // 构建时间桶
        let timeBuckets: [ExpenseBucketItem] = {
            switch range {
            case .last6Months, .last12Months:
                let monthCount = (range == .last6Months) ? 6 : 12
                let refComps = calendar.dateComponents([.year, .month], from: referenceDate)
                let currentMonthStart = calendar.date(from: refComps) ?? referenceDate
                var monthAcc: [String: MutableAccumulator] = [:]
                var orderedKeys: [String] = []

                for offset in stride(from: -(monthCount - 1), through: 0, by: 1) {
                    guard let mDate = calendar.date(byAdding: .month, value: offset, to: currentMonthStart) else { continue }
                    let comps = calendar.dateComponents([.year, .month], from: mDate)
                    let yr = comps.year ?? 2026
                    let mo = comps.month ?? 1
                    let key = String(format: "%04d-%02d", yr, mo)
                    orderedKeys.append(key)
                    monthAcc[key] = MutableAccumulator(code: "\(mo)月", label: "\(yr) 年 \(mo) 月")
                }

                for entry in entries {
                    let comps = calendar.dateComponents([.year, .month], from: entry.date)
                    let key = String(format: "%04d-%02d", comps.year ?? 2026, comps.month ?? 1)
                    guard var acc = monthAcc[key] else { continue }
                    switch entry.kind {
                    case .purchase: acc.buy += entry.minorUnits
                    case .maintenance: acc.mnt += entry.minorUnits
                    case .repair: acc.rpr += entry.minorUnits
                    }
                    monthAcc[key] = acc
                }

                return orderedKeys.compactMap { key in
                    guard let acc = monthAcc[key] else { return nil }
                    return ExpenseBucketItem(
                        id: key,
                        code: acc.code,
                        label: acc.label,
                        purchaseSpend: MonetaryAmount(minorUnits: acc.buy, currencyCode: currency),
                        maintenanceSpend: MonetaryAmount(minorUnits: acc.mnt, currencyCode: currency),
                        repairSpend: MonetaryAmount(minorUnits: acc.rpr, currencyCode: currency)
                    )
                }

            case .allTime:
                var yearAcc: [Int: MutableAccumulator] = [:]
                for entry in entries {
                    let yr = calendar.component(.year, from: entry.date)
                    var acc = yearAcc[yr] ?? MutableAccumulator(code: "\(yr)", label: "\(yr) 年度")
                    switch entry.kind {
                    case .purchase: acc.buy += entry.minorUnits
                    case .maintenance: acc.mnt += entry.minorUnits
                    case .repair: acc.rpr += entry.minorUnits
                    }
                    yearAcc[yr] = acc
                }
                return yearAcc.keys.sorted().compactMap { yr in
                    guard let acc = yearAcc[yr] else { return nil }
                    return ExpenseBucketItem(
                        id: "\(yr)",
                        code: acc.code,
                        label: acc.label,
                        purchaseSpend: MonetaryAmount(minorUnits: acc.buy, currencyCode: currency),
                        maintenanceSpend: MonetaryAmount(minorUnits: acc.mnt, currencyCode: currency),
                        repairSpend: MonetaryAmount(minorUnits: acc.rpr, currencyCode: currency)
                    )
                }
            }
        }()

        let categoryBuckets = categoryAcc
            .map { key, acc in
                ExpenseBucketItem(
                    id: key,
                    code: acc.code,
                    label: acc.label,
                    purchaseSpend: MonetaryAmount(minorUnits: acc.buy, currencyCode: currency),
                    maintenanceSpend: MonetaryAmount(minorUnits: acc.mnt, currencyCode: currency),
                    repairSpend: MonetaryAmount(minorUnits: acc.rpr, currencyCode: currency)
                )
            }
            .sorted { lhs, rhs in
                if lhs.totalSpend.minorUnits != rhs.totalSpend.minorUnits {
                    return lhs.totalSpend.minorUnits > rhs.totalSpend.minorUnits
                }
                return lhs.label.localizedStandardCompare(rhs.label) == .orderedAscending
            }

        let roomBuckets = roomAcc
            .map { key, acc in
                ExpenseBucketItem(
                    id: key,
                    code: acc.code,
                    label: acc.label,
                    purchaseSpend: MonetaryAmount(minorUnits: acc.buy, currencyCode: currency),
                    maintenanceSpend: MonetaryAmount(minorUnits: acc.mnt, currencyCode: currency),
                    repairSpend: MonetaryAmount(minorUnits: acc.rpr, currencyCode: currency)
                )
            }
            .sorted { lhs, rhs in
                if lhs.totalSpend.minorUnits != rhs.totalSpend.minorUnits {
                    return lhs.totalSpend.minorUnits > rhs.totalSpend.minorUnits
                }
                return lhs.label.localizedStandardCompare(rhs.label) == .orderedAscending
            }

        return OverviewExpenseAnalysis(
            range: range,
            baseCurrencyCode: currency,
            totalPurchaseSpend: MonetaryAmount(minorUnits: totalBuy, currencyCode: currency),
            totalMaintenanceSpend: MonetaryAmount(minorUnits: totalMnt, currencyCode: currency),
            totalRepairSpend: MonetaryAmount(minorUnits: totalRpr, currencyCode: currency),
            timeBuckets: timeBuckets,
            categoryBuckets: categoryBuckets,
            roomBuckets: roomBuckets
        )
    }

    // MARK: - 4. 品类分布与房间分布

    /// 【业务意图】：依据指定估值口径从实时报告提取品类占比分布（零金额资产时自动回退按件数分布）。
    /// 【边界条件】：所有切片占比总和规范化至 `1.0`；超过 6 个品类时前 5 大单列、长尾合并为或全量保留按金额降序。
    /// 【副作用说明】：纯投影计算。
    public func buildCategoryDistribution(
        from liveReport: HouseholdInsuranceValuationReport,
        metricMode: OverviewValuationMetricMode
    ) -> [OverviewDistributionItem] {
        let palette: [BlueprintChartTone] = [.copper, .patina, .brass, .ink, .alert, .muted]
        let rows = liveReport.categoryBreakdowns
            .map { ($0, metricMode.extractAmount(from: $0)) }
            .sorted { lhs, rhs in
                if lhs.1.minorUnits != rhs.1.minorUnits {
                    return lhs.1.minorUnits > rhs.1.minorUnits
                }
                return lhs.0.assetCount > rhs.0.assetCount
            }

        let totalMinor = rows.reduce(Int64(0)) { $0 + max(0, $1.1.minorUnits) }
        let totalCount = rows.reduce(0) { $0 + max(0, $1.0.assetCount) }

        return rows.enumerated().map { idx, pair in
            let item = pair.0
            let amount = pair.1
            let share: Double
            if totalMinor > 0 {
                share = Double(max(0, amount.minorUnits)) / Double(totalMinor)
            } else if totalCount > 0 {
                share = Double(item.assetCount) / Double(totalCount)
            } else {
                share = 0.0
            }
            return OverviewDistributionItem(
                id: item.id,
                code: assetCategoryShortCode(for: item.category),
                label: HearthSymbolCatalog.label(for: item.category),
                assetCount: item.assetCount,
                amount: amount,
                shareRatio: share,
                tone: palette[idx % palette.count]
            )
        }
    }

    /// 【业务意图】：依据指定估值口径从实时报告提取房间占比分布（零金额资产时自动回退按件数分布）。
    /// 【边界条件】：按金额降序排列，空屋时返回空数组。
    /// 【副作用说明】：纯投影计算。
    public func buildRoomDistribution(
        from liveReport: HouseholdInsuranceValuationReport,
        metricMode: OverviewValuationMetricMode
    ) -> [OverviewDistributionItem] {
        let palette: [BlueprintChartTone] = [.copper, .brass, .patina, .ink, .alert, .muted]
        let rows = liveReport.roomBreakdowns
            .map { ($0, metricMode.extractAmount(from: $0)) }
            .sorted { lhs, rhs in
                if lhs.1.minorUnits != rhs.1.minorUnits {
                    return lhs.1.minorUnits > rhs.1.minorUnits
                }
                return lhs.0.assetCount > rhs.0.assetCount
            }

        let totalMinor = rows.reduce(Int64(0)) { $0 + max(0, $1.1.minorUnits) }
        let totalCount = rows.reduce(0) { $0 + max(0, $1.0.assetCount) }

        return rows.enumerated().map { idx, pair in
            let item = pair.0
            let amount = pair.1
            let share: Double
            if totalMinor > 0 {
                share = Double(max(0, amount.minorUnits)) / Double(totalMinor)
            } else if totalCount > 0 {
                share = Double(item.assetCount) / Double(totalCount)
            } else {
                share = 0.0
            }
            let code = String(format: "RM-%02d", idx + 1)
            return OverviewDistributionItem(
                id: item.id,
                code: code,
                label: item.roomName,
                assetCount: item.assetCount,
                amount: amount,
                shareRatio: share,
                tone: palette[idx % palette.count]
            )
        }
    }

    /// 【业务意图】：判定快照趋势图当前应使用的回退显示模式。
    /// 【边界条件】：区分 0 个、1 个与 >= 2 个快照节点。
    /// 【副作用说明】：纯计算函数。
    public func resolveSnapshotFallbackMode(trendSummary: ValuationTrendSummary) -> OverviewSnapshotFallbackMode {
        let count = trendSummary.points.count
        if count >= 2 {
            return .historicalSnapshots(count: count)
        }
        if count == 1 {
            return .singleSnapshotWithLiveBaseline
        }
        return .liveBaselineFallback
    }

    // MARK: - 5. 一站式投影与第 9/10 步轻量载荷组装

    /// 【业务意图】：基于五模块实体与第 7 步估值摘要，一次构建总览驾驶舱完整投影模型。
    /// 【边界条件】：严格保持各卡片口径 100% 一致。
    /// 【副作用说明】：纯计算聚合。
    public func buildProjection(
        rooms: [RoomEntity],
        assets: [AssetEntity],
        maintenanceTasks: [MaintenanceTaskEntity],
        maintenanceLogs: [MaintenanceLogEntity],
        warranties: [WarrantyRecordEntity],
        documents: [DocumentRecordEntity],
        valuationDigest: HouseholdValuationOverviewDigest,
        hasSampleDataLoaded: Bool,
        metricMode: OverviewValuationMetricMode,
        expenseRange: OverviewExpenseTimeRange,
        asOf referenceDate: Date
    ) -> OverviewDashboardProjection {
        let isEmpty = rooms.isEmpty && assets.isEmpty && maintenanceTasks.isEmpty && warranties.isEmpty && documents.isEmpty
        let todoSummary = buildTodoSummary(
            assets: assets,
            rooms: rooms,
            tasks: maintenanceTasks,
            warranties: warranties,
            documents: documents,
            asOf: referenceDate
        )
        let healthMetrics = buildHealthMetrics(
            liveReport: valuationDigest.liveReport,
            tasks: maintenanceTasks,
            documents: documents,
            asOf: referenceDate
        )
        let expenseAnalysis = buildExpenseAnalysis(
            rooms: rooms,
            assets: assets,
            maintenanceTasks: maintenanceTasks,
            maintenanceLogs: maintenanceLogs,
            warranties: warranties,
            range: expenseRange,
            baseCurrencyCode: valuationDigest.liveReport.baseCurrencyCode,
            asOf: referenceDate
        )
        let categoryDistribution = buildCategoryDistribution(
            from: valuationDigest.liveReport,
            metricMode: metricMode
        )
        let roomDistribution = buildRoomDistribution(
            from: valuationDigest.liveReport,
            metricMode: metricMode
        )
        let fallbackMode = resolveSnapshotFallbackMode(trendSummary: valuationDigest.trendSummary)

        return OverviewDashboardProjection(
            generatedAt: referenceDate,
            isEmptyHousehold: isEmpty,
            hasSampleDataLoaded: hasSampleDataLoaded,
            valuationDigest: valuationDigest,
            snapshotFallbackMode: fallbackMode,
            todoSummary: todoSummary,
            healthMetrics: healthMetrics,
            expenseAnalysis: expenseAnalysis,
            categoryDistribution: categoryDistribution,
            roomDistribution: roomDistribution,
            roomCount: rooms.count,
            activeAssetCount: assets.filter { !$0.isArchived }.count
        )
    }

    /// 【业务意图】：投影供第 9 步快捷指令与第 10 步桌面小组件使用的轻量 JSON 快照载荷。
    /// 【边界条件】：待办条数限制至少 1 条且不超过 `maxTodos`。
    /// 【副作用说明】：纯投影转换，无外部副作用。
    public func buildWidgetPayload(
        from projection: OverviewDashboardProjection,
        maxTodos: Int = 3
    ) -> OverviewWidgetSnapshotDTO {
        let cappedMax = max(1, maxTodos)
        let topEntries = projection.todoSummary.items.prefix(cappedMax).map { item in
            OverviewWidgetTodoEntry(
                id: item.id,
                sourceCode: item.source.shortCode,
                urgencyCode: item.urgency.shortCode,
                title: item.title,
                badgeText: item.badgeText,
                assetName: item.linkedAssetName,
                dueDate: item.dueDate,
                deepLinkURLString: item.deepLink.urlString
            )
        }
        let report = projection.valuationDigest.liveReport
        return OverviewWidgetSnapshotDTO(
            generatedAt: projection.generatedAt,
            baseCurrencyCode: report.baseCurrencyCode,
            totalResidualDisplay: report.totalResidualValue.formattedDisplay,
            totalResidualMinorUnits: report.totalResidualValue.minorUnits,
            recommendedInsuredDisplay: report.recommendedInsuredTotal.formattedDisplay,
            healthScore: projection.healthMetrics.overallScore,
            urgentTodoCount: projection.todoSummary.overdueCount + projection.todoSummary.todayCount,
            totalTodoCount: projection.todoSummary.totalCount,
            topTodos: topEntries
        )
    }

    // MARK: - 内部辅助函数

    private func expenseStartDate(for range: OverviewExpenseTimeRange, referenceDate: Date) -> Date? {
        let refComps = calendar.dateComponents([.year, .month], from: referenceDate)
        let currentMonthStart = calendar.date(from: refComps) ?? calendar.startOfDay(for: referenceDate)
        switch range {
        case .last6Months:
            return calendar.date(byAdding: .month, value: -5, to: currentMonthStart)
        case .last12Months:
            return calendar.date(byAdding: .month, value: -11, to: currentMonthStart)
        case .allTime:
            return nil
        }
    }

    private func formatShortDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = calendar
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "MM-dd"
        return f.string(from: date)
    }

    private func assetCategoryShortCode(for category: AssetCategory) -> String {
        switch category {
        case .appliance: return "APP"
        case .homeSystem: return "SYS"
        case .electronics: return "DIG"
        case .furniture: return "FUR"
        case .vehicle: return "VEH"
        case .botanical: return "BOT"
        case .tool: return "TOL"
        case .other: return "OTH"
        }
    }

    private func roomShortCode(for category: RoomCategory) -> String {
        switch category {
        case .livingRoom: return "LIV"
        case .kitchen: return "KIT"
        case .bedroom: return "BED"
        case .bathroom: return "BTH"
        case .utility: return "UTL"
        case .garage: return "GAR"
        case .study: return "STD"
        case .other: return "RM"
        }
    }
}
