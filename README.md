# PVE 六角战棋

当前范围：18×14 尖顶六角格地图 + 单位状态生存层 + weapons 数组 + 单位点选面板。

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

以上数值是初始可用数据，具体平衡由后续 WEGO 规则吸收，不在 UI 里写死。

## 单位标注与交互

[unit_overlay.gd](scripts/ui/unit_overlay.gd) 用 NATO APP-6 友军框绘制单位：装甲为椭圆，步兵为交叉线。

- 鼠标悬停在未选中的算子图标上：显示状态生存层详情。
- 左键点击算子：选中并打开底部紧凑半透明面板；点击空白地图或按 `Esc` 关闭。
- 面板左栏：单位名、人数条（标出武器 `min_crew` 刻度线）、压制值、暴露等级、WEGO 指令按钮（待机/防御/机动/突击/撤退）。
- 面板中栏：每件武器一条横条，只显示名称与关键状态（弹药、即用/需展开、开火暴露值）。
- 面板右栏：关联载具状态、一键上车/下车、火炮压制请求、CAS 请求按钮。
- 上下车会实际切换单位的 `in_vehicle`；WEGO 指令和支援请求目前只是可切换的 UI 计划状态，不执行战斗结算。

测试放置：装甲单位在 `J10`，步兵单位在 `K9`。位置不属于状态生存层，只是 `main.gd` 中的演示常量。

## 启动

- 桌面快捷方式：`PVE六角战棋.lnk`
- 或双击 `启动游戏.bat`

## 结构

```text
project.godot
scenes/main.tscn                  唯一场景
scripts/main.gd                   地图绘制、布局与临时单位放置
scripts/core/hex_grid.gd          六角格几何
scripts/core/unit_state.gd        单位状态生存层与武器规范化
scripts/core/unit_registry.gd     全局单位注册表（Autoload）
scripts/ui/unit_overlay.gd        APP-6 标注、悬停详情、点选面板与按钮
data/grid.json                    网格参数
data/map.json                     地形、建筑剪影与道路
data/units.json                   单位状态与 weapons 数据
assets/branding/                  快捷方式图标
启动游戏.bat
```

## Git

远程仓库：<https://github.com/sayult/PVE-.git>

版本通过 Git 提交管理，不在项目目录里保存多份备份副本。
