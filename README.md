# PHO

一款以数理符号与物理直觉为舞台的 2D 独立 RPG（Godot 4.7.2）。

> 面对一道题、一个概念或一个世界，你可以直接把它们算穿，也可以停下来试着弄懂它。

---

## 当前版本：第 0 章《高树（数）》Demo

- **完整可玩第 0 章主线**：树根 → 下层 → 中层 → 树冠，含 4 条可自由探索的数学支线与培训机构商店「圆辅导」
- **双路径弹幕回合战斗**：
  - **暴算**：按节拍直接求解，推进硬核攻防
  - **寻思 / 理解**：与符号对话、摸清本质并收束战斗
  - **回忆**：使用碎片道具或装配解锁的函数改变战局
- **原创视听与演出**：全套原创文案、像素抖动片头插画、7 首无缝循环 BGM 与 18 组复古 SFX
- **章节衔接**：通关第 0 章后进入第 1 章《惯性牢笼》入口（当前为 Demo 致谢占位场景，第 1 章开发中）

---

## 下载游玩（Windows x64）

1. 前往 [Releases](https://github.com/wild-stove/PHO/releases) 下载最新版本的 `PHO_Lv0_Demo_Win64.zip`
2. 解压后确保 `PHO.exe` 与 `PHO.pck` 位于同一目录
3. 双击 `PHO.exe` 开始游玩

---

## 操作说明

| 操作 | 键盘 | 说明 |
| --- | --- | --- |
| 移动 / 跳跃 | `W` `A` `S` `D` 或方向键 | 横版探索 / 战斗内奇点闪避 |
| 交互 / 调查 / 存档 | `E` | 调查路牌与物件、触发存档、进入商店与事件 |
| 确认 | `Enter` / `Space` / `J` | 菜单确认、推进对话 |
| 取消 / 菜单 | `Esc` / `K` | 返回上级、大世界打开系统菜单 |
| 状态与背包 | `Q` | 查看血量、等级、机构卷、碎片与函数装备 |
| 调试终端 | `` ` ``（`~` 键） | 打开内嵌 `cmd.exe` 风格 CLI 控制台（输入 `help` 查看命令） |

---

## 从源码运行

- **引擎版本**：Godot Engine `4.7.2-stable`（Forward+ / D3D12）
- **运行步骤**：
  1. 克隆仓库：
     ```bash
     git clone https://github.com/wild-stove/PHO.git
     ```
  2. 使用 Godot 4.7.2 打开 `PHOrpg/project.godot`
  3. 按 `F5` 运行主场景 `res://scenes/main.tscn`

---

## 目录结构

```text
PHO/
├── PHOrpg/                     # Godot 4.7.2 游戏工程
│   ├── art/                    # 片头插画等美术资源
│   ├── audio/                  # BGM (.ogg) 与 SFX (.wav)
│   ├── battle/                 # 战斗系统、弹幕编排与剧情舞台
│   ├── core/                   # 音频、存档进度、背包与全局状态
│   ├── data/                   # 地图注册表、NPC/物品/弹幕配置与近景配色
│   ├── glyph/                  # 字符画网格与 NPC 动态视觉
│   ├── maps/                   # 第 0 章全套地图与第 1 章入口占位图
│   ├── movement/               # 物理与移动模型（横版 / Top-Down）
│   ├── overworld/              # 大世界交互、传送门、存档点与远近景
│   └── ui/                     # 菜单、对话条、商店、设置与内嵌 CLI 控制台
├── PHO/                        # 设计文档与各章文案定稿
├── LICENSE                     # 双许可协议
└── THIRD_PARTY_LICENSES.txt    # 第三方开源组件与字体声明
```

---

## 许可证

本项目采用 **代码与创意资产双许可**：

- **源代码**（`*.gd`、`*.tscn`、`*.tres`、工程配置等）：[MIT License](LICENSE)
- **创意资产**（`PHO/` 文案设计、游戏内对话文本、美术、音乐与音效）：[CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)（署名-非商业性使用-相同方式共享）
- **第三方组件**：详见 [THIRD_PARTY_LICENSES.txt](THIRD_PARTY_LICENSES.txt)（Godot Engine MIT、Noto Sans SC SIL OFL 1.1、ACE-Step 1.5 MIT）
