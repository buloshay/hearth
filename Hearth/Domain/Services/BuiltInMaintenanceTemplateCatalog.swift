import Foundation

/// 【职责说明】：内置中国家庭高频维保标准模板目录，预置 26 套覆盖家电、厨卫、车辆、房屋设备、绿植与安防的标准方案。
/// 【设计模式】：原型目录工厂 (Catalog Prototype Factory)。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)，模板数据全声明式定义，零 UI 或持久化耦合。
public enum BuiltInMaintenanceTemplateCatalog {
    /// 内置模板固定 UUID 命名空间（保证首次初始化幂等与重置恢复精准识别）。
    public static func builtInID(index: Int) -> UUID {
        let suffix = String(format: "%012d", index)
        return UUID(uuidString: "60000000-0000-4000-8000-\(suffix)")!
    }

    /// 【业务意图】：生成全部 26 个内置标准维保模板实体。
    /// 【边界条件】：每个模板均含明确周期、预计工时、提示文案、所需工具/耗材及可执行步骤清单。
    /// 【副作用说明】：纯内存构建，无磁盘或数据库副作用。
    public static func makeTemplates(referenceDate: Date = Date(timeIntervalSince1970: 1_765_000_000)) -> [MaintenanceTemplateEntity] {
        struct BlueprintSpec {
            let index: Int
            let code: String
            let title: String
            let category: MaintenanceCategory
            let unit: RecurrenceUnit
            let interval: Int
            let duration: Int
            let leadDays: Int
            let guidance: String
            let tools: [String]
            let steps: [String]
            let assets: [AssetCategory]
        }

        let specs: [BlueprintSpec] = [
            // 一、家电保养（6）
            BlueprintSpec(
                index: 1,
                code: "TPL-AC-COIL",
                title: "空调/风管机回风口滤网清洗",
                category: .appliance,
                unit: .months,
                interval: 3,
                duration: 25,
                leadDays: 7,
                guidance: "换季开机前务必清理防尘网与表冷器表面浮尘，水洗后需彻底阴干再装回以免滋生霉味。",
                tools: ["家用吸尘器", "软毛刷", "中性空调清洗剂", "超细纤维抹布"],
                steps: ["断开空调电源或空开", "开启回风百叶抽出尼龙滤网", "吸尘后用清水及中性洗涤剂冲洗", "阴干复位并试机检查出风异味"],
                assets: [.homeSystem, .appliance]
            ),
            BlueprintSpec(
                index: 2,
                code: "TPL-WM-TUB",
                title: "滚筒洗衣机筒自洁与门封清污",
                category: .appliance,
                unit: .months,
                interval: 1,
                duration: 60,
                leadDays: 3,
                guidance: "潮湿门封褶皱最易积攒皂垢霉斑，定期 60℃~90℃ 高温筒自洁可防止衣物二次污染。",
                tools: ["过碳酸钠/洗衣机槽清洁剂", "旧牙刷", "吸水干布", "接水浅盘"],
                steps: ["擦拭门圈橡胶褶皱内积水与绒毛", "打开右下角排污口放余水并清理异物", "投入槽清洁剂并运行高温筒自洁程序", "程序结束后敞开门盖通风干燥"],
                assets: [.appliance]
            ),
            BlueprintSpec(
                index: 3,
                code: "TPL-WD-LINT",
                title: "热泵烘干机绒毛网与冷凝器清理",
                category: .appliance,
                unit: .weeks,
                interval: 4,
                duration: 20,
                leadDays: 3,
                guidance: "冷凝器翅片堵塞会显著拉长烘干时间并升高能耗，清理翅片时须顺纹理轻刷避免倒伏。",
                tools: ["冷凝器专用软毛刷", "吸尘器扁吸头", "备用过滤海绵"],
                steps: ["取出门框双层绒毛网清除棉絮", "打开底部冷凝器检修仓锁扣", "刷除表层绒毛并冲洗海绵滤垫", "滤垫完全干透后装回并锁定仓门"],
                assets: [.appliance]
            ),
            BlueprintSpec(
                index: 4,
                code: "TPL-FRIDGE-COIL",
                title: "冰箱散热格栅除尘与门封条养护",
                category: .appliance,
                unit: .months,
                interval: 6,
                duration: 30,
                leadDays: 7,
                guidance: "散热格栅积灰过多会导致压缩机持续高负荷运转，门封条老化可用热毛巾敷软恢复贴合。",
                tools: ["长柄除尘刷", "吸尘器", "温和苏打水", "干抹布"],
                steps: ["检查门封条吸力并擦拭油污", "拔下插头或清理底部/背部散热格栅灰尘", "疏通冷藏室后壁冷凝水排水孔", "清理陈旧冷冻食材并复位通电"],
                assets: [.appliance]
            ),
            BlueprintSpec(
                index: 5,
                code: "TPL-COF-DESCALE",
                title: "咖啡机热块与冲煮头除垢保养",
                category: .appliance,
                unit: .months,
                interval: 2,
                duration: 35,
                leadDays: 5,
                guidance: "水垢会堵塞电磁阀与热块细管导致萃取温度偏低，请务必使用食品级柠檬酸或原厂除垢片。",
                tools: ["食品级除垢片/粉", "反冲洗盲碗", "软毛冲煮头刷", "接水容器(≥1L)"],
                steps: ["按比例在水箱溶解除垢剂", "装入反冲洗盲碗运行除垢与冲煮程序", "拆下分水网浸泡洗去咖啡油脂", "换纯净水冲洗管路 2 遍确认无酸味"],
                assets: [.appliance]
            ),
            BlueprintSpec(
                index: 6,
                code: "TPL-VAC-BRUSH",
                title: "扫拖机器人滚刷、边刷与 HEPA 清理",
                category: .appliance,
                unit: .months,
                interval: 2,
                duration: 20,
                leadDays: 3,
                guidance: "滚刷两端轴承缠绕长发会烧毁电机，清理传感器窗时仅用干布擦拭切勿喷水。",
                tools: ["随附清理刀片小刷", "备用 HEPA 滤芯", "干湿抹布"],
                steps: ["倒空尘盒并拍净或更换 HEPA 滤芯", "拆下主滚刷割除两端缠绕毛发", "擦拭悬崖传感器、LDS 雷达窗与充电触点", "清洗基站清洗盘滤网并检查清水/污水箱密封圈"],
                assets: [.appliance]
            ),

            // 二、厨卫设备（6）
            BlueprintSpec(
                index: 7,
                code: "TPL-RO-PPC",
                title: "厨下净水器一级 PPC 复合滤芯更换",
                category: .kitchenBath,
                unit: .months,
                interval: 6,
                duration: 20,
                leadDays: 7,
                guidance: "更换前务必关闭进水三通并打开鹅颈龙头泄压，否则带压拧芯易溅水或损坏密封圈。",
                tools: ["适配 PPC 复合滤芯", "TDS 检测笔", "干毛巾", "接水盆"],
                steps: ["关闭厨下三通进水球阀与电源", "打开净水龙头排空管路余压", "旋下旧 PPC 滤芯并擦净滤瓶接口", "装入新滤芯复位寿命计时并放水冲洗 5 分钟后测 TDS"],
                assets: [.homeSystem, .appliance]
            ),
            BlueprintSpec(
                index: 8,
                code: "TPL-RO-MEMBRANE",
                title: "厨下 RO 反渗透膜深度更换",
                category: .kitchenBath,
                unit: .years,
                interval: 2,
                duration: 30,
                leadDays: 14,
                guidance: "RO 膜出厂带有湿式保护液，更换完成后前 20 分钟制水须彻底排放不可直接饮用。",
                tools: ["原厂规格 RO 反渗透膜", "硅脂润滑剂（可选）", "TDS 检测笔", "接水盆"],
                steps: ["断电断水并打开龙头泄压", "拆开 RO 膜壳取出旧膜并检查双 O 型圈", "涂抹少许食品级硅脂后推入新 RO 膜到底", "通水冲洗 20 分钟至 TDS 降至 25 以下并重置滤芯计数"],
                assets: [.homeSystem]
            ),
            BlueprintSpec(
                index: 9,
                code: "TPL-HOOD-CLEAN",
                title: "抽油烟机油网、油杯与叶轮除油",
                category: .kitchenBath,
                unit: .quarters,
                interval: 1,
                duration: 45,
                leadDays: 7,
                guidance: "长期积油会降低吸力且存在高温滴油隐患；喷洒强力除油剂时避开电机线圈与触控主板。",
                tools: ["厨房重油污清洗剂", "耐油手套", "百洁布", "一次性油杯垫"],
                steps: ["拔掉电源插头并铺好灶台防污纸", "拆下油杯与导烟板/金属滤网温水浸泡除油", "擦拭烟机内腔与进风口蜗壳边缘油泥", "擦干装回全部部件并垫入新吸油棉"],
                assets: [.appliance, .homeSystem]
            ),
            BlueprintSpec(
                index: 10,
                code: "TPL-GAS-SAFE",
                title: "燃气热水器烟道与进水滤网安全巡检",
                category: .kitchenBath,
                unit: .years,
                interval: 1,
                duration: 25,
                leadDays: 14,
                guidance: "燃气设备安全高于一切，发现波纹管老化龟裂或排烟管接口松动须立即联系持证人员处置。",
                tools: ["洗洁精肥皂水(检漏)", "尖嘴钳", "毛刷", "手电筒"],
                steps: ["目视检查室外排烟管伸出角度及卡箍是否稳固", "毛刷涂抹肥皂水检测燃气接头是否冒气泡", "关闭冷水角阀拆下进水过滤网清除泥沙水垢", "开机测试各水龙头点火速度与恒温稳定性"],
                assets: [.appliance, .homeSystem]
            ),
            BlueprintSpec(
                index: 11,
                code: "TPL-EWH-ANODE",
                title: "储水式电热水器镁棒检查与内胆排污",
                category: .kitchenBath,
                unit: .years,
                interval: 1,
                duration: 50,
                leadDays: 14,
                guidance: "镁棒消耗殆尽后水垢会加速腐蚀内胆与加热管，操作排污前务必先彻底断电并等待水温降至常温。",
                tools: ["适配尺寸镁棒", "套筒扳手", "导流软管", "接水桶"],
                steps: ["拔掉电源插头等待水温冷却至 40℃ 以下", "关闭冷水进水阀并打开花洒热水端泄压", "拧开底部排污口排空泥沙并取出检测镁棒", "消耗超 2/3 时更换新镁棒并重新注满水后再通电"],
                assets: [.appliance, .homeSystem]
            ),
            BlueprintSpec(
                index: 12,
                code: "TPL-SHOWER-DESCALE",
                title: "恒温花洒出水孔与水龙头起泡器除垢",
                category: .kitchenBath,
                unit: .months,
                interval: 1,
                duration: 15,
                leadDays: 3,
                guidance: "勿用钢丝球刮擦电镀层，可拆起泡器建议用白醋或柠檬酸浸泡 15 分钟即可溶解水垢。",
                tools: ["食品级柠檬酸或白醋", "起泡器拆卸扳手", "超细纤维擦拭布"],
                steps: ["手搓清理花洒硅胶颗粒上的钙化水垢", "拧下台盆与厨房龙头起泡器放入除垢液浸泡", "活动恒温阀芯旋钮防止冷热水单向阀卡滞", "冲洗装回并用干布擦亮金属表面水渍"],
                assets: [.homeSystem]
            ),

            // 三、出行车辆（4）
            BlueprintSpec(
                index: 13,
                code: "TPL-CAR-OIL",
                title: "乘用车常规保养（机油机滤检查/更换）",
                category: .vehicle,
                unit: .months,
                interval: 6,
                duration: 90,
                leadDays: 14,
                guidance: "全合成机油通常 6 个月或 8000~10000 公里取先到者为准；电车则重点检查减速器油与底盘护板。",
                tools: ["符合标号机油与机滤", "保养手册", "胎压计"],
                steps: ["记录当前表显总里程并核对上次保养工单", "更换机油、机油滤清器与放油螺栓垫片", "顺带检查刹车片厚度、防冻液与玻璃水液位", "归零仪表保养提醒并保存结算工单"],
                assets: [.vehicle]
            ),
            BlueprintSpec(
                index: 14,
                code: "TPL-CAR-FILTER",
                title: "车辆空调滤芯与发动机空滤更换",
                category: .vehicle,
                unit: .years,
                interval: 1,
                duration: 25,
                leadDays: 7,
                guidance: "雾霾高发或柳絮季节可缩短至半年更换，安装空调滤芯时注意确认侧面 `AIR FLOW` 箭头朝向。",
                tools: ["适配活性炭空调滤芯", "发动机空气滤芯", "十字螺丝刀（视车型）"],
                steps: ["打开副驾手套箱卡扣取出旧空调滤芯", "清理风道落叶并按气流方向装入新滤芯", "打开机舱空滤盒盖吹净灰尘并更换空气滤芯", "开启外循环最大风量测试出风无异味"],
                assets: [.vehicle]
            ),
            BlueprintSpec(
                index: 15,
                code: "TPL-CAR-TIRE",
                title: "车胎气压、花纹磨损与雨刮片点检",
                category: .vehicle,
                unit: .quarters,
                interval: 1,
                duration: 20,
                leadDays: 5,
                guidance: "冷胎状态下测量胎压最准确；夏季暴晒与冬季寒潮前后气压波动大，建议同步补气至门框铭牌值。",
                tools: ["数显便携充气泵", "胎纹深度尺/硬币", "玻璃水", "备用雨刮胶条"],
                steps: ["冷车测量四轮及备胎气压并补齐标准值", "检查胎面磨损指示块及胎侧有无鼓包扎钉", "擦拭雨刮胶条并喷水测试刮水是否留水痕", "加注冰点适配当前季节的玻璃清洗液"],
                assets: [.vehicle]
            ),
            BlueprintSpec(
                index: 16,
                code: "TPL-CAR-INSPECT",
                title: "车辆年检申领与商业险/交强险续期",
                category: .vehicle,
                unit: .years,
                interval: 1,
                duration: 40,
                leadDays: 30,
                guidance: "10 年内非营运小客车每 2 年申领一次免检标志（第 6、10 年需上线检测），提前核对违章记录避免逾期。",
                tools: ["交管12123 App", "行驶证", "往年保单对照表"],
                steps: ["查询处理名下未缴清的交通违法记录", "比价并确认交强险及商业三者/车损险续保", "通过交管12123或检测站完成年度检验合格标志申领", "将电子保单与年检标存入家庭档案"],
                assets: [.vehicle]
            ),

            // 四、房屋设施（4）
            BlueprintSpec(
                index: 17,
                code: "TPL-FA-HEPA",
                title: "全屋新风系统初效清洗与 H13 滤网更换",
                category: .homeInfra,
                unit: .months,
                interval: 6,
                duration: 30,
                leadDays: 10,
                guidance: "新风滤网长期未换会导致静压升高、风量锐减甚至机身啸叫，更换时需确保密封海绵圈完整。",
                tools: ["原厂 H13 高效 HEPA 滤网", "中效滤网（如需）", "吸尘器", "人字梯"],
                steps: ["长按控制面板关闭新风主机并断电", "打开检修侧板取出初效粗滤水洗阴干", "抽出旧 HEPA 滤网并吸除仓内积灰", "沿箭头方向推入新滤网并在面板复位滤网计时"],
                assets: [.homeSystem]
            ),
            BlueprintSpec(
                index: 18,
                code: "TPL-FLOOR-HEAT",
                title: "采暖季前地暖分水器排气与过滤网清洗",
                category: .homeInfra,
                unit: .years,
                interval: 1,
                duration: 40,
                leadDays: 14,
                guidance: "打开 Y 型过滤器前需同时关闭供回水总阀并用毛巾兜住下方阀门接口，排气至水流连续无气泡即可。",
                tools: ["活口扳手", "透明排气软管", "接水盆", "牙刷"],
                steps: ["关闭壁挂炉及分水器供回水总阀", "拧开主管道 Y 型过滤器清洗不锈钢滤网", "连接排气软管逐路对分水器支路放气至水流畅通", "检查系统压力维持在 1.2~1.5 bar 后试运行升温"],
                assets: [.homeSystem]
            ),
            BlueprintSpec(
                index: 19,
                code: "TPL-PRE-FILTER",
                title: "全屋前置过滤器反冲洗排污",
                category: .homeInfra,
                unit: .months,
                interval: 1,
                duration: 10,
                leadDays: 3,
                guidance: "反冲洗时保持排污球阀开启 30~45 秒并正反拨动刮洗旋钮 2 圈，能有效延长后端净水器滤芯寿命。",
                tools: ["水桶或直通地漏软管", "照明手电"],
                steps: ["确认底部排污管已对准地漏或水桶", "打开底部反冲洗球阀放水 30 秒", "旋转刮洗环正反两圈刮除不锈钢网表面泥沙", "关闭排污阀观察压力表恢复正常静压"],
                assets: [.homeSystem]
            ),
            BlueprintSpec(
                index: 20,
                code: "TPL-WINDOW-LUBE",
                title: "门窗五金铰链润滑与阳台排水孔疏通",
                category: .homeInfra,
                unit: .months,
                interval: 6,
                duration: 30,
                leadDays: 7,
                guidance: "断桥铝窗五金禁用食用油润滑以免黏附灰尘发黑，应选用透明硅基或 WD-40 干式润滑剂。",
                tools: ["五金硅基润滑喷剂", "细铁丝或毛刷", "吸尘器扁嘴"],
                steps: ["吸除门窗滑轨槽内沙粒与落叶", "疏通窗框外侧底部隐藏排水孔确保雨季不倒灌", "向执手锁点、合页与滑撑活动关节喷涂润滑剂", "检查橡胶密封条是否脱槽并测试锁闭阻尼"],
                assets: [.homeSystem, .furniture]
            ),

            // 五、绿植园艺（3）
            BlueprintSpec(
                index: 21,
                code: "TPL-PLANT-WATER",
                title: "室内观叶绿植浇灌与叶面喷雾除尘",
                category: .botanical,
                unit: .days,
                interval: 5,
                duration: 15,
                leadDays: 1,
                guidance: "遵循「见干见湿」原则，手指探入表土 2~3 厘米仍湿润则顺延两天，避免盆底长期积水烂根。",
                tools: ["长嘴浇水壶", "细腻喷雾瓶", "土壤湿度计/竹签"],
                steps: ["用竹签或手指探测盆土表层干湿程度", "沿盆边慢浇透水直至托盘微渗并倒掉多余积水", "用湿软布擦去龟背竹/琴叶榕大叶片表面浮尘", "检查叶背是否有红蜘蛛或介壳虫迹象"],
                assets: [.botanical]
            ),
            BlueprintSpec(
                index: 22,
                code: "TPL-PLANT-FERT",
                title: "阳台盆栽生长期追肥与表土疏松",
                category: .botanical,
                unit: .months,
                interval: 1,
                duration: 20,
                leadDays: 3,
                guidance: "薄肥勤施，严寒与盛夏 35℃ 以上休眠期停用浓肥以免烧根。",
                tools: ["氮磷钾均衡缓释肥/营养液", "小园艺铲", "修枝剪"],
                steps: ["用小耙轻轻疏松表层板结土壤 2 厘米", "按说明沿盆缘埋入缓释肥颗粒或兑水浇灌营养液", "剪除发黄枯萎老叶减少养分消耗", "转动花盆 180° 让植株受光均匀"],
                assets: [.botanical]
            ),
            BlueprintSpec(
                index: 23,
                code: "TPL-PLANT-PRUNE",
                title: "花木修枝整形、病虫害排查与换盆评估",
                category: .botanical,
                unit: .quarters,
                interval: 1,
                duration: 35,
                leadDays: 7,
                guidance: "修枝剪使用前后请用 75% 酒精棉片擦拭刀刃，防止植株间交叉传播真菌病害。",
                tools: ["锋利园艺修枝剪", "75% 酒精棉片", "多菌灵/杀虫剂（按需）"],
                steps: ["用酒精消毒剪刀刀片", "疏剪徒长枝、交叉枝与过密内膛枝", "检查盆底排水孔是否已有大量根系钻出", "清理枯枝落叶保持阳台通风透光"],
                assets: [.botanical]
            ),

            // 六、安防应急（3）
            BlueprintSpec(
                index: 24,
                code: "TPL-SMOKE-BAT",
                title: "烟雾与可燃气体报警器自检及电池更换",
                category: .safety,
                unit: .months,
                interval: 6,
                duration: 15,
                leadDays: 7,
                guidance: "即使报警器未发出低电滴滴声，也应每半年按下 `TEST` 键测试蜂鸣与网关推送是否正常。",
                tools: ["对应型号锂电池/9V电池", "吸尘器软刷头", "稳固凳子"],
                steps: ["长按报警器 TEST 测试键 3 秒确认高分贝蜂鸣响起", "同步检查手机网关 App 是否收到测试告警", "吸除进烟孔周圈积灰防止误报或灵敏度下降", "电压偏低或满一年直接更换全新电池"],
                assets: [.homeSystem, .tool]
            ),
            BlueprintSpec(
                index: 25,
                code: "TPL-FIRE-EXT",
                title: "家用灭火器压力表与消防毯点检",
                category: .safety,
                unit: .months,
                interval: 6,
                duration: 10,
                leadDays: 7,
                guidance: "压力表指针必须在绿色有效区间内；若指针掉入红区或瓶身锈蚀变形，须立即更换或送检。",
                tools: ["干抹布", "核对铭牌有效期"],
                steps: ["核对压力表指针是否稳居绿色区域正中", "检查铅封、保险销是否完好无脱落", "轻摇干粉灭火器倒置 2~3 次防止干粉结块", "确认灭火毯与逃生手电放置在取用顺手位置"],
                assets: [.tool, .homeSystem]
            ),
            BlueprintSpec(
                index: 26,
                code: "TPL-MED-KIT",
                title: "家庭应急医药箱耗材效期与工具巡检",
                category: .safety,
                unit: .quarters,
                interval: 1,
                duration: 20,
                leadDays: 7,
                guidance: "碘伏棉棒、退烧药、无菌纱布拆封或临近效期需及时剔除，强光手电与应急哨定期试亮。",
                tools: ["新效期常备药品与敷料", "密封收纳袋", "备用 AA/AAA 电池"],
                steps: ["逐盒核对退烧药、外伤药膏与消毒棉片有效期", "将过期或变质药品集中投递至社区回收箱", "检查体温计电量与应急手电、哨子可用性", "补齐创可贴、无菌纱布与一次性手套库存"],
                assets: [.tool, .other]
            )
        ]

        return specs.map { spec in
            MaintenanceTemplateEntity(
                id: builtInID(index: spec.index),
                code: spec.code,
                title: spec.title,
                category: spec.category,
                defaultRecurrenceRule: MaintenanceRecurrenceRule(unit: spec.unit, interval: spec.interval),
                estimatedDurationMinutes: spec.duration,
                reminderLeadDays: spec.leadDays,
                guidanceNote: spec.guidance,
                requiredToolsAndConsumables: spec.tools,
                checklistSteps: spec.steps,
                suggestedAssetCategories: spec.assets,
                isBuiltIn: true,
                isEnabled: true,
                createdAt: referenceDate,
                updatedAt: referenceDate
            )
        }
    }

    /// 【业务意图】：根据指定资产大类从已启用模板中筛选最匹配的推荐维保方案。
    /// 【边界条件】：仅返回 `isEnabled == true` 的模板；若无精确大类匹配则返回通用排名前 6 项。
    /// 【副作用说明】：纯内存过滤，无副作用。
    public static func recommendedTemplates(
        for assetCategory: AssetCategory,
        from templates: [MaintenanceTemplateEntity]
    ) -> [MaintenanceTemplateEntity] {
        let enabled = templates.filter(\.isEnabled)
        let matched = enabled.filter { $0.suggestedAssetCategories.contains(assetCategory) }
        return matched.isEmpty ? Array(enabled.prefix(6)) : matched
    }
}
