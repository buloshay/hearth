import Foundation

/// 【职责说明】：带有层级深度与子空间数量统计的房间树扁平化投影节点，供界面层级缩进展示。
/// 【设计模式】：树形视图投影值对象 (Tree Node Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct RoomHierarchyNode: Identifiable, Hashable, Sendable {
    /// 节点主键（与所属房间一致）。
    public var id: UUID { room.id }
    /// 房间领域实体。
    public let room: RoomEntity
    /// 当前层级深度（0 为顶级房间，1 为二级子区，2 为三级储物单元）。
    public let depth: Int
    /// 父级房间名称（顶级房间为 `nil`）。
    public let parentName: String?
    /// 直接子空间数量。
    public let childCount: Int

    /// 【业务意图】：构造房间层级展示节点。
    /// 【边界条件】：`depth` 非负。
    /// 【副作用说明】：无副作用。
    public init(room: RoomEntity, depth: Int, parentName: String?, childCount: Int) {
        self.room = room
        self.depth = max(0, depth)
        self.parentName = parentName
        self.childCount = max(0, childCount)
    }
}

/// 【职责说明】：房间层级结构约束与重整策略，负责防环校验、最大层级深度控制、合法父级筛选与删除父房间的子级提升。
/// 【设计模式】：领域策略服务 (Domain Policy / Specification)。
/// 【设计原则】：遵循单一职责原则(SRP)与纯领域独立性（无任何持久化或 UI 耦合）。
public struct RoomHierarchyPolicy: Sendable {
    /// 允许的最大层级数量（默认 3 层，即 depth 0 / 1 / 2）。
    public let maxDepth: Int

    /// 【业务意图】：构造房间层级策略实例。
    /// 【边界条件】：`maxDepth` 至少为 1。
    /// 【副作用说明】：无副作用。
    public init(maxDepth: Int = 3) {
        self.maxDepth = max(1, maxDepth)
    }

    /// 【业务意图】：在新建或保存房间前全面校验名称、面积、父级存在性、无自环/间接环与最大层级深度约束。
    /// 【边界条件】：若检测到非法参数或循环引用，明确抛出 `HearthError.invalidInput`。
    /// 【副作用说明】：纯内存图遍历校验，无持久化副作用。
    public func validate(room: RoomEntity, in existingRooms: [RoomEntity]) throws {
        let trimmedName = room.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            throw HearthError.invalidInput(field: "房间名称", reason: "房间名称不能为空。")
        }

        if let area = room.areaSquareMeters, area <= 0 {
            throw HearthError.invalidInput(field: "房间面积", reason: "面积必须大于 0 平方米。")
        }

        guard let parentID = room.parentRoomID else {
            return
        }

        if parentID == room.id {
            throw HearthError.invalidInput(field: "上级空间", reason: "房间不能将自身设为上级空间。")
        }

        var roomMap = Dictionary(uniqueKeysWithValues: existingRooms.map { ($0.id, $0) })
        roomMap[room.id] = room

        guard roomMap[parentID] != nil else {
            throw HearthError.invalidInput(field: "上级空间", reason: "指定的上级空间不存在。")
        }

        // 检查自 parentID 向上回溯是否形成环，以及节点自身所处深度
        var visited: Set<UUID> = [room.id]
        var cursor: UUID? = parentID
        var ancestorCount = 0

        while let currentID = cursor {
            if visited.contains(currentID) {
                throw HearthError.invalidInput(field: "上级空间", reason: "检测到循环空间引用，请重新选择上级空间。")
            }
            visited.insert(currentID)
            ancestorCount += 1
            if ancestorCount >= maxDepth {
                throw HearthError.invalidInput(
                    field: "空间层级",
                    reason: "家庭空间层级最多支持 \(maxDepth) 级，请调整归属层级。"
                )
            }
            cursor = roomMap[currentID]?.parentRoomID
        }

