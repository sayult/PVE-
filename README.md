# PVE 六角战棋

当前范围：18×14 尖顶六角格地图 + 单位状态生存层 + weapons 数组 + WEGO 回合与路点规划。

## 地图

- 主路：A8–R8，贯穿地图东西
- 次级道路：K8–M1，从主路岔出通往地图北缘
- 林地：8 格
- 高地：5 格
- 建筑：5 栋，分布在主路两侧（北侧 H7/J7/L7，南侧 I9/M9）
- 其他格：偏橄榄色的战术地图底色

## 单位状态生存层

所有单位共用 `UnitState`（[unit_state.gd](scripts/core/unit_state.gd)），数据在 [data/units.json](data/units.json)。

| 字段 | 含义 |
| --- | --- |
| `id` / `name` | 唯一 ID、名称 |
| `category` | 兵种类别：`armor` 装甲、`infantry` 步兵 |
| `personnel` | 编制规模（当前可用兵力人数） |
| `affiliation` | 建制隶属 |
| `command_parent_id` | 直接上级单位 ID；空字符串表示无上级 |
| `suppression` | 压制值，0–100 |
| `battlefield_signature` | 战场识别特征值；UI 按 0–24 低、25–49 中、50–74 高、75+ 极高换算暴露等级 |
| `in_vehicle` | 是否位于载具内部 |
| `vehicle_id` | 关联载具的单位 ID；空字符串表示没有关联载具 |
| `weapons` | 武器数组，条目直接属于单位，不是子单位 |

通过 Autoload `UnitRegistry`（[unit_registry.gd](scripts/core/unit_registry.gd)）调用：

```gdscript
var unit := UnitRegistry.get_unit("infantry_blank_01")
var parent := UnitRegistry.command_parent_of("infantry_blank_01")
```

当前测试数据：

- `armor_blank_01`「空白装甲单位」：40 人，`armor`，45.0 特征值
- `infantry_blank_01`「空白步兵单位」：12 人，`infantry`，22.0 特征值，关联载具为 `armor_blank_01`

## weapons 数组

每个单位都有自己的 `weapons`；每件武器包含以下字段：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `id` | String | 武器 ID |
| `name` | String | 武器名称 |
| `range_power` | Dictionary | `close` / `mid` / `far` 三档，每档为 `[杀伤, 压制]` |
| `exposure_mult` | float | 对暴露目标倍率 |
| `firing_signature` | float | 开火暴露值 |
| `requires_deploy` | bool | 是否必须先展开 |
| `ammo` | String 或 int | 轻武器为 `"Normal"`，反坦克等特种武器为整数发数 |
| `scaling` | String | `"linear"` 或 `"crew_threshold"` |
| `min_crew` | int | 最低操作人数 |
| `module_bias` | Array[String] | 命中载具时优先损毁的模块列表 |

当前两套示例武器：

- 装甲单位：125 mm 滑膛炮（38 发）、7.62 mm 并列机枪、12.7 mm 高射机枪
- 步兵单位：5.45 mm 突击步枪、7.62 mm 通用机枪（需展开）、85 mm 反坦克火箭筒（4 发）

## WEGO 回合与路点

回合状态在 [wego_turn.gd](scripts/core/wego_turn.gd)，地图坐标反算与最短路径在 [hex_grid.gd](scripts/core/hex_grid.gd)，显示与输入在 [unit_overlay.gd](scripts/ui/unit_overlay.gd)。

- 一个大回合分为**计划阶段**和**执行阶段**；计划完成后必须点击左上角「锁定计划」，在确认框中确认后才会进入执行阶段。
- 一个回合代表 6 分钟（`TURN_SECONDS = 360.0`）。执行阶段在 HUD 上显示 00:00–06:00 的模拟时间；当前执行动画压缩为 6 秒播放。
- 执行完成后自动进入下一回合的计划阶段：单位位置更新到路径终点，路点清空，命令恢复为「待机」。
- 只有计划阶段可以修改路点、切换 WEGO 命令、上下车或切换支援请求。执行阶段面板按钮会变暗锁定，关闭叉仍可用。

