```text
status: 已完成
design-round: 1/3
cycle: 3/5
current-milestone: M-03
milestones: 3/3
risks: 5/5
progress: remaining-milestones(down): 3, 2, 1, 0
reentries: 0
next-step: 已完成：全部里程碑 M-01..M-03 已完成、全部风险 R-01..R-05 已退休，交主 agent 补充终态总结、合入终态文档至 main 并执行队列接力
```

# CSS Grid 核心轨道与自动放置求解器设计文档（`layout-grid-solver`）

## 1. 背景与基线

- **任务来源**：队列 `/Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md` 中的 **Q-06**（`layout-grid-solver`），在隔离 worktree `/Users/draco/Work/fluxionlab/layout/layout-grid-solver`（分支 `layout-grid-solver`）上执行，与并行任务 Q-05（`src/flex/`）严格目录隔离。
- **起始 Git Revision**：`da149df7a5618ac304430034c2a29e53a9bed623`（分支 `layout-grid-solver`，起点等同 `origin/main`）。
- **基线工作树与门禁实测**（证据：`docs/layout-grid-solver/evidence/d0/baseline-and-seam-verify.txt`）：
  - 工作树除本任务新建的 `docs/layout-grid-solver/` 外完全干净；`.deps/delta` 工作区干净零改动；
  - `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 `84/84` 通过、零警告、`.mbti` 零漂移（冷启动 `3,089 ms`，热缓存 `436 ms`）；
  - 5 次抽样 `moon test --target native ./src/style ./src/text ./src/tree` 中位耗时 `76 ms`（样本 `78 / 76 / 75 / 76 / 75 ms`）。
- **已验证上游接缝事实**：
  - `src/style/` 已冻结提供 `GridTrackSize`（含 `expand_tracks` 展开嵌套 `Repeat`）、`GridMinTrack`、`GridMaxTrack`、`GridAutoFlow`、`GridLine`（1-based 非零正负索引及 `Span(n>=1)`）、`GridPlacement`、`AlignItems`、`AlignSelf`、`AlignContent`（默认 `Stretch`）、`JustifyContent`（6 变体：`FlexStart`/`FlexEnd`/`Center`/`SpaceBetween`/`SpaceAround`/`SpaceEvenly`，无 `Stretch`）、`BoxSizing`、`OverflowAxes`、`Dimension`、`LengthPercentage`；`BoxStyle` 不含独立 `justify_items`/`justify_self` 字段。
  - `src/tree/` 提供开放递归 `ChildSolver::compute_container(Self, LayoutContext, @geom.LayoutNodeId, LayoutInput) -> LayoutOutput`，集中处理 `Display::None` 隐藏、9 槽位 `ComputeSize` + 1 槽位 `PerformLayout` 的 `LayoutCache`、叶节点 `@text.MeasureCache` 文本测量与 `ShapedTextId` 采纳/延迟退役，并通过 `LayoutContext::set_child_position` 与 `set_node_edges`（仅在 `PerformLayout` 生效，`ComputeSize` 自动忽略）记录几何结果。
  - `src/text/measure_cache.mbt` 中 `axis_compatible` 规则确认：`MaxContent` 测量结果可复用命中后续任意 `Definite(v >= actual)` 查询，而 `MinContent` 仅命中 `MinContent`。

## 2. 目标与完成定义

| 任务目标 / 编号要求 | 确立方式 | 覆盖里程碑 |
|---|---|---|
| **核心目标 1**（显隐式拓扑 + W3C §8 自动放置） | 契约 `C-01`（三后端确定性拓扑与放置测试矩阵 + `bash scripts/ci.sh`） | `M-01`, `M-02` |
| **核心目标 2**（W3C §11 轨道求解 + 对齐/基线/绝对定位/反推） | 契约 `C-02`（三后端 W3C Grid / Taffy 语义测试矩阵 + `MeasureCache`/`SolverStats` 断言 + `bash scripts/ci.sh`） | `M-01`, `M-02` |
| **核心目标 3**（强隔离 + 纯 MoonBit 零警告 + PR 合入 `main` 干净克隆核验） | 契约 `C-03`（`git diff --name-only` 路径隔离 + `grep` 零 `extern` + `moon.pkg` 依赖审查 + `origin/main` 干净克隆 `bash scripts/ci.sh`） | `M-01`, `M-02`, `M-03` |
| `REQ-01`（包结构、公开接口、4 生产依赖、零 `extern`、`.mbti` 纪律） | `src/grid/moon.pkg` 审查 + `grep -rnE '\bextern\b' src/grid` + `bash scripts/ci.sh` | `M-01`, `M-02`, `M-03` |
| `REQ-02`（显式展开、正负越界隐式扩展、原点平移归一化、循环 `auto` 轨道） | `C-01` 白盒/黑盒测试矩阵 | `M-01` |
| `REQ-03`（`Display::None` 过滤、`Absolute` 分离、`order` 稳定排序、正负线/跨度、4 种 `GridAutoFlow` 占用矩阵） | `C-01` 白盒/黑盒测试矩阵 | `M-01` |
| `REQ-04`（W3C §11.4–11.5 初始化、未定百分比回退、`span == 1` 与升序 `span >= 2` 分摊、列->行文本折行命中 `MeasureCache`） | `C-02` 几何与 `VirtualTextMeasurer` 计数断言 | `M-01`（竖切）, `M-02`（完整） |
| `REQ-05`（W3C §11.6–11.8 Maximize、`Fr` 冻结与 `sum(fr)<1`、不定容器 `fr` 反推、`AlignContent`/`JustifyContent`、`gap`） | `C-02` 几何与边界断言 | `M-01`（基础）, `M-02`（完整） |
| `REQ-06`（区域内 5 种对齐、`margin: auto`、`aspect_ratio`、`min`/`max`、行基线与首行基线传播、`content_size`、`ComputeSize` 无副作用） | `C-02` 几何与 `LayoutTree` 状态断言 | `M-02` |
| `REQ-07`（`Position::Absolute` 按起止网格线锚定含 `gap` 起止边区分、`Auto`/越界回退 padding box、`inset` + 尺寸约束） | `C-02` 绝对定位矩阵断言 | `M-02` |
| `REQ-08`（全维度 W3C/Taffy 语义矩阵 + `LayoutTree` 增量重排/高分屏/双重 `RetainedDiagnostics` 归零） | `C-01` + `C-02` 全套三后端测试 | `M-01`, `M-02` |
| `REQ-09`（路径强隔离、普通合并 `origin/main` 无 rebase、PR 合入 `main`、`origin/main` 干净克隆三后端全绿） | `C-03` 合入与干净克隆终验 | `M-03` |

- **取舍记录**：无任何核心目标或编号要求放宽或删减。
- **完成定义**：契约 `C-01`、`C-02`、`C-03` 全部通过，风险 `R-01..R-05` 全部 `已退休`，里程碑 `M-01..M-03` 全部 `已完成`。

## 3. 决定登记

### D-01：子包模块划分、公开接口与非 Grid 叶节点兼容策略
- **结论**：在 `src/grid/` 创建包 `fluxionlab/layout/grid`，`src/grid/moon.pkg` 生产依赖严格限定为 `fluxionlab/layout/geom`、`fluxionlab/layout/style`、`fluxionlab/layout/text`、`fluxionlab/layout/tree`（测试专用 `import { "fluxionlab/delta" } for "test"`）。公开函数 `pub fn compute_grid_layout(ctx : @tree.LayoutContext, node_id : @geom.LayoutNodeId, input : @tree.LayoutInput) -> @tree.LayoutOutput` 供下游 Q-07 统一分派器直调，同时公开 `pub struct GridSolver`（`GridSolver::new()` 与 `pub impl @tree.ChildSolver for GridSolver`）。`GridSolver::compute_container` 对 `Display::Grid` 调用 `compute_grid_layout`；对 `Display::None` 防御性返回 `LayoutOutput::zero()`；对非 `Grid` 节点（如独立单测中以 `BoxStyle::default()`（默认 `Display::Flex`）或 `Display::Block` 创建的无文本叶盒或简单包裹盒）执行标准盒模型尺寸求解（解析 `known_*`/`style.width`/`height`/`min_*`/`max_*`/`aspect_ratio`/`padding`/`border`/`box_sizing`，若有子项则垂直块级堆叠作为独立测试回退）。内部拆分为 `types.mbt`、`placement.mbt`、`track_sizing.mbt`、`alignment.mbt`、`solver.mbt` 五个单一职责模块。
- **理由**：`BoxStyle::default().display()` 为 `Display::Flex`（见 `src/style/box_style.mbt:77`），非文本叶节点在 `src/tree/solver.mbt:576-593` 会进入 `ChildSolver::compute_container`；上述分派同时满足 Q-07 直接复用 `compute_grid_layout` 与 `src/grid/` 独立单测中普通叶盒子的精确几何行为。
- **证据位置**：`docs/layout-grid-solver/evidence/d0/baseline-and-seam-verify.txt`、`src/style/box_style.mbt:75-111`、`src/tree/solver.mbt:576-619`。
- **被否的替代方案**：(1) 仅暴露 `GridSolver` 而不暴露 `compute_grid_layout`——会迫使 Q-07 每次分派创建临时包装器；(2) `GridSolver` 对非 `Grid` 节点直接返回零尺寸——会导致任何使用 `BoxStyle::default()` 的固定尺寸叶节点测试失效。
- **若错了的返工后果**：公开签名改动将破坏 `src/grid/pkg.generated.mbti` 与下游 Q-07 接线契约，需重构 `solver.mbt` 与测试入口。

### D-02：显式/隐式网格坐标体系、负越界原点归一化与循环隐式轨道规则（W3C §7–§8）
- **结论**：显式模板与自动模板均先经 `@style.GridTrackSize::expand_tracks` 展平（保证无残余 `Repeat`）；自动模板为空时回退 `[GridTrackSize::Auto]`。采用 Origin-Zero 有符号网格线坐标系：显式网格含 `E` 条轨道（索引 `0..E-1`）与 `E+1` 条显式线；正 1-based `Index(k)`（`k > 0`）映射到线 `k - 1`，负 `Index(k)`（`k < 0`）映射到线 `E + 1 + k`（例如 `E == 2` 时 `-1 -> 2`、`-3 -> 0`、`-4 -> -1`）。单轴线对解析严格按 W3C §8.3 处理：双 `Index` 若 `start > end` 交换、若 `start == end` 令 `end = start + 1`；`(Index, Span)` / `(Span, Index)` 按起止加减 `max(1, n)`；`(Index, Auto)` / `(Auto, Index)` 默认跨度 `1`；双 `Span` 忽略尾端 `Span` 保留首端跨度。全部流内项放置完成后，取 `neg_count = max(0, -min_track_idx)` 与 `total_tracks = max(E, max_track_end) + neg_count`，将所有已放置项索引统一平移 `+neg_count` 归一至 `0..total_tracks-1`。轨道 `t` 对应有符号索引 `s = t - neg_count`：`0 <= s < E` 取显式模板 `explicit[s]`；`s >= E` 取 `auto[(s - E) % m]`；`s < 0` 取欧几里得余数 `auto[((s % m) + m) % m]`（`s == -1` 取 `auto[m - 1]`）。
- **理由**：与 W3C CSS Grid Level 1 §7.6 / §8.3 及 Taffy `OriginZeroLine` 完全一致，彻底避免负下标数组越界。
- **证据位置**：`src/style/grid.mbt:259-384`、`docs/layout-grid-solver/evidence/d0/baseline-and-seam-verify.txt`。
- **被否的替代方案**：直接在最终非负数组中边放边前端 `insert(0)` 移位已有项——复杂度退化且易在多阶段放置中引入坐标偏移漂移。
- **若错了的返工后果**：所有负线定位、跨负边界 `Span` 与隐式轨道分配测试均需返工。

### D-03：W3C §8.5 自动放置四步顺序与可扩展有符号二维占用矩阵
- **结论**：流内子项先过滤 `Display::None` 并剥离 `Position::Absolute`，按 `(style.order(), dom_index)` 稳定排序（保留同 `order` 的 DOM 顺序）。按 `grid_auto_flow` 确定主/次轴与是否稠密（`Row`/`RowDense` 主轴为行、次轴为列，`Column`/`ColumnDense` 主轴为列、次轴为行）。构建支持正负动态扩展的二维占用矩阵 `OccupancyGrid`（内部记录 `primary_min`/`secondary_min` 原点偏移并在写入前自动扩容，保证 O(1) 查询与零越界），并维护当前隐式网格有符号范围 `[min_p, max_p)`、`[min_s, max_s)`（初始为显式范围 `[0, explicit_p)`、`[0, explicit_s)`）。严格按 W3C §8.5 四步放置（对 `Row`/`Column`/`RowDense`/`ColumnDense` 全部四模式对称适用）：
  1. **步骤 1（双轴确定项）**：放置所有主、次轴均确定的项，同步扩展 `[min_p, max_p)` 与 `[min_s, max_s)` 并标记占用。
  2. **步骤 2（主轴确定、次轴自动项）**：先将主轴区间纳入 `[min_p, max_p)`；稀疏模式按主轴起始线分别维护游标（从显式线 `0` 起步并越过本步此前在同一主轴线放置的项），稠密模式每次从显式线 `0` 寻最早不重叠位；放置后扩展 `[min_s, max_s)` 并标记占用。
  3. **步骤 3（确定隐式网格次轴范围 `[min_s, max_s)`）**：在显式次轴 `[0, explicit_s)` 及步骤 1–2 已占范围基础上，**一并纳入所有尚未放置但次轴确定的项**的次轴起止区间 `[item_s_start, item_s_end)`（更新 `min_s = min(min_s, item_s_start)`、`max_s = max(max_s, item_s_end)`）；再取所有次轴自动项的最大次轴跨度 `max_auto_s_span`（空则 `1`），令 `max_s = max(max_s, min_s + max(max_auto_s_span, 1))`，保证隐式次轴宽度 `max_s - min_s >= max_auto_s_span`。
  4. **步骤 4（剩余项放置）**：将自动放置游标初始化为隐式网格最起始行列线 `(cursor_p, cursor_s) = (min_p, min_s)`。按序处理剩余项：
     - **次轴确定、主轴自动项**：若为稠密模式重置 `cursor_p = min_p`；若为稀疏模式，当 `item_s_start < cursor_s` 时令 `cursor_p += 1`；令 `cursor_s = item_s_start`，沿主轴递增 `cursor_p` 直至 `[cursor_p, cursor_p + p_span) × [item_s_start, item_s_end)` 全部空闲，放置、扩展 `max_p` 并标记占用。
     - **双轴自动项**：若为稠密模式重置 `(cursor_p, cursor_s) = (min_p, min_s)`；沿主轴自 `cursor_p` 起扫描，首主轴行内次轴自 `cursor_s` 起、后续主轴行自 `min_s` 起，在 `[min_s, max_s - s_span]` 内寻找首个全空闲矩形 `[p, p + p_span) × [s, s + s_span)`，放置、扩展 `max_p`、标记占用并更新游标为 `(p, s + s_span)`。
- **理由**：完整还原 W3C CSS Grid Level 1 §8.5 步骤 1–4 规范语义，准确处理未放置次轴确定项提前撑开隐式次轴与负隐式轨道起止游标，覆盖全部四种 `GridAutoFlow` 模式。
- **证据位置**：`src/style/grid.mbt:304-394`。
- **被否的替代方案**：简化为单循环扫描放置——无法通过主轴锁定项先占槽再由自动项回填的 W3C §8.5 场景。
- **若错了的返工后果**：`M-01` 放置矩阵与 `M-02` 跨轨尺寸求解的归属区域全部错位。

### D-04：W3C §11 轨道尺寸求解算法、无限增长上界表示与两阶段文本折行缓存协同
- **结论**：
  1. **归一化轨道表示**：将每个 `GridTrackSize` 转为 `(min_fn : GridMinTrack, max_fn : GridMaxTrack)`，其中裸 `Fr(f)` 按 W3C §7.2.3 等价于 `(Auto, Fr(f))`；每条轨道的 `growth_limit` 使用 `Double?`（`None` 表示无穷大 `∞`，`Some(v)` 表示有限像素上界），根除 IEEE `+Inf - +Inf = NaN` 污染。
  2. **§11.4 初始化与未定百分比回退**：容器内尺寸确定时，`Percent(p)` 解析为 `inner_size * p`；内尺寸未定时，`Percent(_)` 在本轮初始化退化为 `Auto` 语义。固定 `min_fn` 初始化 `base_size = resolved`，否则 `0.0`；固定 `max_fn` 初始化 `growth_limit = Some(max(resolved, base_size))`，否则 `None`。`gap` 为 `Percent(p)` 时同理：容器内尺寸未定时先按 `0.0` 估算，确定后单次重解析。
  3. **§11.5 固有轨道求解与跨多轨公平分摊**：严格按 W3C §11.5 分批处理：(a) `span == 1` 子项；(b) 不跨任何 `Fr` 轨道的 `span >= 2` 子项按 `span = 2, 3, ...` 升序分批；(c) 跨 `Fr` 轨道子项对固有 `min_fn` 的贡献。每批内依次执行 5 步（最小贡献增 `base_size` -> `max-content` 最小函数增 `base_size` -> 夹紧 `growth_limit >= base_size` -> `min-content`/`auto` 最大函数增 `growth_limit` -> `max-content` 最大函数增 `growth_limit`）。跨多轨空间分摊实现 W3C §11.5.1 公平算法：先扣除跨越轨道现有尺寸与内部 `gap` 求 `extra_space`，迭代向未达有限 `growth_limit` 的受影响轨道均分并冻结触顶轨道；若全部受限轨道触顶后仍有余量，再按规范向可增长轨道分摊超出部分；同 `span` 批次内用 `planned_increase = max(...)` 聚合后再统一应用，保证分摊与子项枚举顺序无关且不突破既有有限 `growth_limit`。子项自动最小尺寸遵守 CSS Grid §6.6：`overflow == Visible` 且 `min_* == Auto` 时受内容 `min-content`（不超过显式指定尺寸/最大尺寸）保护；`overflow != Visible`（`Hidden`/`Scroll`/`Clip`）时自动最小尺寸为 `0.0`（仍尊重显式 `min_*`）。
  4. **§11.6–11.8 Maximize、`Fr` 冻结/反推与 `Auto` 拉伸**：
     - Maximize Tracks（§11.6）：当有确定正自由空间时，将正自由空间均分给 `base_size < growth_limit` 的轨道（有限上界处截断冻结）。
     - Expand Flexible Tracks（§11.7）：确定可用空间下，以 `leftover = max(0.0, avail - sum_gaps - sum_inflexible_base)` 迭代计算 `unit_fr = leftover / max(1.0, sum_unfrozen_fr)`，冻结所有 `unit_fr * fr < base_size` 的轨道并扣减 `leftover` 直至不动点，再置未冻结轨 `base_size = max(base_size, unit_fr * fr)`。固有尺寸探测模式下：`MinContent` 约束不按 `fr` 膨胀（保持 `base_size`）；`MaxContent` / 未定自由空间下按 W3C §11.7 反推 `flex_fraction = max`（各 `fr` 轨若 `fr > 1.0` 取 `base_size / fr` 否则取 `base_size`，且对跨 `fr` 轨子项满足其 `max-content` 贡献反推），防微小数 `fr`（如 `0.001fr`）引发无限膨胀；若反推总宽/高超出容器 `min`/`max` 约束，以对应 `min`/`max` 为确定可用空间重跑一次 §11.7。
     - Stretch Auto Tracks（§11.8）：当轴分布模式为 `Stretch`（行轴 `align_content == AlignContent::Stretch`；列轴因冻结的 `JustifyContent` 无 `Stretch` 变体而不拉伸列 `Auto` 轨）且存在确定正自由空间时，将剩余正自由空间均分给 `max_fn == Auto` 的轨道。
  5. **列->行两阶段协商与 `MeasureCache` 复用**：先求解列轨道得到每项确定列区域宽度 `col_area_w` 及水平目标宽 `item_w`，再以 `known_width = Some(item_w)`、`available_width = Definite(item_w)`、`available_height = MaxContent` 探测行方向子项高度（含文本折行）。依据 `src/text/measure_cache.mbt:35-41` 已验证的 `axis_compatible(MaxContent, actual, Definite(v >= actual)) == true` 规则，行探测结果在后续 `PerformLayout` 阶段直接命中 `MeasureCache`，避免冗余 `TextMeasurer::measure` 调用。若容器宽/高初始未定且存在百分比轨道或百分比 `gap`，在算出最终容器内宽/高后最多执行 1 次有界重解析（绝无多轮振荡）。
- **理由**：完整对齐 W3C CSS Grid Level 1 §11，且与 `src/text/measure_cache.mbt` 和 `src/tree/layout_cache.mbt` 深度协同。
- **证据位置**：`src/text/measure_cache.mbt:29-58`、`src/tree/solver.mbt:379-533`、`src/style/pkg.generated.mbti:302-309`、`docs/layout-grid-solver/evidence/d0/baseline-and-seam-verify.txt`。
- **被否的替代方案**：(1) 用 `+Inf` 浮点数表示无限 `growth_limit`——易在减法比较中产生 `NaN`；(2) 行探测传入 `available_height = MinContent`——会导致 `PerformLayout` 时 `MeasureCache` 必然 miss 重复测量文本。
- **若错了的返工后果**：文本折行撑高行高与 `MeasureCache` 命中率、跨多轨分摊与 `fr` 冻结测试将整体失败。

### D-05：轨道分布、合并区域内子项对齐、行基线传播、`aspect_ratio` 与溢出 `content_size`
- **结论**：
  1. **轨道坐标与对齐分布**：列轨道由 `justify_content`（6 变体）、行轨道由 `align_content`（7 变体）在容器内内容区 `[start_x, start_x + inner_w]` / `[start_y, start_y + inner_h]` 分布，计算 `(initial_offset, extra_gap)`：当 `free_space <= 0.0` 或轨道数 `<= 1` 时，`SpaceBetween` 回退起点、`SpaceAround`/`SpaceEvenly` 在单轨且 `free_space > 0` 时居中，且 `extra_gap` 恒 `>= 0.0` 防轨道重叠。合并网格区域 `[s..e)` 起点为 `pos[s]`、终点为 `pos[e-1] + size[e-1]`（自然包含跨轨内部 `gap` 与 `extra_gap`）。
  2. **区域内子项尺寸、对齐与 `aspect_ratio`**：
     - 百分比 `margin`/`padding`/`border` 按 CSS 盒模型相对网格区域内联宽 `area_w` 解析；百分比 `width`/`height`/`min_*`/`max_*` 分别相对 `area_w`/`area_h` 解析，按 `BoxSizing`（`BorderBox`/`ContentBox`）换算外框尺寸并夹紧 `min`/`max`。若单轴确定、另一轴 `Auto` 且 `aspect_ratio == Some(r)`，按 `BoxSizing` 跨轴推导确定尺寸后再夹紧。
     - 行内轴（水平）因 `BoxStyle` 冻结无独立 `justify_items`/`justify_self`，遵循 CSS Grid 初始 `normal`：当 `width == Auto`、无宽高比推导且无水平 `margin: auto` 时拉伸至 `max(0.0, area_w - ml - mr)` 并夹紧；否则取自身确定/固有宽，水平 `margin: auto` 优先吸收正自由空间（双 `auto` 居中、仅左 `auto` 右推），否则左对齐 `ml`。
     - 块轴（垂直）按 `align = item.align_self.resolve(container.align_items)` 求解：无垂直 `margin: auto` 且 `height == Auto` 且无宽高比推导且 `align == Stretch` 时拉伸至 `max(0.0, area_h - mt - mb)` 并夹紧；否则取自身确定/固有高，垂直 `margin: auto` 优先吸收正自由空间，否则按 `FlexStart`/`FlexEnd`/`Center`/`Baseline` 定位。
  3. **行基线聚合与容器首行基线向上导出**：对块轴对齐为 `Baseline` 且无垂直 `margin: auto` 的流内项，记 `b = child_baseline.unwrap_or(child_h)`（子项边框盒顶至其基线距离），其外边距上行距 `ascent = mt + b`、外边距下行距 `descent = (child_h - b) + mb`。按起始行 `row_start` 聚合最大上行距 `row_max_ascent[r] = max(ascent)` 与最大下行距 `row_max_descent[r] = max(descent)`；行轨尺寸计算阶段将基线组合成高 `row_max_ascent[r] + row_max_descent[r]` 计入该行高需求以防溢出；定位阶段令子项边框盒垂直原点为 `child_y = area_y + row_max_ascent[r] - b`（等价于 `area_y + mt + (row_max_ascent[r] - (mt + b))`，保证所有参与项的基线精确落在 `area_y + row_max_ascent[r]` 且不重复计入 `mt`）。容器自身向上导出 `first_baseline`：优先首个含基线对齐项的非空行基线 `row_y + row_max_ascent[r]`（与该行任意参与项的 `child_y + b` 恒等），否则取按 `(row_start, col_start)` 排序的首个流内项的 `child_y + child_baseline.unwrap_or(child_h)`，空网格返回 `None`。
  4. **溢出 `content_size` 与 `ComputeSize` 无副作用**：`content_size` 以容器内容框原点 `(border.left + padding.left, border.top + padding.top)` 为基准，取全部轨道最大右/下边界与全部可见流内/绝对定位子项最大右/下边界（若子项 `overflow == Visible` 则含子项自身溢出 `content_size`）的较大值并夹紧 `>= 0.0`（与 `src/tree/solver.mbt:525` 及 `src/tree/engine_test.mbt:191-221` 保持同一坐标系）。仅在 `PerformLayout` 时调用 `ctx.set_child_position` 写回父相边框盒原点。
- **理由**：完全符合 Task 价值判断的降级约定与 `src/tree` 的坐标系不变量。
- **证据位置**：`src/tree/solver.mbt:523-532`、`src/tree/engine_test.mbt:175-224`、`src/style/box_style.mbt:75-111`。
- **被否的替代方案**：强行用 `justify_content` 充当 `justify_items`——会破坏轨道分布与项对齐的正交性并违背 CSS Grid 规范。
- **若错了的返工后果**：对齐矩阵、首行基线传播与滚动容器溢出尺寸测试需大面积调整。

### D-06：`Position::Absolute` 网格线包含块与 `inset` 求解（W3C §9.1）
- **结论**：绝对定位子项不占用二维占用矩阵、不扩展隐式轨道。其包含块按 `GridPlacement` 在最终网格线坐标系 `[0..total_tracks]` 解析：
  - 网格起始线 `i`（`0 <= i < total_tracks`）锚定轨道 `i` 的起点 `pos[i]`（`i == total_tracks` 锚定末轨终点 `pos[n-1] + size[n-1]`）；网格结束线 `j`（`0 < j <= total_tracks`）锚定轨道 `j - 1` 的终点 `pos[j - 1] + size[j - 1]`（`j == 0` 锚定首轨起点 `pos[0]`），从而精确处理相邻轨道间的 `gap` 与 `extra_gap` 而不把外部 `gap` 混入包含块。
  - 凡线为 `Auto`、网格无轨道、或解析出的线超出 `[0..total_tracks]` 范围，均按 W3C §9.1 回退至容器 padding box 边界（`[border.left, outer_w - border.right]` / `[border.top, outer_h - border.bottom]`）。支持 `(Index, Span)` 与 `(Span, Index)` 组合，若 `cb_end < cb_start` 夹紧 `cb_size = 0.0`。
  - 在包含块内解析 `inset`（`left`/`right` 相对 `cb_w`，`top`/`bottom` 相对 `cb_h`）、`margin`、`width`/`height`、`min_*`/`max_*`、`aspect_ratio`：对边双定且对应尺寸 `Auto`（无宽高比覆盖）时拉伸填充 `cb - start - end - margins`；双定且尺寸已定时 `margin: auto` 居中/推挤；单边锚定按该边偏移；双 `Auto` 按容器对齐/静态位置定位。最终通过 `ctx.compute_child`（`PerformLayout`）布局并调用 `ctx.set_child_position` 写回，同时计入容器 `content_size`。
- **理由**：完整对齐 W3C CSS Grid §9.1 且正确区分 `gap` 两侧边缘。
- **证据位置**：`src/style/grid.mbt:320-418`、`docs/l2-architecture-and-seam-contract.md`。
- **被否的替代方案**：用统一单数组 `line_pos[i]` 同时当起点和终点——在 `gap > 0` 时必然把轨道间 `gap` 错误包含进起始或结束侧的绝对定位包含块。
- **若错了的返工后果**：带 `gap` 的绝对定位网格区域锚定用例全部出现 `gap` 像素级偏移。

## 4. 风险清单

| 编号 | 不确定的量 | 依赖它的决定 | 消除方式与预设分支 | 状态 |
|---|---|---|---|---|
| `R-01` | `src/style` 冻结类型、`src/tree` `ChildSolver`/`LayoutContext`/`LayoutCache` 与 `src/text` `MeasureCache` 是否无缺口支持 Grid 全部核心特性 | `D-01`, `D-02`, `D-04`, `D-05` | **立项期义务**：核验 `pkg.generated.mbti`、`measure_cache.mbt`、`solver.mbt` 及基线 `bash scripts/ci.sh`（证据：`evidence/d0/baseline-and-seam-verify.txt`）。已确认零缺口（唯 `BoxStyle` 无 `justify_items`/`justify_self`、`JustifyContent` 无 `Stretch`，已写入 `D-04`/`D-05`）。 | **已退休** |
| `R-02` | 极端越界放置（负索引 `-5`、空显式模板、`span > explicit_cols`、`RowDense`/`ColumnDense` 多洞回填）下有符号占用矩阵与原点归一化是否零越界零错位 | `D-02`, `D-03` | **`M-01` 退休**：已在 `placement_wbtest.mbt` / `grid_test.mbt` 及 Cycle 1 干净克隆对抗探针（`evidence/cycle-1/c1-acceptance-verify.txt`）全量验证通过，三后端零越界零错位。 | **已退休** |
| `R-03` | W3C §11 跨 2~4 轨固有尺寸分摊、`Fr` 迭代冻结与不定容器 `fr` 反推及文本折行多趟协商是否存在无限膨胀、`NaN` 泄漏或冗余 `TextMeasurer::measure` 调用 | `D-04` | **`M-02` 退休**：已在 `track_sizing_wbtest.mbt` / `grid_m02_test.mbt` 及 Cycle 2 干净克隆对抗探针（`evidence/cycle-2/c2-acceptance-verify.txt`）全量验证通过，跨 2~4 轨分摊、微小/混合 `fr` 冻结与反推及长文本折行 `MeasureCache` 精确计数三后端全绿零 `NaN` 零冗余。 | **已退休** |
| `R-04` | `Position::Absolute` 带 `gap` 网格线锚定、`Baseline` 行基线传播以及与 `LayoutTree` `RelayoutBoundary`/高分屏对齐/双重 `RetainedDiagnostics` 协同是否存在像素偏移或句柄泄漏 | `D-05`, `D-06` | **`M-02` 退休**：已在 `grid_m02_test.mbt` 及 Cycle 2 干净克隆对抗探针（`evidence/cycle-2/c2-acceptance-verify.txt`）全量验证通过，覆盖绝对定位 `gap`/`extra_gap` 起止边区分、多行基线对齐与向上传播、1,101 节点 `RelayoutBoundary` 局部重排 + `1.5x` 像素对齐与三重诊断归零。 | **已退休** |
| `R-05` | 并行 worktree 普通合并最新 `origin/main` 与 PR 合入后是否与 Q-05（`src/flex/`）零冲突且在 `origin/main` 独立干净克隆三后端全绿 | `D-01` | **`M-03` 退休**：PR #5（双父普通合并提交 `9688c913758e4fa8e26b04bab764321eaa4a780d`，无 rebase）已合入 `main` 且 `<merge_commit>^1..<merge_commit>` 0 越界；Cycle 3 验收者在 `origin/main` 独立临时干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）实跑 `bash scripts/ci.sh` 三后端 `116/116`（含 `src/grid` `32/32`）全绿零警告、`.mbti` 零漂移、0 `extern`、`.deps/delta` 零改动（证据：`evidence/cycle-3/c3-acceptance-verify.txt`）。 | **已退休** |

## 5. 验收契约

### C-01：显隐式网格拓扑与 W3C §8 自动放置契约（对应核心目标 1）
- **类别**：A 类（已有外部可执行判定器）。
- **人口权威来源**：`src/grid/` 全部源码与黑盒/白盒测试（`moon.pkg` 下全部 `.mbt`）覆盖的显式/隐式轨道类型与 `GridLine`/`GridAutoFlow` 枚举全集。
- **信任基**：MoonBit 1.0 编译器三后端（`native`/`js`/`wasm-gc`）与仓库既有门禁 `bash scripts/ci.sh`。
- **未知即失败**：任何测试失败、编译警告、`.mbti` 漂移或越界 panic 均判失败。
- **残余容忍**：`0`（抄自 Task 价值判断）。
- **资格化方式**：正向验证显隐式扩展、负线原点平移、4 种 `GridAutoFlow`、`order`、`Display::None` 全绿；在修复任何缺陷时先建红测再修绿。
- **命令与预期**：
  1. `moon test --target native ./src/grid` -> 退出码 0，0 失败；
  2. `bash scripts/ci.sh` -> 退出码 0，三后端全部测试 0 失败、0 警告、`.mbti` 零漂移。
- **立项切片实测**（证据：`evidence/d0/baseline-and-seam-verify.txt`）：基线切片运行 `moon test --target native ./src/style ./src/text ./src/tree` 5 次中位耗时 `76 ms`；全仓 `bash scripts/ci.sh` 通过 `84/84`、失败 `0`、未知 `0`（热耗时 `436 ms`，冷耗时 `3,089 ms`）。

### C-02：W3C §11 轨道尺寸求解、区域对齐、绝对定位与增量缓存契约（对应核心目标 2）
- **类别**：A 类（已有外部可执行判定器）。
- **人口权威来源**：`src/grid/` 全维度 W3C CSS Grid / Taffy 语义测试矩阵（混合轨道、跨 2~4 轨分摊、`fr` 冻结/反推、`gap`、文本折行 `MeasureCache` 计数、5 种区域对齐与基线传播、`margin: auto`、`aspect_ratio`、绝对定位、`content_size` 及 `LayoutTree` 增量/高分屏/零泄漏集成测试）。
- **信任基**：MoonBit 1.0 三后端编译器、`VirtualTextMeasurer` 确定性测量桩与 `bash scripts/ci.sh`。
- **未知即失败**：任一几何断言误差超容差（`<= 1e-6`）、`NaN`/无限膨胀、冗余测量或生命周期计数非零均判失败。
- **残余容忍**：`0`（抄自 Task 价值判断）。
- **资格化方式**：对抗性审查构造跨轨边界/微小 `fr`/文本折行/绝对定位带 `gap` 用例直接通过 `moon test` 运行核验。
- **命令与预期**：
  1. `bash scripts/ci.sh` -> 退出码 0，三后端全部测试 0 失败、0 警告、`.mbti` 零漂移；
  2. `VirtualTextMeasurer::assert_clean()`、`LayoutTree::diagnostics().is_clean()`、`Runtime::diagnostics().is_clean()` 全部归零。
- **立项切片实测**：同 `C-01` 基线切片（`84/84` 通过，`0` 失败，`0` 未知，热耗时 `436 ms`）。

### C-03：路径强隔离、纯 MoonBit 零 `extern` 与 PR 合入 `main` 干净克隆契约（对应核心目标 3）
- **类别**：A 类（已有外部可执行判定器）。
- **人口权威来源**：分支自 `origin/main` 基线以来的全部变更文件路径全集与 `src/grid/` 全部 `.mbt` 文件全集。
- **信任基**：`git`、`grep`、`gh` CLI 与 `bash scripts/ci.sh`。
- **未知即失败**：任何越界文件路径、任意 `extern` 匹配、多余生产依赖、`.deps/delta` 脏状态或干净克隆 CI 非零退出码均判失败。
- **残余容忍**：`0`（抄自 Task 价值判断）。
- **资格化方式**：提交前及合入后逐条运行静态检查与干净克隆全量门禁。
- **命令与预期**：
  1. `git diff --name-only <base>..HEAD | grep -vE '^(src/grid/|docs/layout-grid-solver/)'` -> 无输出（0 越界文件）；
  2. `grep -rnE '\bextern\b' src/grid` -> 无输出（0 `extern`）；
  3. 检查 `src/grid/moon.pkg` 生产依赖仅含 `geom`/`style`/`text`/`tree`；
  4. `git -C .deps/delta diff --exit-code` -> 退出码 0；
  5. 在 `origin/main` 独立临时干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）执行 `bash scripts/ci.sh` -> 退出码 0。
- **立项切片实测**（证据：`evidence/d0/baseline-and-seam-verify.txt`）：基线 `git diff --name-only origin/main..HEAD` 为空（0 越界），`.deps/delta` 干净，`bash scripts/ci.sh` 退出码 `0`（`436 ms`）。

## 6. 圈计划

全局进度量：`remaining-milestones(down)`，立项初值 `3`（待完成里程碑数 `M-01..M-03`）。

### M-01：竖切片——`src/grid/` 包骨架、显隐式拓扑、W3C §8 放置与基础端到端 Grid 求解（状态：`已完成`）
- **可观察结果**：`src/grid/` 完整建包并通过 `bash scripts/update-mbti.sh` 生成 `src/grid/pkg.generated.mbti`；公开 `compute_grid_layout` 与 `GridSolver`（实现 `@tree.ChildSolver`）；端到端接入 `LayoutTree::compute_incremental`，支持显隐式轨道展开与正负越界归一化、W3C §8 四步放置与 4 种 `GridAutoFlow` 占用矩阵、`order` 排序与 `Display::None` 过滤，以及定长/百分比/基础 `Auto`/`Fr` 轨道与 `gap` 的基础端到端布局定位。
- **覆盖要求**：`REQ-01`、`REQ-02`、`REQ-03`，以及 `REQ-04`/`REQ-05`/`REQ-06` 的基础端到端竖切。
- **前置里程碑**：无。
- **验收命令**：`bash scripts/ci.sh` + `C-01` 全套放置/拓扑三后端测试 + `C-03` 静态路径/零 `extern`/依赖检查。
- **退休风险**：`R-02`。
- **进度量**：`remaining-milestones(down)`（完成由 `3 -> 2`）。
- **量反映不了的完成条件**：(1) 负索引 `-5`、空模板、`span > explicit_cols`、`RowDense`/`ColumnDense` 跨行/跨列洞回填均无越界与错位；(2) `src/grid/moon.pkg` 仅导入 4 个允许生产依赖；(3) `src/grid/pkg.generated.mbti` 经 `bash scripts/update-mbti.sh` 生成且零漂移。
- **估算圈数及依据**：预计 `1–2` 圈（引用上个已完成任务 `Q-04` 实测单位成本：工作者均值 `4.4 分钟`/步、验收者均值 `3.4 分钟`/圈；本里程碑含核心骨架与 W3C §8 放置矩阵，预留 1 圈对抗审查修正缓冲）。
- **初始步划分**：`M-01 Step 1`（实现 `src/grid/{moon.pkg,types.mbt,placement.mbt,track_sizing.mbt,alignment.mbt,solver.mbt}` 基础竖切与 `placement_wbtest.mbt` / `grid_test.mbt` 拓扑放置全矩阵测试，生成 `.mbti`，跑通三后端 CI 并标 `待审`）。

### M-02：完整 W3C §11 轨道求解、区域对齐/基线、绝对定位与全维度矩阵验证（状态：`已完成`）
- **可观察结果**：补齐完整 W3C §11 轨道尺寸算法（未定容器百分比回退与单次重解析、`span == 1` 与升序 `span = 2..k` 公平分摊且不突破有限 `growth_limit`、Maximize Tracks、§11.7 `Fr` 迭代冻结与 `sum(fr)<1`、不定容器 `fr` 固有尺寸反推、§11.8 `AlignContent::Stretch` 行拉伸与 6/7 种轨道分布、百分比/定长 `gap`）；补齐合并网格区域内 5 种对齐、`Baseline` 行聚合与容器首行基线向上导出、`margin: auto`、`aspect_ratio`、`min`/`max`、`BoxSizing`、溢出 `content_size`；补齐 `Position::Absolute` 网格线包含块（精确区分 `gap` 起止边、`Auto`/越界回退 padding box）+ `inset` 求解；补齐嵌套文本折行撑高行高命中 `MeasureCache` 断言及 `LayoutTree` `RelayoutBoundary`/高分屏/双重 `RetainedDiagnostics` 归零集成测试。
- **覆盖要求**：`REQ-04`、`REQ-05`、`REQ-06`、`REQ-07`、`REQ-08`。
- **前置里程碑**：`M-01`。
- **验收命令**：`bash scripts/ci.sh` + `C-01`/`C-02` 全维度三后端测试矩阵 + `C-03` 静态路径/零 `extern`/依赖检查。
- **退休风险**：`R-03`、`R-04`。
- **进度量**：`remaining-milestones(down)`（完成由 `2 -> 1`）。
- **量反映不了的完成条件**：(1) 覆盖定长/百分比/`fr`/`minmax`/`auto`/`min-content`/`max-content`/`repeat` 混合轨道与跨 2~4 轨分摊；(2) 微小 `fr` 与不定宽容器下 `fr` 固有尺寸反推零膨胀零 `NaN`；(3) 多行折行文本在列->行->终排协商中精确命中 `MeasureCache` 且 `active_shaped_count() == 0`；(4) 绝对定位带 `gap` 与越界/Auto 线回退 padding box 精确无偏差；(5) `ComputeSize` 探测不污染提交帧，`LayoutTree` 增量重排 + `1.5x` 像素对齐 + 三重诊断归零全通过。
- **估算圈数及依据**：预计 `1–2` 圈（引用 `Q-04 M-02` 实测工作者 ~8 分钟、验收 ~3–5 分钟，预留 1 圈对抗审查缓冲）。
- **初始步划分**：`M-02 Step 1`（在 `M-01` 骨架上完整实现 W3C §11 轨道求解、区域对齐/基线、绝对定位与全维度测试矩阵，更新 `.mbti`，跑通三后端全量 CI 并标 `待审`）。

### M-03：路径隔离核验、普通合并 `origin/main`、PR 合入 `main` 与干净克隆终验（状态：`已完成`）
- **可观察结果**：将最新 `origin/main` 普通合并进 `layout-grid-solver`（无 rebase），分支全量 `bash scripts/ci.sh` 与静态隔离检查全绿后推送并创建合并 PR 到 `main`，并在 `origin/main` 独立临时干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）独立运行 `bash scripts/ci.sh` 全绿通过。
- **覆盖要求**：`REQ-09`（及全量 `REQ-01..REQ-08` 回归）。
- **前置里程碑**：`M-02`。
- **验收命令**：`C-03` 全部静态检查 + `gh pr view`（确认 `MERGED` 且无 rebase）+ `origin/main` 临时干净克隆运行 `bash scripts/ci.sh`。
- **退休风险**：`R-05`。
- **进度量**：`remaining-milestones(down)`（完成由 `1 -> 0`）。
- **量反映不了的完成条件**：合并提交 `<merge_commit>^1..<merge_commit>` 改动严格限于 `src/grid/` 与 `docs/layout-grid-solver/`；`.deps/delta` 零改动；`origin/main` 独立干净克隆三后端零警告全绿。
- **估算圈数及依据**：预计 `1` 圈（引用 `Q-04 M-03` 实测工作者 `2.5 分钟`、验收者 `2 分钟`）。
- **初始步划分**：`M-03 Step 1`（普通合并 `origin/main`、全量门禁、推送与 PR 合入 `main`、干净克隆自查并标 `待审`）。

## 7. 估算与硬预算

- **预计总圈数 `C = 5`**：
  - 依据：直接引用本仓库前一已完成任务 `Q-04`（`docs/layout-arena-tree/retro.md` 终态总结）实测单位成本：工作者均值 `4.4 分钟`/步，验收者均值 `3.4 分钟`/圈，独立评审均值 `3.5 分钟`/次，运行期复评率 `0 / 5 = 0.0`；`M-01`（`1–2` 圈）+ `M-02`（`1–2` 圈）+ `M-03`（`1` 圈）合计预计 `5` 圈（约 35–45 分钟总活动墙钟）。
  - 假设：`src/style`、`src/text`、`src/tree` 上游接缝稳定无须跨包修改；并行任务 Q-05 仅改 `src/flex/`，合入 `main` 零源码冲突。
  - 下一次核对点：`M-01` 验收结束时（Cycle 1/2）核对实际步长与对抗审查缺陷密度。
- **硬预算**：
  - 付费验证上限：`0 美元`（来源：Task 价值判断；当前已用量：`0 美元`）。
  - 圈数与墙钟无用户设定的硬截断限额（`C` 仅作参照，不触发停止）。
