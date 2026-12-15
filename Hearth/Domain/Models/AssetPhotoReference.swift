import Foundation

/// 【职责说明】：资产实物照片引用值对象，记录原图与缩略图在沙盒中的受控相对路径、图注与展示序号。
/// 【设计模式】：值对象模式 (Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，不持有任何 UIKit 图片对象，保证跨并发域传输安全。
public struct AssetPhotoReference: Identifiable, Hashable, Codable, Sendable {
    /// 照片全局唯一标识。
    public let id: UUID
    /// 原图文件在照片沙盒根目录下的受控相对路径。
    public var relativeStoragePath: String
    /// 缩略图文件在照片沙盒根目录下的受控相对路径。
    public var thumbnailRelativePath: String
    /// 用户补充的拍摄图注（例如“机身背面铭牌 S/N”）。
    public var caption: String
    /// 图集展示排序权重（升序，序号 0 默认作为封面图）。
    public var sortOrder: Int
    /// 原图文件字节大小。
    public var byteSize: Int64
    /// 照片录入时间戳。
    public let createdAt: Date

    /// 【业务意图】：构造一条不可变标识的资产实物照片引用记录。
    /// 【边界条件】：`sortOrder` 与 `byteSize` 钳位为非负整数。
    /// 【副作用说明】：纯内存值类型构造，无磁盘 I/O。
    public init(
        id: UUID = UUID(),
        relativeStoragePath: String,
        thumbnailRelativePath: String,
        caption: String = "",
        sortOrder: Int = 0,
        byteSize: Int64 = 0,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.relativeStoragePath = relativeStoragePath
        self.thumbnailRelativePath = thumbnailRelativePath
        self.caption = caption
        self.sortOrder = max(0, sortOrder)
        self.byteSize = max(0, byteSize)
        self.createdAt = createdAt
    }
}