### 命令类型

| 命令 | 是否移动类 | 路点 |
| --- | --- | --- |
| 待机 | 否 | 选择后会清空该单位的路点 |
| 防御 | 否 | 选择后会清空该单位的路点 |
| 机动 | 是 | 可设置路点 |
| 突击 | 是 | 可设置路点 |
| 撤退 | 是 | 可设置路点 |

右键给一个当前命令为待机/防御的单位添加第一个路点时，命令会自动切换为「机动」。移动类命令之间切换不会清空路点。

### 路点操作

- 左键点击单位算子：选中单位。
- 右键点击一个没有路点的地格：添加路点；最后一个添加的路点自动处于选中状态。
- 右键已有路点：先选中它；对已经选中的路点再按一次右键：撤销该路点。
- 路点按顺序编号，路线按「当前格 → 路点 1 → 路点 2 → …」绘制，选中单位的路线和路点高亮显示。
- 路点不能放在 HUD 或面板上，执行阶段和锁定确认框打开时不能编辑。

### 路线与锁定

- 每两个相邻导航点之间使用 A* 按「每格代价相同」计算最短路径；各段首尾拼接成完整执行路径。地形通行性、地形代价和单位速度尚未加入，因此地形在当前版本不改变路线。
- 锁定确认框会列出**所有单位**的：单位名称与 ID、当前命令类型、关键路点序列（最多展示前两个和最后一个）和当前估算路径格数。
- 确认框中「返回修改」或 `Esc` 回到计划；「确认锁定」进入执行阶段。
- 当前版本还没有移动速度/行动力上限：执行阶段会让单位走完整条已确认路径。单位速度、6 分钟内可移动距离和地形规则留待后续叠加。

## 单位标注与交互

[unit_overlay.gd](scripts/ui/unit_overlay.gd) 用 NATO APP-6 友军框绘制单位：装甲为椭圆，步兵为交叉线。

- 鼠标悬停在未选中的算子图标上：显示状态生存层详情。
- 左键点击算子：选中并打开底部紧凑半透明面板；点面板右上角「×」、点击空白地图或按 `Esc` 关闭。
- 面板左栏：单位名、人数条（标出武器 `min_crew` 刻度线）、压制值、暴露等级、WEGO 指令按钮（待机/防御/机动/突击/撤退）。
- 面板中栏：每件武器一条横条，只显示名称与关键状态（弹药、即用/需展开、开火暴露值）。
- 面板右栏：关联载具状态、一键上车/下车、火炮压制请求、CAS 请求按钮。
- 上下车会实际切换单位的 `in_vehicle`；火炮压制请求、CAS 请求仍是可切换的 UI 计划状态，不执行战斗结算。

测试放置：装甲单位从 `J10` 开始，步兵单位从 `K9` 开始。位置不属于状态生存层，只是 `main.gd` 中的演示常量。

## 启动

- 桌面快捷方式：`PVE六角战棋.lnk`
- 或双击 `启动游戏.bat`

## 结构

```text
project.godot
scenes/main.tscn                  唯一场景
scripts/main.gd                   地图绘制、布局与临时单位放置
scripts/core/hex_grid.gd          六角格几何、反算与最短路径
scripts/core/wego_turn.gd         WEGO 回合、命令、路点与执行路径
scripts/core/unit_state.gd        单位状态生存层与武器规范化
scripts/core/unit_registry.gd     全局单位注册表（Autoload）
scripts/ui/unit_overlay.gd        APP-6 标注、点选面板、回合 HUD、路点与锁定确认
data/grid.json                    网格参数
data/map.json                     地形、建筑剪影与道路
data/units.json                   单位状态与 weapons 数据
assets/branding/                  快捷方式图标
启动游戏.bat
```

## Git

远程仓库：<https://github.com/sayult/PVE-.git>

版本通过 Git 提交管理，不在项目目录里保存多份备份副本。
