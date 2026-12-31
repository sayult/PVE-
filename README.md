# PVE 六角战棋

当前范围：18×14 尖顶六角格地图 + 单位状态生存层原型。

## 地图

- 主路：A8–R8，贯穿地图东西
- 次级道路：K8–M1，从主路岔出通往地图北缘
- 林地：8 格
- 高地：5 格
- 建筑：5 栋，分布在主路两侧（北侧 H7/J7/L7，南侧 I9/M9）
- 其他格：偏橄榄色的战术地图底色

建筑剪影按米制尺寸绘制，全部为水平/垂直的正交轮廓，默认与主路平行。

## 单位状态生存层

所有单位共用 `UnitState`（[unit_state.gd](scripts/core/unit_state.gd)），数据在 [data/units.json](data/units.json)。

| 字段 | 含义 |
| --- | --- |
| `id` | 唯一 ID |
| `name` | 单位名称 |
| `category` | 兵种类别，例如 `armor` |
| `personnel` | 编制规模（当前可用兵力人数） |
| `affiliation` | 建制隶属 |
| `command_parent_id` | 直接上级单位 ID；空字符串表示无上级 |
| `suppression` | 压制值，0–100 |
| `battlefield_signature` | 战场识别特征值 |
| `in_vehicle` | 是否位于载具内部 |

游戏通过 Autoload `UnitRegistry`（[unit_registry.gd](scripts/core/unit_registry.gd)）调用全部单位：

```gdscript
var unit := UnitRegistry.get_unit("armor_blank_01")
var parent := UnitRegistry.command_parent_of("armor_blank_01")
```

当前只有一条测试数据：`armor_blank_01`「空白装甲单位」，兵种类别 `armor`。单位位置不属于状态生存层；测试用的 J10 放置是 `main.gd` 里的临时演示常量。

## APP-6 标注与悬停

单位由 [unit_overlay.gd](scripts/ui/unit_overlay.gd) 绘制为 NATO APP-6 友军装甲符号（蓝色矩形框 + 装甲椭圆）。鼠标移到算子图标上会显示状态生存层详情，并切换为手形光标。目前没有武器、装甲、移动力等属性，也没有战斗规则。

## 启动

- 桌面快捷方式：`PVE六角战棋.lnk`
- 或双击 `启动游戏.bat`

## 数据

- `data/grid.json`：列数、行数、六角格对边距
- `data/map.json`：地形格位、建筑剪影尺寸、道路路径
- `data/units.json`：单位状态生存层数据

## 结构

```text
project.godot
scenes/main.tscn                  唯一场景
scripts/main.gd                   地图绘制与布局
scripts/core/hex_grid.gd          六角格几何
scripts/core/unit_state.gd        单位状态生存层（可复用）
scripts/core/unit_registry.gd     全局单位注册表（Autoload）
scripts/ui/unit_overlay.gd        APP-6 标注、鼠标悬停与详情
data/grid.json                    网格参数
data/map.json                     地形、建筑剪影与道路
data/units.json                   单位数据
assets/branding/                  快捷方式图标
启动游戏.bat
```

## Git

远程仓库：<https://github.com/sayult/PVE-.git>

版本通过 Git 提交管理，不在项目目录里保存多份备份副本。
