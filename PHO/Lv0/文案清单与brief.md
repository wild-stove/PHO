# 第 0 章《高树（数）》全套文案创作 Brief（交接给 Claude）

> **核心调性**（详见 `PHO/Lv0/style.md` 与 `PHO/Lv0/Lv0.txt`）：
> - **内行人认可，外行人能玩**：不教物理/高数，用数学与物理竞赛牲的青春体验、失眠感、自嘲黑话做氛围；
> - 战斗中可走 **理解线**（寻思 → 理解，温柔共情）或 **暴算线**（强行算穿，冷硬高效），最终影响路线与演出气质；
> - **允许突破旧模板**：
>   - 开头演出**不限 3 画面**，按叙事节奏自由定分镜数；
>   - **开头之前新增「给角色起名」环节**（致敬 *Undertale*，支持若干有趣彩蛋名字反应，如 `Σ` / `∫` / `∂` / `0` / `∞` / `i` / `x` / `Frisk` / `Chara` / `Newton` / `Euler` / `PHO` 等）；
>   - **死亡界面**由你评估是否需要文案（参考 UT / Deltarune / OMORI：可极简一句留白、或按死亡次数/死因变化、或仅留「重新开始」）；
>   - **战斗内「寻思」选项不限 2 个**（可 2~4 个，允许多正确/趣味错误/逐回合推进），**战斗前后允许插入短剧情演出**，**`StoryStage` 剧情段数也可按需要增减**。

---

## 一、全章需要覆盖的文案槽位总表

### 1. 角色起名（新游戏 → 片头之前，致敬 UT）
- 起名界面引导语、确认语、特殊彩蛋名字的即时吐槽/反应（8~15 个数学/物理/竞赛/UT 梗名字）。

### 2. 开场演出（Intro Cutscene，不限 3 画面）
- 玩家进入第 0 章《高树（数）》前的开场分镜文案 + 画面意象说明（配合后续配图/演出）。

### 3. 死亡演出（Death / Game Over）
- 决定是否需要文案；若保留，给出极简高质感台词池（可区分普通战败 vs 融合体战败）。

### 4. 五大核心剧情演出节点（`StoryStage`，可增减拍数，也可在任意 Boss 战前/后插播）
1. `lv0_sigma`（根区）：Σ 初次出场，谈自己与 ∫ 都做「累积」但并不一样、不保证谁更对，随后碎裂消散。
2. `lv0_mid_teach`（中层树冠）：∫ 与 ∂ 并排现身，展示「累积」与「变化」的互逆关系（非战斗演出）。
3. `lv0_fruit_fusion`（树顶摘果实）：玩家按 `[E]` 摘取/吃下符号果实 → ∫ 与 ∂ 两侧升起融合 → 转入融合体 BOSS 战。
4. `lv0_fusion_outro`（融合体战后）：**理解线 vs 暴算线**双版本收尾（注意：树体**不再消失**，玩家可自由返回探索，树顶解锁离章光路）。
5. `lv0_chapter_clear`（树顶按 `[E]` 走入离章之门）：第 0 章通关结语（承上启下引出第 1 章《惯性牢笼》）。

### 5. 全部 12 个战斗单位（战前短演出[可选] + 回合台词 + 寻思选项与回应 + 理解退场 + 暴算退场）
- **主线 4 场**：
  1. `int_face`（∫面，根区教学小 Boss）
  2. `partial`（∂面，下层）
  3. `lim`（下层小 Boss）
  4. `i`（上层小 Boss）
  5. `fusion`（∫/∂ 融合体，树顶三阶段大 Boss：`partial_lead` → `integral_lead` → `fourier_fusion`）
- **4 条支线小 Boss（可错过）**：
  6. `matrix`（矩阵方块，`branch_matrix`）
  7. `grad`（▽，`branch_grad`）
  8. `epsdelta`（ε-δ对，`branch_epsdelta`）
  9. `contour`（∮，`branch_contour`）
- **4 种刷怪小怪（可单刷或多怪混刷）**：
  10. `diff`（微分）
  11. `series`（级数）
  12. `product`（连乘）
  13. `remainder`（余项）

### 6. 商店「圆辅导」（`mid.tscn` 门面 + `shop_yuan.tscn` 室内）
- 柜台轮换招呼语（3~5 句）、机构卷不足吐槽、购入成功反馈、离开语；
- 室内 3 个调查点：`InspectBooks`（成摞五三/竞赛书）、`InspectPoster`（保过海报）、`InspectPlant`（角落绿植）。

### 7. 物品描述（11 件：7 装备 + 4 消耗品）
- 装备（函数）：`lim`、`i`、`matrix`（矩阵方块）、`grad`（▽）、`epsdelta`（ε-δ对）、`contour`（∮）、`fx991`（隐藏装备 **CASIO fx-991CN X**，对标 UT 玩具刀，位于 `tree_lower` 隐藏高台 `PickupFx991`）。
- 消耗品（碎片）：`frag_series`（级数碎片）、`frag_diff`（微分碎片）、`frag_remainder`（余项碎片）、`frag_product`（连乘碎片）。

### 8. 大世界 50 处调查点与非战斗数学小生物（替换所有 `[占位：...]`）
- **树根 `tree_root`**：`SignInspect`（入口路牌）、`ConstCNpc`（`+C` 小生物）、`PropLanternRoot`、`PropPapersRoot`、`PropLanternUpperRoot`、`PropBenchRoot`、`PropChalkboardRoot`
- **树干低段 `trunk_low`**：`PropLanternTrunkLow`、`PropPapersTrunkLow`、`PropFlyerTrunkLow`、`PropCritterTrunkLow`（`+C`）、`PropChalkboardTrunkLow`
- **下层 `tree_lower`**：`PickupFx991`（CASIO fx-991CN X 拾取台词）、`PropCritterLower`（`o(x)`）、`PropLanternLower`、`PropBenchLower`、`PropFlyerLower`、`PropPapersLower`
- **树干中段 `trunk_mid`**：`PropLanternTrunkMid`、`PropFlyerTrunkMid`、`PropPapersTrunkMid`
- **中层 `mid`**：`PropPapersMid`、`PropFlyerMid`、`PropLanternMid`、`PropBenchMid`、`PropCritterMid`（`π`）
- **树干高段 `trunk_high`**：`PropLanternTrunkHigh`、`PropChalkboardTrunkHigh`、`PropPapersTrunkHigh`
- **上层 `upper`**：`PropLanternUpper`、`PropCritterUpper`（`e`）、`PropBenchUpper`、`PropChalkboardUpper`、`PropPapersUpper`
- **4 条细枝 `twig_*`**（各 2 处）：`twig_matrix`（路灯/黑板）、`twig_grad`（草稿纸/路灯）、`twig_epsdelta`（路灯/`o(x)`）、`twig_contour`（路灯/传单）
- **4 间支线房 `branch_*`**（各 2 处）：`branch_matrix`（路灯/草稿）、`branch_grad`（路灯/黑板）、`branch_epsdelta`（路灯/草稿）、`branch_contour`（路灯/长椅）

---

## 二、建议输出格式
请直接输出一份结构清晰的完整中文文案稿（可写入 `PHO/Lv0/Lv0_文案定稿.md`），便于后续一次性接入代码与 `.tres` / `.tscn` 资源。