        // 检查将当前房间挂到新父级下后，其既有后代最大深度是否越界
        let descendantDepth = maxDescendantDepth(of: room.id, in: Array(roomMap.values))
        if ancestorCount + 1 + descendantDepth > maxDepth {
            throw HearthError.invalidInput(
                field: "空间层级",
                reason: "调整后包含子空间的总深度超出 \(maxDepth) 级上限。"
            )
        }
    }

    /// 【业务意图】：计算编辑指定房间时可供安全选作上级空间的候选房间列表（自动剔除自身、全部后代与已触及最大深度的节点）。
    /// 【边界条件】：新建时 `editingRoomID` 为 `nil`，返回所有深度小于 `maxDepth - 1` 的房间。
    /// 【副作用说明】：无副作用。
    public func availableParents(for editingRoomID: UUID?, in rooms: [RoomEntity]) -> [RoomEntity] {
        let sorted = rooms.sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) }
        let excludedSubtree: Set<UUID>
        let subtreeHeight: Int

        if let editingRoomID {
            excludedSubtree = descendantsAndSelf(of: editingRoomID, in: sorted)
            subtreeHeight = maxDescendantDepth(of: editingRoomID, in: sorted)
        } else {
            excludedSubtree = []
            subtreeHeight = 0
        }

        return sorted.filter { candidate in
            guard !excludedSubtree.contains(candidate.id) else { return false }
            let candidateDepth = depth(of: candidate.id, in: sorted)
            return candidateDepth + 1 + subtreeHeight < maxDepth
        }
    }

    /// 【业务意图】：将平铺房间数组按 `sortOrder` 与父子归属关系组织为稳定深度优先有序展示列表。
    /// 【边界条件】：若存在历史遗留悬空 `parentRoomID` 或意外环路，自动安全降级为顶级节点，确保所有房间均可展示。
    /// 【副作用说明】：无副作用。
    public func orderedHierarchyNodes(from rooms: [RoomEntity]) -> [RoomHierarchyNode] {
        let sorted = rooms.sorted {
            if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
            return $0.createdAt < $1.createdAt
        }
        let roomMap = Dictionary(uniqueKeysWithValues: sorted.map { ($0.id, $0) })

        var childrenByParent: [UUID?: [RoomEntity]] = [:]
        for room in sorted {
            let validParentID: UUID? = {
                guard let pid = room.parentRoomID, pid != room.id, roomMap[pid] != nil else {
                    return nil
                }
                return pid
            }()
            childrenByParent[validParentID, default: []].append(room)
        }

        var result: [RoomHierarchyNode] = []
        var visited: Set<UUID> = []

        func visit(room: RoomEntity, depth: Int, parentName: String?) {
            guard !visited.contains(room.id) else { return }
            visited.insert(room.id)
            let children = childrenByParent[room.id] ?? []
            result.append(
                RoomHierarchyNode(
                    room: room,
                    depth: depth,
                    parentName: parentName,
                    childCount: children.count
                )
            )
            for child in children {
                visit(room: child, depth: depth + 1, parentName: room.name)
            }
        }

        for root in childrenByParent[nil] ?? [] {
            visit(room: root, depth: 0, parentName: nil)
        }

        // 防御性兜底：若存在孤立环导致未被访问的节点，将其作为顶级节点追加保证不丢失展示
        for orphan in sorted where !visited.contains(orphan.id) {
            visit(room: orphan, depth: 0, parentName: nil)
        }

        return result
    }

    /// 【业务意图】：在删除目标房间前，计算需要被“平滑提升至祖父空间（或顶级空间）”的直接子房间更新列表。
    /// 【边界条件】：不会删除子房间本身，仅更新其 `parentRoomID` 与 `updatedAt`。
    /// 【副作用说明】：纯计算返回更新后的实体数组，由调用方持久化。
    public func reparentedChildren(
        deletingRoomID: UUID,
        in rooms: [RoomEntity],
        updatedAt: Date
    ) -> [RoomEntity] {
        guard let targetRoom = rooms.first(where: { $0.id == deletingRoomID }) else {
            return []
        }
        let promotedParentID = (targetRoom.parentRoomID == deletingRoomID) ? nil : targetRoom.parentRoomID
        return rooms.compactMap { room in
            guard room.parentRoomID == deletingRoomID else { return nil }
            var updated = room
            updated.parentRoomID = promotedParentID
            updated.updatedAt = updatedAt
            return updated
        }
    }

    /// 计算指定房间在现有列表中的祖先深度（根节点深度为 0）。
    public func depth(of roomID: UUID, in rooms: [RoomEntity]) -> Int {
        let roomMap = Dictionary(uniqueKeysWithValues: rooms.map { ($0.id, $0) })
        var visited: Set<UUID> = [roomID]
        var cursor = roomMap[roomID]?.parentRoomID
        var steps = 0
        while let pid = cursor, !visited.contains(pid), let parent = roomMap[pid] {
            visited.insert(pid)
            steps += 1
            cursor = parent.parentRoomID
        }
        return steps
    }

    /// 收集自身及全部后代节点集合（防循环引用）。
    private func descendantsAndSelf(of rootID: UUID, in rooms: [RoomEntity]) -> Set<UUID> {
        var result: Set<UUID> = [rootID]
        var queue: [UUID] = [rootID]
        while !queue.isEmpty {
            let current = queue.removeFirst()
            for child in rooms where child.parentRoomID == current && !result.contains(child.id) {
                result.insert(child.id)
                queue.append(child.id)
            }
        }
        return result
    }

    /// 计算以 `rootID` 为根的子树向下的最大相对深度（无子级时返回 0）。
    private func maxDescendantDepth(of rootID: UUID, in rooms: [RoomEntity]) -> Int {
        var visited: Set<UUID> = [rootID]
        func dfs(_ nodeID: UUID) -> Int {
            let children = rooms.filter { $0.parentRoomID == nodeID && !visited.contains($0.id) }
            guard !children.isEmpty else { return 0 }
            var best = 0
            for child in children {
                visited.insert(child.id)
                best = max(best, 1 + dfs(child.id))
            }
            return best
        }
        return dfs(rootID)
    }
}
