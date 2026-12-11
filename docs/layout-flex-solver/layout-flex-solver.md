```text
status: 已完成
design-round: 1/3
cycle: 5/5
current-milestone: M-03
milestones: 3/3
risks: 5/5
progress: remaining-milestones(down): 3, 3, 2, 2, 1, 0
reentries: 0
next-step: 已完成
```

# 设计文档：W3C Flexbox 约束求解器（`layout-flex-solver`）

## 1. 背景与基线

- **任务来源**：队列 `/Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md` 中的 **Q-05（`layout-flex-solver`）**，在独立纯 MoonBit 子包 `src/flex/`（包路径 `fluxionlab/layout/flex`）基于 `@tree.ChildSolver` 开放分派契约实现完整的 W3C CSS Flexible Box Layout Level 1 约束求解器，供下游根门面 Q-07（`Flex <-> Grid <-> Text` 深度嵌套互操作）及原生桌面/移动/画布宿主使用。
- **基线 Git Revision 与工作树状态**：
  - 隔离 worktree：`/Users/draco/Work/fluxionlab/layout/layout-flex-solver`（分支 `layout-flex-solver`，从 `main` 切出）
  - 基线提交：`522b44a0bee83ea800ae0266f67ab135487987c7`（`queue: mark Q-05 layout-flex-solver as 修复中`）；当前远端 `origin/main` 位于 `da149df7a5618ac304430034c2a29e53a9bed623`
  - 基线工作树除新建 `docs/layout-flex-solver/` 外完全干净；上游 `.deps/delta` 位于 `539019b5ef6494b136bc958d06d2b795e9499194` 且零改动
  - 基线全量门禁实测：`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 **`84/84`** 通过、零警告、`.mbti` 零漂移、`.deps/delta` 零改动；增量执行 5 次样本中位耗时 **`421 ms`**（冷编译首跑 `3.13 s`）。证据：`docs/layout-flex-solver/evidence/d0/baseline-ci.txt`、`docs/layout-flex-solver/evidence/d0/contract-slice-run.txt`。
- **上游就绪接缝核实（证据：`docs/layout-flex-solver/evidence/d0/tree-seam-audit.txt`）**：
  - `src/geom/`：`Point`、`Size`、`Edges`、`Rect`、`LayoutFrame`、`LayoutPatch`、`LayoutNodeId`、`ShapedTextId`、`sanitize_finite`/`sanitize_non_negative`/`try_positive_finite`；
  - `src/style/`：`BoxStyle` 完整包含 Flexbox 与盒模型字段（`flex_direction`、`flex_wrap`、`justify_content`、`align_items`、`align_self`、`align_content`、`flex_grow`、`flex_shrink`、`flex_basis`、`box_sizing`、`aspect_ratio`、`order`、`overflow`、`position`、`inset`、`margin`、`padding`、`border`、`row_gap`、`column_gap`、`width`/`height`/`min_*`/`max_*`）；`Dimension::Percent(p)` 与 `LengthPercentage::Percent(p)` 全仓采用比例约定 **`0.0..1.0` = `0%..100%`**；
  - `src/text/`：`MeasureCache::measure` 支持 `MaxContent -> Definite(v >= actual)` 与 `Definite(prev) -> Definite(v <= prev && actual <= v)` 宽度/高度包含复用；`VirtualTextMeasurer` 提供精确 `measure_calls()`、`release_calls()`、`active_shaped_count()` 与 `assert_clean()`；
  - `src/tree/`：`@tree.ChildSolver`（`compute_container(Self, LayoutContext, LayoutNodeId, LayoutInput) -> LayoutOutput`）、`LayoutContext`（`compute_child`、`set_child_position`、`set_node_edges`、`style`、`for_each_child`、`child_count`、`is_text_node`）、集中式 `Display::None` 短路清理、每节点 `LayoutCache`（1 `PerformLayout` 槽 + 9 LRU `ComputeSize` 槽）、`compute_text_leaf_idx` 文本叶自动测量/采纳及 `RelayoutBoundary` 局部增量重排；`scripts/ci.sh` 与 `scripts/update-mbti.sh` 均通过 `find ./src -name "moon.pkg"` 自动发现新增子包 `src/flex/`。

## 2. 目标与完成定义

| Task 条目 | 对应核心目标 | 确立方式与判定依据 |
|---|---|---|
| **核心目标 1** | W3C Flexbox Level 1 完整约束求解与盒模型实现 | 契约 `C-01`：`bash scripts/ci.sh` 三后端零警告 100% 通过 + W3C/Taffy/Yoga 全维度几何矩阵测试零偏差 |
| **核心目标 2** | 多趟协商缓存复用、增量协同与纯 MoonBit 边界隔离 | 契约 `C-02`：嵌套文本收缩 `MeasureCache` 计数断言 + 三重诊断归零 + 零 `extern` / 路径零越界 / `.deps/delta` 零改动 |
| **核心目标 3** | 合入 `main` 与干净克隆独立门禁通过 | 契约 `C-03`：普通合并 `origin/main` + GitHub PR `MERGED` + `origin/main` 临时干净克隆运行 `bash scripts/ci.sh` 退出码 `0` |
| `REQ-01`（承重：核心目标 1） | `src/flex/` 子包结构、`FlexSolver` 与 `compute_flex_layout`、`.mbti` | `src/flex/moon.pkg` 依赖审查 + `src/flex/pkg.generated.mbti` 零漂移 + `C-01` / `C-02` |
| `REQ-02`（承重：核心目标 1） | 4 方向、盒模型、`BoxSizing`、`min`/`max`、`aspect_ratio`、稳定 `order`、`Display::None`、`Position::Absolute` 分离 | `M-01` 黑盒/白盒测试 + `C-01` |
| `REQ-03`（承重：核心目标 1） | W3C §9.2–9.4 假想主轴尺寸、§4.5 自动最小尺寸、单行/多行折行与 `gap` | `M-01` 黑盒/白盒测试 + `C-01` |
| `REQ-04`（承重：核心目标 1） | W3C §9.7 弹性伸缩冻结循环（增长/加权收缩/总因子 `< 1.0` / 迭代收敛） | `M-01` 黑盒/白盒测试 + `C-01` |
| `REQ-05`（承重：核心目标 1） | `margin: auto`、`JustifyContent`、`AlignItems`/`AlignSelf`（含 `Baseline` 聚合与 §8.5 向上传播）、`AlignContent`、`WrapReverse` | `M-02` 全维度对齐矩阵与嵌套基线测试 + `C-01` |
| `REQ-06`（承重：核心目标 1） | `Position::Absolute`（padding-box `inset`/静态位置/居中/`aspect_ratio`）与溢出 `content_size` | `M-02` 绝对定位矩阵与溢出 `content_size` 测试 + `C-01` |
| `REQ-07`（承重：核心目标 2） | W3C/Taffy/Yoga 全维度矩阵、嵌套文本收缩 `MeasureCache` 命中计数与 `RelayoutBoundary` 三重归零 | `M-01`/`M-02` 集成与计数断言测试 + `C-01`/`C-02` |
| `REQ-08`（承重：核心目标 2） | 严格限定 `src/flex/` 与 `docs/layout-flex-solver/`、零 `extern`、`.deps/delta` 零改动、三后端零警告 | `C-02` 静态隔离脚本 + `bash scripts/ci.sh` |
| `REQ-09`（承重：核心目标 3） | 普通合并 `origin/main`（禁用 rebase）、PR 合入 `main`、`origin/main` 干净克隆独立核验 | `M-03` 实测与 `C-03` 干净克隆验收 |

- **完成定义**：全部核心目标（1–3）的验收契约（`C-01..C-03`）通过，全部编号要求（`REQ-01..REQ-09`）按原口径达成（无任何放宽），全部风险（`R-01..R-05`）标为 `已退休`，全部里程碑（`M-01..M-03`）经独立验收标为 `已完成`。

## 3. 决定登记

### D-01：独立子包 `src/flex/` 依赖边界与公开接口设计
- **结论**：新建包 `fluxionlab/layout/flex`（`src/flex/`）。`src/flex/moon.pkg` 的产品导入严格限定为 `fluxionlab/layout/geom`、`fluxionlab/layout/style`、`fluxionlab/layout/text`、`fluxionlab/layout/tree`；仅在 `import ... for "test"` 中额外引入 `fluxionlab/delta` 用于驱动 `LayoutTree::new(rt)` 集成测试。公开 API 暴露零状态结构体 `pub struct FlexSolver {}`（提供 `FlexSolver::new() -> FlexSolver` 并 `pub impl @tree.ChildSolver for FlexSolver`）以及顶层纯函数 `pub fn compute_flex_layout(ctx : @tree.LayoutContext, node_id : @geom.LayoutNodeId, input : @tree.LayoutInput) -> @tree.LayoutOutput`。
- **理由**：`FlexSolver` 可直接传入 `LayoutTree::compute_incremental` 供独立使用与单测；`compute_flex_layout` 供 Q-07 根门面统一分派器按 `style.display()` 无包装直调 `Display::Flex` 分支；零状态设计杜绝 Perceus 引用环；严格单向依赖保证与并行 Q-06（`src/grid/`）零冲突。
- **证据位置**：`docs/layout-flex-solver/evidence/d0/tree-seam-audit.txt`（`src/tree/pkg.generated.mbti` `ChildSolver` 签名）。
- **被否的替代方案**：在 `FlexSolver` 内部缓存节点表或直接持有 `LayoutTree` 引用（会破坏 Perceus 无环不变量并绕过 `src/tree` 的集中式 `LayoutCache` 与 `RelayoutBoundary`）。
- **若错的返工后果**：Q-07 根门面无法无环复用 `flex` 求解器，或 `src/flex/moon.pkg` 引入越界依赖导致 `C-02` 失败。

### D-02：主轴/交叉轴坐标抽象、稳定 `order` 排序与流内外分离
- **结论**：内部定义轴向抽象辅助（基于 `is_row = dir.is_row()`、`is_main_reverse = dir.is_reverse()`、`is_cross_reverse = wrap == FlexWrap::WrapReverse`），将 `(width, height)`、`(left/right, top/bottom)` 与 `(column_gap, row_gap)` 统一投影为 `(main, cross)` 逻辑空间：
  - 逻辑 `margin_main_start` / `margin_main_end` 在 `RowReverse` 下映射为 `(right, left)`，在 `ColumnReverse` 下映射为 `(bottom, top)`；
  - 逻辑 `margin_cross_start` / `margin_cross_end` 在 `WrapReverse` 下互换（`Row`+`WrapReverse` 为 `(bottom, top)`，`Column`+`WrapReverse` 为 `(right, left)`）；
  - 物理主轴起点统一采用镜像公式：`!is_main_reverse => content_start + offset`；`is_main_reverse => content_start + inner_main - offset - item_main`；交叉轴行位置采用对称镜像公式处理 `WrapReverse`。
  - 遍历 `ctx.for_each_child` 时，先跳过 `Display::None`，再将 `Position::Absolute` 分离至 `abs_children`（不占行空间、不计入 `gap`），其余入 `flex_items` 并按 `(style.order(), dom_index)` 升序排序以保证同 `order` 严格稳定。
- **理由**：将 4 种 `FlexDirection` × 3 种 `FlexWrap` 归约到同一套无分支不对称的数学映射，消除方向分支重复实现导致的“多副本漂移”缺陷。
- **证据位置**：`src/style/pkg.generated.mbti`（`FlexDirection::is_row`/`is_reverse`、`FlexWrap`、`Position`、`BoxStyle::order`）。
- **被否的替代方案**：为 4 种方向分别复制主轴/交叉轴定位循环（4 份副本极易在 `Reverse` + `margin` + `gap` 边界出现漏改漂移）。
- **若错的返工后果**：`RowReverse`/`ColumnReverse`/`WrapReverse` 与 `margin`/`JustifyContent`/`AlignContent` 组合矩阵出现坐标偏移错误。

### D-03：盒模型百分比解析、`BoxSizing`、`min`/`max` 夹紧与 `aspect_ratio` 跨轴推导
- **结论**：
  - 所有比例百分比均遵循仓库 `src/style` 的 `0.0..1.0` 比例约定（调用 `Dimension::resolve` 与 `LengthPercentage::resolve`）。
  - `padding` 与 `border` 四边百分比均相对包含块宽度（容器自身取 `input.parent_width().unwrap_or(0.0)`，子项取 `container_inner_w.unwrap_or(0.0)`，绝对定位子项取容器 `padding_box_width`）解析并钳制为非负；在 `PerformLayout` 下对当前容器调用 `ctx.set_node_edges(node_id, padding~, border~)` 保持一致。
  - `margin` 非 `Auto` 四边百分比同样相对包含块宽度解析（包含块宽度不定时按 `0.0` 处理），**保留合法负 margin**。
  - `width`/`min_width`/`max_width` 相对包含块宽度、`height`/`min_height`/`max_height` 相对包含块高度；当对应包含块维度为 `None` 时 `Percent` 解析为 `None`（按 `Auto` 处理）。
  - `BoxSizing` 统一转换为 border-box 外部尺寸：`ContentBox` 加上 `padding + border`（原始尺寸先下限钳至 `0.0`），`BorderBox` 直接下限钳至 `padding + border`。
  - 夹紧函数严格遵循 CSS 优先级（`min` 优先于 `max` 且不低于 `padding + border`）：`clamp_border_box(v, min_opt, max_opt, inset) = max(inset, max_opt_or_min(min_opt, min(v, max_opt)))`。
  - `aspect_ratio = r > 0.0` 在仅单轴确定时推导另一轴，严格区分 `BoxSizing`（CSS Sizing L4 §5.1）：`BorderBox` 下 `outer_w = outer_h * r` / `outer_h = outer_w / r`；`ContentBox` 下经由内容框换算 `outer_w = max(0, outer_h - v_inset) * r + h_inset` 与 `outer_h = max(0, outer_w - h_inset) / r + v_inset`，且在另一轴存在 `min`/`max` 约束时按规范将转移上下界纳入夹紧。
- **理由**：与 `src/tree/solver.mbt::resolve_dim_border_box`、CSS 2.1 §8.3–8.4、CSS Sizing L4 §5.1 及 Taffy 语义完全对齐，避免 `ContentBox` 下 `padding+border` 与 `aspect_ratio` 错位。
- **证据位置**：`docs/layout-flex-solver/evidence/d0/tree-seam-audit.txt`（`src/style/dimension.mbt`、`src/tree/solver.mbt`）。
- **被否的替代方案**：在 `ContentBox` 下也直接对 border-box 乘除 `aspect_ratio`（在存在 `padding`/`border` 时违反 CSS Sizing L4 规范）。
- **若错的返工后果**：`BoxSizing::ContentBox` 与 `aspect_ratio` 组合用例几何偏差。

### D-04：W3C §9.2–9.4 假想主轴尺寸、§4.5 自动最小尺寸（惰性 `MinContent`）与多行折行
- **结论**：
  - **容器自身尺寸与内部可用空间解析**：
    - 当 `input.sizing_mode() == InherentSize` 时，由 `input.known_*` 优先、否则由 `style.width`/`height`（经 `aspect_ratio` 与 `min`/`max` 夹紧）得出 `node_outer_w`/`node_outer_h`；当 `input.sizing_mode() == ContentSize` 时忽略容器自身 `style.width`/`height`/`min_*`/`max_*`（仅采用 `input.known_*` 与 `padding+border`），与 `src/tree/solver.mbt` 文本叶约定一致。
    - 容器内部可用空间 `avail_inner_main` 与 `avail_inner_cross` 严格参照 `src/tree/solver.mbt:337-376`（`inner_available_space`）计算，确保 `node_inner_*` 为 `None` 时用容器自身 `max_inner_*` 截断上限：
      - 若 `node_inner_axis` 为 `Some(v)`，取 `Definite(v)`；
      - 否则匹配 `input.available_axis()`：`MinContent => MinContent`；`MaxContent =>` 若 `max_inner_axis` 为 `Some(hi)` 则取 `Definite(hi)`，否则 `MaxContent`；`Definite(aw) => Definite(max(0.0, min_opt(aw, max_outer_axis) - axis_inset))`。
  - **Flex Base Size（W3C §9.2.3）**：按 A（确定 `flex_basis`）→ B（`aspect_ratio` + 确定交叉尺寸）→ C（确定 `style_main`）→ D/E（通过 `ctx.compute_child(ComputeSize, sizing_mode=ContentSize, ...)` 探测，主轴可用空间在容器 `avail_inner_main == MinContent` 时传 `MinContent`，否则传 `MaxContent`；交叉轴在单行确定交叉尺寸且项可拉伸或有确定交叉尺寸时传入已知交叉尺寸，否则对非文本容器传 `avail_inner_cross - margin_cross`，**对所有文本叶节点（判定 `ctx.child_count(c) == 0 && ctx.is_text_node(c) && ctx.text_style(c) is Some(_)`）凡 `known_height == None` 一律传 `available_height = MaxContent`**，见 `D-08`）顺序确定。
  - **自动最小尺寸（W3C §4.5）**：仅当 `style.min_main == Auto` 生效：
    - 若主轴 `overflow != Overflow::Visible`（`Hidden`/`Scroll`/`Clip`），自动最小尺寸为 `main_inset`（内容下界 `0.0`）；
    - 若主轴 `overflow == Overflow::Visible`，按 `min(specified_or_transferred_suggestion, content_size_suggestion)` 并下限钳至 `main_inset`（其中 `content_size_suggestion` 通过 `ComputeSize(ContentSize, avail_main=MinContent)` 测得并受 `max_main` / 转移 `max_cross` 限制；对文本叶当 `known_height == None` 同样传 `available_height = MaxContent`）。
    - **惰性 `MinContent` 优化（与 W3C 数学等价）**：当 `flex_basis == Auto` 且 `style_main == None`（故 `flex_base_size == max_content >= min_content`）时，自动最小尺寸不可能向上推高 `hypothetical_main_size`，因此推迟 `MinContent` 探测直至该行在 §9.7 实际进入收缩分支且该项 `flex_shrink > 0.0`；若行不收缩则省去整趟冗余 `MinContent` 文本测量。
  - **多行分拆（W3C §9.3）**：`NoWrap` 或 `avail_inner_main == MaxContent` 时归为单行；`Wrap`/`WrapReverse` 下当 `avail_inner_main == Definite(limit)`（已含容器自身 `max_inner_main` 截断）时按 `line_main + main_gap + item_outer_hypothetical <= limit + 1e-6` 贪心分行（每行至少 1 项；`MinContent` 下每项独立成行）；`column_gap` 百分比相对容器内宽、`row_gap` 相对容器内高解析（不定时取 `0.0`）。
  - **不定主轴容器用于 §9.7 的目标主轴尺寸（覆盖单行与多行，W3C §9.3 / §9.9.1 / Taffy 对齐）**：
    - 计算全部行中的最大假想主轴跨度 `max_line_hypothetical_main = max_over_lines(sum(item.outer_hypothetical_main) + line_gaps)`（空容器为 `0.0`）；
    - 若 `node_inner_main` 为 `Some(m)`，容器目标主轴尺寸 `target_main = m`；
    - 否则（`node_inner_main == None`），按 `avail_inner_main` 确定上界 `upper_cap`：`Definite(limit) => min_opt(max_inner_main, Some(limit))`，`MaxContent | MinContent => max_inner_main`；取 `target_main = max(0.0, clamp(max_line_hypothetical_main, min_inner_main, upper_cap))`；
    - 无论是单行还是多行（`Wrap`/`WrapReverse`），**每一行**均以该统一的 `target_main` 作为容器内主轴尺寸执行 W3C §9.7 弹性伸缩（单行未溢出且在 `[min, max]` 内时自由空间为 `0.0` 自然包裹；超过 `max_inner_main` 或 `Definite(limit)` 时触发 `flex_shrink`；低于 `min_inner_main` 或多行短行低于 `max_line_hypothetical_main` 时触发 `flex_grow` 填齐行宽）。
- **理由**：`LayoutInput` 无 `is_root` 标志，该统一规则同时精确覆盖单行/多行 × `MinContent`/`MaxContent`/`Definite` × `min`/`max` 约束全部组合（含 `width: Auto + max_width: Px + flex_wrap: Wrap`），并与 `MeasureCache` 深度协同消除无谓 `MinContent` 测量。
- **证据位置**：`src/tree/engine.mbt`（`root_input` 构造）、`src/tree/solver.mbt:337-376`（`inner_available_space`）、`src/text/measure_cache.mbt:29-58`（`axis_compatible`）。
- **被否的替代方案**：无条件在 §9.2 对每个 `flex_basis: auto` 文本项先跑 `MinContent` 再跑 `MaxContent`（未收缩场景会额外多出 100% 跨界文本测量调用），或仅对单行定义不定主轴目标尺寸（会遗漏多行 `Wrap` 场景）。
- **若错的返工后果**：未收缩文本行出现冗余 `measure_calls()`、`width: Auto + max_width + Wrap` 不折行或多行不定宽容器弹性伸缩偏差。

### D-05：W3C §9.7 弹性伸缩冻结循环
- **结论**：严格按 W3C §9.7 实现迭代冻结循环：
  1. 判定方向 `growing = sum(outer_hypothetical) + gaps < target_main`；
  2. 先冻结不可伸缩项（`growing` 时 `flex_grow == 0.0 || flex_base > hypothetical_main`；收缩时 `flex_shrink == 0.0 || flex_base < hypothetical_main`），其 `target_main = hypothetical_main`；
  3. 计算 `initial_free_space`；
  4. 迭代（上限 `n + 1` 次防浮点死循环）：计算 `remaining_free_space` 与未冻结项因子和 `sum_factors`；当 `sum_factors < 1.0` 时按 `initial_free_space * sum_factors` 截断绝对值更小者；增长按 `flex_grow / sum_factors` 分配，收缩按 `scaled_shrink_i = flex_shrink_i * max(0.0, flex_base_i - main_inset_i)`（内弹性基值加权；当 `sum(scaled_shrink) <= 0.0` 时保持 `flex_base` 防除零）；对全部未冻结项应用 `[min_main, max_main, main_inset]` 夹紧并累加 `total_violation`；若 `abs(total_violation) <= 1e-9` 则全部冻结退出，若 `> 0.0` 则冻结所有正违约项（min 违约），若 `< 0.0` 则冻结所有负违约项（max 违约）；若因浮点抵消无严格同号项则冻结全部剩余项退出。
- **理由**：严格遵循 W3C §9.7 规范，保证总因子 `< 1.0`、内基值为 0、多轮连环触碰 `min`/`max` 与 `min > max` 边界下精确收敛且零 `NaN`、零除零、零死循环。
- **证据位置**：W3C CSS Flexbox Level 1 §9.7；`src/style/box_style.mbt`（`flex_grow`/`flex_shrink` 构造时已净化为非负有限值）。
- **被否的替代方案**：单趟按比例缩放后直接截断（在某项触碰 `min`/`max` 后无法将余量重分配给未触碰项，违反 `REQ-04`）。
- **若错的返工后果**：多轮加权 `flex_shrink` 触碰 `min`/`max` 测试用例直接失败。

### D-06：对齐（`margin: auto` / `JustifyContent` / `AlignItems` / `AlignContent`）与首行基线聚合/传播
- **结论**：
  - **主轴对齐（§9.5）**：正自由空间优先被行内 `margin: auto` 均分吸收（吸收后 `free_main` 归 `0.0`，不再叠加油偏移）；无自动外边距时应用 6 种 `JustifyContent`，溢出（`free_main < 0.0`）时遵循 CSS Box Alignment §5.3 安全回退（`SpaceBetween` → `FlexStart`；`SpaceAround`/`SpaceEvenly` → `Center`）。
  - **交叉轴行尺寸与 `AlignContent`（§9.4 & §9.6）**：单行（`NoWrap`）且容器交叉尺寸确定时行交叉尺寸直接取 `container_inner_cross`；多行（`Wrap`/`WrapReverse`）或不定交叉尺寸时按行内非基线项最大外部交叉尺寸与基线组 `max_ascent + max_descent` 之较大值确定；`AlignContent::Stretch` 在确定容器交叉尺寸下将正剩余交叉空间均分加至各行；`NoWrap` 单行不受 `AlignContent` 影响，`Wrap`/`WrapReverse` 多行容器即便仅 1 行仍应用 `AlignContent`（同样遵守负自由空间安全回退）。
  - **项交叉轴拉伸与对齐**：仅当 `resolved_align == Stretch && style_cross == Auto && !margin_cross_start_auto && !margin_cross_end_auto` 时拉伸至 `clamp(line_cross - cross_margins, min_cross, max_cross, cross_inset)`；交叉轴 `margin: auto` 优先吸收项级正自由交叉空间（双 auto 居中、单 auto 推至对侧）；非 auto 时按 `resolved_align`（`FlexStart`/`FlexEnd`/`Center`/`Stretch`/`Baseline`）定位。
  - **首行基线对齐与向上传播（W3C §8.5）**：
    - `Row`/`RowReverse` 下参与 `Baseline` 对齐的项（无 auto 交叉外边距）以 `item_baseline = child_out.first_baseline().unwrap_or(item.target_cross)` 计算 `ascent = margin.top + item_baseline`、`descent = (item.target_cross - item_baseline) + margin.bottom`，统一对齐到 `line_top + line.max_ascent`；`Column`/`ColumnReverse` 下水平交叉轴无垂直基线，`Baseline` 按规范回退为 `FlexStart`。
    - 容器自身 `first_baseline` 向上传播（相对容器 border-box 顶部 `0.0`）：无在流子项返回 `None`；`Row`/`RowReverse` 取首行（有基线对齐项时取其共享基线 `line_y + max_ascent`，否则取首行首项 `item_y + item_baseline`）；`Column`/`ColumnReverse` 取在流首项 `item_y + item_baseline`。
    - **`ComputeSize` 基线保真机制**：当 `input.run_mode() == ComputeSize` 且容器外宽/外高均已知时，若 `child_count == 0` 立即 `O(1)` 早退返回 `first_baseline: None`；若 `child_count > 0` 则完成行/基线计算以返回精确嵌套 `first_baseline`（因非基线场景下父求解器在双轴已知时不会冗余发起 `ComputeSize` 探测，故既无多余遍历又保证嵌套固定尺寸容器在 `ComputeSize` 与 `PerformLayout` 下均精确向上传播基线）。
- **理由**：兼顾 W3C §8.5 嵌套基线精确性与 `ComputeSize` 零冗余调用，避免嵌套固定框容器丢失文本基线。
- **证据位置**：`src/tree/solver.mbt`（`compute_text_leaf_idx` 第 515 行 `first_baseline = Some(brd.top + pad.top + m.first_baseline())`）。
- **被否的替代方案**：`ComputeSize` 双轴已知时无条件早退返回 `first_baseline: None`（会导致 `Column(height: auto) > Row(align_items: Baseline, height: auto) > Box(100x80) > Text` 在 `ComputeSize` 阶段丢基线并算错行高）。
- **若错的返工后果**：多层嵌套首行基线传播用例出现基线偏移或行高误差。

### D-07：`Position::Absolute` 绝对定位与溢出 `content_size` 求解契约
- **结论**：
  - **绝对定位（W3C Flexbox §4.1 & CSS 2.1 §10.3.7/§10.6.4）**：仅在 `PerformLayout` 阶段求解（不影响容器固有尺寸）。包含块为容器 **padding box**（原点 `(border.left, border.top)`，尺寸 `(max(0, outer_w - border.h), max(0, outer_h - border.v))`）。
    - 解析 `inset`（`left`/`right` 相对 `cb_width`，`top`/`bottom` 相对 `cb_height`）、`margin`/`padding`/`border`（百分比相对 `cb_width`）、`style_w`/`min_w`/`max_w`、`style_h`/`min_h`/`max_h`；
    - 尺寸确定：若 `style_w` 为 `Auto` 且 `left`、`right` 均确定，宽度取 `cb_width - left - right - non_auto_margin_x`（再按 `min_w`/`max_w` 与 `h_inset` 夹紧）；高度同理；若仅单轴确定且存在 `aspect_ratio`，按 `D-03` 推导另一轴；仍未定的轴通过 `ctx.compute_child(ComputeSize, sizing_mode=ContentSize, parent_width=Some(cb_width), parent_height=Some(cb_height), ...)` 测得固有尺寸后夹紧；
    - 位置确定：双边 `inset` 均确定时，按 CSS 2.1 §10.3.7 处理 `margin: auto`（双 auto 在 `free >= 0` 时居中、`free < 0` 时起点 margin 为 `0`；单 auto 吸收 `free`）；单边 `inset` 锚定对应边；双边均 `Auto` 时按静态位置回退——主轴依容器 `justify_content`（含 `Reverse` 方向）、交叉轴依 `align_self.resolve(container.align_items)`（含 `WrapReverse`）在容器 **content box** 内定位。
    - 最终调用 `ctx.compute_child(PerformLayout, known_width=Some(w), known_height=Some(h), parent_width=Some(cb_width), parent_height=Some(cb_height), ...)` 并 `ctx.set_child_position(child_id, Point::new(x, y))`。
  - **溢出 `content_size`（CSS Overflow Level 3 §2.2 & `LayoutFrame::padding_box()` 对齐）**：
    - 在容器 **padding box** 坐标系（原点 `(border.left, border.top)`）下统计所有非 `Display::None` 子项（含在流与绝对定位）的未裁剪外延：
      - 若子项为文本叶（`ctx.is_text_node(c)`）且对应轴 `overflow == Visible`：子项相对自身 border-box 的有效跨度为 `max(cw, c_border.left + c_padding.left + ccw + c_padding.right)`（高度对称）；
      - 若子项为容器且对应轴 `overflow == Visible`：子项相对自身 border-box 的有效跨度为 `max(cw, c_border.left + ccw)`（高度对称，因容器自身 `content_size` 已位于其 padding-box 空间，杜绝跨层重复计入 `border`）；
      - 若子项对应轴 `overflow != Visible`：有效跨度即为 `cw` / `ch`；
      - 在流子项右/下边界计入正尾随外边距与容器尾随内边距 `padding.right`/`padding.bottom`（`max(0, cx - border.left + eff_w + max(0, margin.right) + padding.right)`），绝对定位子项直接取 `max(0, cx - border.left + eff_w)`；无可见子项时 `content_size = Size::zero()`。
    - 验证性质：当容器 `padding == 0, border == 0` 时，单行/多行无溢出子项的 `content_size` 精确等于子内容总宽高；当有 `padding` 时，自动尺寸容器满足 `content_size == padding_box.size()`，溢出滚动容器满足 `scroll_range = max(0, content_size - padding_box.size())`。
- **理由**：与 `src/geom/frame.mbt` 的 `LayoutFrame::padding_box()`、`src/tree/solver.mbt` 文本叶 `raw_content_size` 语义及 CSS Overflow Level 3 严密自洽，杜绝嵌套重复加边。
- **证据位置**：`src/geom/pkg.generated.mbti`（`LayoutFrame::padding_box`）、`src/tree/solver.mbt` 第 525 行、`docs/l2-architecture-and-seam-contract.md` §3.2。
- **被否的替代方案**：直接在 border-box 原点对子项 `content_size` 做无区分相加（会在嵌套带 `border`/`padding` 容器时重复叠加边距并使滚动范围偏小/偏大）。
- **若错的返工后果**：下游滚动容器与溢出 `content_size` 断言出现偏移或嵌套越界。

### D-08：多趟协商缓存协同与增量重排零冗余
- **结论**：
  - 文本叶节点判定统一与 `src/tree/solver.mbt:576` 对齐：`is_text_leaf(ctx, c) = ctx.child_count(c) == 0 && ctx.is_text_node(c) && ctx.text_style(c) is Some(_)`。
  - 所有子项在 `PerformLayout` 阶段的最终调用统一传递精确 `known_width = Some(final_w)`、`known_height = Some(final_h)`、`available_width = Definite(final_w)`、`available_height = Definite(final_h)`、`sizing_mode = ContentSize`（确保文本叶与嵌套容器直接采用父 Flex 已解析并夹紧好的目标外框）。
  - **面向文本叶的 `ComputeSize` 高度约束统一用 `MaxContent`**：在 `D-04`（§9.2 `flex_basis: auto` / §4.5 `MinContent` 探测）及 `Row` 交叉轴探测阶段，凡目标节点为文本叶且 `known_height == None`，**无论父容器交叉轴是否确定，一律传入 `available_height = AvailableSpace::MaxContent`**（仅对非文本容器子项按父容器 `avail_inner_h` 传递）。理由：由 `src/text/measure_cache.mbt:35-56`（`axis_compatible`）可知，缓存槽位 `entry_req_h = MaxContent` 对任意 `Definite(v_req)` 在 `entry_actual_h <= v_req + cache_tol` 时均直接命中；因此随后的 `PerformLayout(Definite(target_main), Definite(final_h))` 在所有 `final_h >= actual_h` 场景（包括文本折行高度超过定高容器、或被更高兄弟拉伸使 `final_h > avail_inner_h`）均 100% 命中前序 `MeasureCache` 槽位、零多余 `TextMeasurer::measure` 调用；唯一合法重新测量情形为显式 `max_height`/定高截断强制 `final_h < actual_h`（高度收缩约束改变，需按新高度重测）。
  - 文本项若在 `Row` 下参与 `Baseline` 对齐且已定主轴宽度，可在交叉轴探测阶段一次性复用 `ComputeSize` 返回的 `size` 与 `first_baseline`，仅在最终 `PerformLayout` 阶段采纳 `ShapedTextId`（命中同一缓存槽位，零冗余测量、零早释）。
- **理由**：精准匹配 `src/text/measure_cache.mbt::axis_compatible` 的单向包含规则与 `VirtualTextMeasurer` 水平折行语义（`evidence/d1/c02-qualification.txt` 已核实 `VirtualTextMeasurer` 不按 `available_height` 改变折行），从根因消除定高容器溢出或兄弟拉伸场景下的二次测量未命中。
- **证据位置**：`src/text/measure_cache.mbt:29-58`、`src/tree/solver.mbt:473-530`、`docs/layout-flex-solver/evidence/d1/c02-qualification.txt`。
- **被否的替代方案**：在定高 `Row` 容器对文本叶探测传 `available_height = Definite(avail_inner_h)`（当 `final_h > avail_inner_h` 时必触发 `axis_compatible` 返回 `false` 造成多余测量，已由 `B-01` 证伪）。
- **若错的返工后果**：嵌套文本收缩折行或定高容器溢出/兄弟拉伸测试出现多余 `measure_calls()` 导致 `C-02` 失败。

### D-09：`src/flex/` 模块拆分与测试组织
- **结论**：在 `src/flex/` 内按高内聚职责拆分为 4 个源码文件与 2 个测试文件（由 `bash scripts/update-mbti.sh` 自动生成 `pkg.generated.mbti`）：
  - `src/flex/moon.pkg`：包配置（产品 4 依赖 + 测试 `fluxionlab/delta`）；
  - `src/flex/axis.mbt`：主轴/交叉轴投影、边缘/尺寸/百分比/`BoxSizing`/`aspect_ratio`/`min`-`max` 纯函数原语；
  - `src/flex/sizing.mbt`：容器尺寸解析、Flex Item 数据结构、W3C §9.2 假想尺寸与 §4.5 惰性自动最小尺寸、§9.3 多行分拆、§9.7 弹性伸缩冻结循环；
  - `src/flex/flex.mbt`：`FlexSolver`、`compute_flex_layout` 完整管线、§9.4–9.6 交叉轴/主轴对齐、`margin: auto`、首行基线聚合与 §8.5 传播、溢出 `content_size` 汇总；
  - `src/flex/absolute.mbt`：`Position::Absolute` padding-box 尺寸/位置/静态回退/居中求解；
  - `src/flex/flex_wbtest.mbt`（白盒测试：轴投影、`BoxSizing`/`aspect_ratio`、冻结循环极端边界、总因子 `< 1.0` 与零内基值收敛）；
  - `src/flex/flex_test.mbt`（黑盒集成测试：通过 `LayoutTree::compute_incremental` + `VirtualTextMeasurer` 验证全部 W3C/Taffy/Yoga 几何矩阵、嵌套文本缓存计数、嵌套基线传播、绝对定位、溢出 `content_size`、`RelayoutBoundary` 局部重排与三重诊断归零）。
- **理由**：单文件职责清晰、无跨文件循环依赖，便于 M-01 / M-02 渐进交付与验收者对抗审查。
- **证据位置**：`AGENTS.md` MoonBit 1.0 Conventions。
- **被否的替代方案**：单 2,000 行巨型 `flex.mbt` 文件（可读性与审查维护性差）。
- **若错的返工后果**：低（仅内部组织，不影响公开 `.mbti` 契约）。

## 4. 风险清单

| 编号 | 状态 | 不确定的量 | 依赖它的决定 | 消除方式与触发分支 |
|---|---|---|---|---|
| **R-01** | **已退休**（`d0`） | 基线 `522b44a` 三后端门禁是否全绿、`.deps/delta` 只读链接与 `scripts/ci.sh` / `update-mbti.sh` 自动发现新子包是否正常 | `D-01`、`M-01..M-03` | 立项期已实测 `bash scripts/ci.sh` 三后端 `84/84` 全绿、中位 `421 ms`，核实 `find ./src -name "moon.pkg"` 自动发现且 `.deps/delta` 零改动（证据：`evidence/d0/baseline-ci.txt`）。 |
| **R-02** | **已退休**（`d0`） | 在严禁修改 `src/tree/` 与 `src/text/` 的前提下，既有 `LayoutContext` / `LayoutInput` / `MeasureCache` 契约是否完全支持无冗余文本缓存、嵌套基线与绝对定位 padding-box 百分比解析 | `D-03`、`D-04`、`D-06`、`D-07`、`D-08` | 立项期已逐行审计 `src/tree/{solver,engine,layout_cache}.mbt`、`src/text/measure_cache.mbt` 与 `src/style/dimension.mbt`，确认全部接缝能力完备（证据：`evidence/d0/tree-seam-audit.txt`）。 |
| **R-03** | **已退休**（`Cycle 2`） | W3C §9.2–9.4 / §9.7 复杂交互边界（`BoxSizing` × `aspect_ratio` × §4.5 自动最小尺寸惰性探测 × 多轮 `min`/`max` 加权冻结重分配 × 总因子 `< 1.0` × 嵌套文本收缩折行 `MeasureCache` 命中）是否存在几何偏差、浮点不收敛或冗余测量 | `D-03`、`D-04`、`D-05`、`D-08` | 已于 `Cycle 2` 经干净克隆 `decd8e3` 独立复验与 4 组三后端对抗变体探针全绿退休（`DEF-01..DEF-03` 全部结构性闭合，三后端 `99/99` 零警告通过、`C-02` 4/4 全绿、三重诊断归零，证据：`evidence/cycle-2/accept-c2.txt`）。 |
| **R-04** | **已退休**（`Cycle 4`） | 全维度对齐矩阵（4 方向 × 3 折行 × 6 `JustifyContent` × 5 `AlignItems` × 7 `AlignContent`）、多层嵌套首行基线传播、`Position::Absolute` 全组合、溢出 `content_size` 与 `LayoutTree` `RelayoutBoundary` 集成下是否存在偏差或三重诊断泄漏 | `D-02`、`D-06`、`D-07` | 已于 `Cycle 4` 经干净克隆 `d5b8fa5` 独立复验与 3 组 12 个跨后端对抗变体探针全绿退休（`DEF-04`/`DEF-05` 全部先红后绿闭合，三后端 `112/112` 零警告通过、对抗探针三后端 `31/31` 全绿、`C-02` 4/4 全绿、三重诊断归零，证据：`evidence/cycle-4/accept-c4.txt`）。 |
| **R-05** | **已退休**（`Cycle 5`） | 并行推进的 Q-06（`src/grid/`）或队列状态提交在 `origin/main` 前进后，本分支普通合并 `origin/main` 与 PR 合入是否零冲突且在 `origin/main` 干净克隆上全绿 | `D-01`、`M-03` | 已于 `Cycle 5` 经普通合并 `origin/main`（含 Q-06 `src/grid/`，零冲突、无 rebase）、GitHub PR #6 `MERGED`（合并提交 `e83777a628dda22fd32cab4b19a4c149e2b374c9`，`e83777a^1..e83777a` 零越界）及远端 `origin/main` 独立 `/tmp` 干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）实测 `bash scripts/ci.sh` 三后端 `144/144` 零警告全绿与 `C-02` 4/4 全绿正式退休（证据：`evidence/cycle-5/accept-c5.txt`）。 |

## 5. 验收契约

### C-01（对应核心目标 1：W3C Flexbox Level 1 完整约束求解与盒模型）
- **人口权威来源**：仓库内由 `find ./src -name "moon.pkg"` 派生的全部子包（含新建 `src/flex/`）以及 `src/flex/flex_test.mbt`、`src/flex/flex_wbtest.mbt` 中按 W3C Flexbox / Taffy / Yoga 规范建立的全部确定性测试与全维度矩阵。
- **信任基**：MoonBit 1.0 编译器与三后端测试运行器（`native` / `js` / `wasm-gc`）、仓库权威门禁 `scripts/ci.sh` 与 `scripts/update-mbti.sh`、已合入主干的前置包 `src/geom` / `src/style` / `src/text` / `src/tree`。
- **未知即失败**：任何编译警告（`--deny-warn`）、格式漂移（`moon fmt --check`）、`.mbti` 漂移或未跟踪文件、任意后端单测失败或跳过、几何断言偏差均直接判失败。
- **残余容忍**：`0`（抄自 Task 价值判断）。
- **资格化方式**：A 类可执行门禁；正向对照为 `bash scripts/ci.sh` 在三后端全绿退出 `0`，负向对照为任一缺陷复现测试先红验证及 `--deny-warn`/`.mbti` 漂移拦截。
- **命令清单与预期**：
  ```bash
  bash scripts/ci.sh
  ```
  预期：退出码 `0`，`native` / `js` / `wasm-gc` 三后端测试 100% 通过、0 警告、`.mbti` 零漂移。
- **一次真实切片上的运行（基线 `d0`，证据：`evidence/d0/contract-slice-run.txt`）**：
  - 成员数：6 个既有子包 / 84 个测试 × 3 后端；
  - 计数：通过 `84/84`（三后端全绿）、失败 `0`、未知 `0`；
  - 实测单位成本（5 次样本）：`426ms, 421ms, 424ms, 415ms, 421ms`，**中位 `421 ms`**（冷编译首跑 `3.13 s`）。

### C-02（对应核心目标 2：多趟缓存复用、增量协同与纯 MoonBit 强隔离）
- **人口权威来源**：`src/flex/` 下全部 `.mbt` 源码文件（全形态 `extern` 扫描）、`src/flex/moon.pkg` 导入区块（产品与测试依赖边界）、`git diff --name-only <base>..HEAD` 全部改动路径、`.deps/delta` 工作树状态，以及 `src/flex/flex_test.mbt` 中的嵌套文本 `MeasureCache` 计数、`RelayoutBoundary` 局部访问计数与三重诊断归零测试。
- **信任基**：POSIX `git` / `node`、仓库门禁 `scripts/ci.sh`、`@text.VirtualTextMeasurer` 计数器与 `assert_clean()`、`@tree.RetainedDiagnostics::is_clean()`、`@delta.Runtime::diagnostics().is_clean()`。
- **未知即失败**：`src/flex/*.mbt` 去除 `//` 行注释后出现任何 `extern` 关键字令牌（覆盖 `extern "js"` / `"C"` / `"c"` / `"wasm"` / `"wasm-gc"`、裸 `extern fn`、`extern type`、`pub extern type` 等全形态）、`src/flex/moon.pkg` 出现任何非白名单导入包或未识别导入目标/语法指令、任何越界改动路径（不在 `src/flex/` 或 `docs/layout-flex-solver/`）、任何 `.deps/delta` 改动、任何多余 `measure_calls()` 或非零诊断残留均判失败。
- **残余容忍**：`0`（抄自 Task 价值判断）。
- **资格化方式**：已在 `d1` 对全形态 `extern` 扫描与 `src/flex/moon.pkg` 严格解析器完成正/负向对照资格化（现有 40 个 `.mbt` 文件与合法 `moon.pkg` 均 `0` 报错，合成的 7 种 `extern` 形态与 5 类非法 `moon.pkg` 配置全部被精确拦截，证据：`evidence/d1/c02-qualification.txt`）；路径隔离过滤器已在 `d0` 完成正/负向资格化（证据：`evidence/d0/contract-slice-run.txt`）。
- **命令清单与预期**：
  ```bash
  # 1. 全形态零 extern 扫描（src/flex/ 下全部 .mbt，去除 // 行注释后禁止出现 extern 关键字令牌）
  node -e '
    const fs = require("fs"), path = require("path");
    const hits = [];
    for (const f of fs.readdirSync("src/flex").filter(x => x.endsWith(".mbt"))) {
      const p = path.join("src/flex", f);
      fs.readFileSync(p, "utf8").split(/\r?\n/).forEach((line, i) => {
        const code = line.replace(/\/\/.*$/, "");
        if (/(?:^|[^A-Za-z0-9_])extern(?:$|[^A-Za-z0-9_])/.test(code)) hits.push(`${p}:${i+1}: ${line.trim()}`);
      });
    }
    if (hits.length) { console.error(hits.join("\n")); process.exit(1); }
  '
  # 2. src/flex/moon.pkg 严格导入边界检查（产品仅限 geom/style/text/tree；test/wbtest 仅额外允许 delta；未知即失败）
  node -e '
    const fs = require("fs");
    const prod = new Set(["fluxionlab/layout/geom","fluxionlab/layout/style","fluxionlab/layout/text","fluxionlab/layout/tree"]);
    const test = new Set([...prod, "fluxionlab/delta"]);
    const stripped = fs.readFileSync("src/flex/moon.pkg", "utf8").replace(/\/\/.*$/gm, "");
    const re = /import\s*\{([^}]*)\}(?:\s*for\s*"([^"]+)")?/g;
    const errs = []; let m, any = false;
    while ((m = re.exec(stripped)) !== null) {
      any = true;
      const t = m[2] || "prod";
      const allow = t === "prod" ? prod : (t === "test" || t === "wbtest") ? test : null;
      if (!allow) { errs.push("unknown target: " + t); continue; }
      for (const e of m[1].split(/\r?\n/).map(s => s.trim()).filter(Boolean)) {
        const pm = e.match(/^"([^"]+)"(?:\s+as\s+@[A-Za-z0-9_]+)?,?$/);
        if (!pm) errs.push("unrecognized entry: " + e);
        else if (!allow.has(pm[1])) errs.push(`forbidden ${t} import: ${pm[1]}`);
      }
    }
    if (!any) errs.push("no import block found");
    if (stripped.replace(re, "").trim().length) errs.push("unexpected moon.pkg content");
    if (errs.length) { console.error(errs.join("\n")); process.exit(1); }
  '
  # 3. 路径隔离与 .deps/delta 只读检查
  test -z "$(git diff --name-only 522b44a0bee83ea800ae0266f67ab135487987c7..HEAD | grep -vE '^(src/flex/|docs/layout-flex-solver/)')"
  git -C .deps/delta diff --exit-code
  # 4. 全量门禁与缓存/三重诊断单测
  bash scripts/ci.sh
  ```
  预期：全部命令退出码 `0`（注：M-03 普通合并 `origin/main` 后，路径隔离核验改为核对 PR 合并提交 `<merge_commit>^1..<merge_commit>` 仅含本任务归属目录）。
- **一次真实切片上的运行（`d0`/`d1`，证据：`evidence/d0/contract-slice-run.txt`、`evidence/d1/c02-qualification.txt`）**：
  - 成员数：现有 6 包 40 个 `.mbt` 文件 + `src/tree/moon.pkg` 与合法 `src/flex/moon.pkg` 模板 + 基线 diff + `.deps/delta`；
  - 计数：正向通过 `4/4`（`0` extern、`0` `moon.pkg` 越界、`0` 路径越界、`0` `.deps/delta` 改动），负向拦截通过 `13/13`（7 种 `extern` + 5 类 `moon.pkg` + 1 越界路径），失败 `0`、未知 `0`；
  - 实测单位成本：`< 150 ms`（静态检查全套）+ `421 ms`（`ci.sh`）。

### C-03（对应核心目标 3：合入 `main` 与干净克隆独立核验）
- **人口权威来源**：GitHub 仓库 `fluxionlab/layout` 上 `head=layout-flex-solver, base=main` 的 PR 合并态与 `origin/main` 最新提交的完整临时干净克隆目录。
- **信任基**：GitHub CLI `gh`、`git`、上游只读路径 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta` 与仓库门禁 `scripts/ci.sh`。
- **未知即失败**：PR 非 `MERGED`、存在 rebase 篡改历史、合并提交引入越界文件或临时干净克隆上 `bash scripts/ci.sh` 非零退出均判失败。
- **残余容忍**：`0`。
- **资格化方式**：A 类可执行门禁；在独立 `/tmp` 干净克隆运行完整 `bash scripts/ci.sh` 验证无工作区缓存污染。
- **命令清单与预期**：
  ```bash
  gh pr view layout-flex-solver --json state,mergeCommit,baseRefName,headRefName
  # 在独立临时干净克隆目录（checkout origin/main，设置 DELTA_DIR=/Users/draco/Work/fluxionlab/delta）执行：
  bash scripts/ci.sh
  ```
  预期：PR 状态为 `MERGED`、`baseRefName == "main"`，干净克隆上 `bash scripts/ci.sh` 退出码 `0`（三后端零警告全绿）。
- **一次真实切片上的运行（基线 `d0`，证据：`evidence/d0/contract-slice-run.txt`）**：
  - 核实 `git remote -v`（`git@github.com:fluxionlab/layout.git`）、`git fetch origin` 通过、`origin/main` 可达（`da149df`）、`gh auth status` 已登录可用；
  - 计数：前置通道检查通过 `3/3`、失败 `0`、未知 `0`；预计干净克隆冷运行单位成本约 `3–5 s`（参考 Q-04 终验实测 `3 s`）。

## 6. 圈计划

| 里程碑 | 状态 | 前置 | 覆盖要求 | 退休风险 | 进度量 | 估算圈数 | 初始步划分 |
|---|---|---|---|---|---|---|---|
| **M-01** | 已完成 | 无 | `REQ-01..04`, `REQ-08`（及 `REQ-07` 核心弹性/文本缓存子集） | `R-03` | `remaining-milestones(down)` | 1–2 圈 | `M-01 Step 1` |
| **M-02** | 已完成 | `M-01` | `REQ-05..08`（全维度矩阵、嵌套基线、绝对定位、`content_size`、增量与三重归零） | `R-04` | `remaining-milestones(down)` | 1–2 圈 | `M-02 Step 1` |
| **M-03** | 已完成 | `M-02` | `REQ-08`, `REQ-09`（普通合并 `origin/main`、PR 合入 `main`、干净克隆终验） | `R-05` | `remaining-milestones(down)` | 1 圈 | `M-03 Step 1` |

### M-01（竖切片：子包底座、核心 W3C Flexbox 弹性求解、多行折行与文本缓存验证）
- **可观察结果**：
  1. 新建 `src/flex/{moon.pkg,axis.mbt,sizing.mbt,flex.mbt,flex_wbtest.mbt,flex_test.mbt}` 并通过 `bash scripts/update-mbti.sh` 生成 `src/flex/pkg.generated.mbti`；暴露 `FlexSolver`（实现 `@tree.ChildSolver`）与 `compute_flex_layout`。
  2. 端到端跑通 `LayoutTree::compute_incremental` 下的 W3C Flexbox 核心管线：4 种 `FlexDirection`、`BoxSizing`（`BorderBox`/`ContentBox`）、`padding`/`border`/`margin` 百分比解析、`min`/`max` 夹紧（`min` 优先于 `max`）、`aspect_ratio` 跨轴推导、稳定 `order` 排序、`Display::None` 跳过与 `Position::Absolute` 分离（先留基础占位或在 M-02 补齐全部绝对定位矩阵）、W3C §9.2–9.4 假想主轴与 §4.5 惰性自动最小尺寸（`Overflow::Visible` vs `Hidden`/`Scroll`/`Clip`）、`NoWrap`/`Wrap`/`WrapReverse` 多行折行与 `column_gap`/`row_gap`、W3C §9.7 弹性伸缩冻结循环（`flex_grow` / 加权 `flex_shrink` / 总因子 `< 1.0` / 多轮 `min`-`max` 冻结收敛 / 零内基值防除零），以及基础主轴/交叉轴定位。
  3. 单元测试覆盖上述全部机制并包含「嵌套文本在 Flex 收缩下自动折行撑高交叉轴且命中 `MeasureCache`（断言精确 `VirtualTextMeasurer::measure_calls()` 且 `assert_clean()` 通过）」的真实端到端切片验证。
- **验收命令**：`C-01`（`bash scripts/ci.sh`）+ `C-02`（静态零 `extern`、路径隔离、4 产品依赖边界、`.deps/delta` 零改动）。
- **量反映不了的完成条件**：`src/flex/pkg.generated.mbti` 已由 `bash scripts/update-mbti.sh` 同步提交零漂移；对抗性审查在冻结循环、自动最小尺寸、`BoxSizing`×`aspect_ratio` 与文本缓存计数上零阻塞实现缺陷。
- **初始步划分**：`M-01 Step 1`（一次工作会话完成全部实现、`.mbti` 生成与测试提交，预期 6–9 分钟；因单步验收固定成本约 3–4 分钟，合并为一步竖切不拆分细碎子步）。

### M-02（全维度对齐矩阵、首行基线对齐/传播、绝对定位、溢出 `content_size` 与增量零泄漏）
- **可观察结果**：
  1. 完整实现并全量测试：主轴/交叉轴 `margin: auto`、全部 6 种 `JustifyContent` × 5 种 `AlignItems`/`AlignSelf`（含 `Baseline` 聚合与 W3C §8.5 多层嵌套首行基线向上传播，`ComputeSize` 与 `PerformLayout` 一致）× 7 种 `AlignContent` × 4 种 `FlexDirection` × 3 种 `FlexWrap`（含负自由空间安全回退与 `WrapReverse`）。
  2. 新建 `src/flex/absolute.mbt`，完整实现 `Position::Absolute` 子项基于容器 padding box 的 `inset` 对边拉伸、单边锚定、缺省静态位置对齐回退、`aspect_ratio`、`min`/`max` 夹紧与 `margin: auto` 居中。
  3. 完整实现 `D-07` 定义的容器未裁剪溢出 `content_size` 求解（覆盖在流子项、可见溢出嵌套子容器、文本叶与绝对定位子项）。
  4. 补齐与 `LayoutTree` 结合的 `RelayoutBoundary` 局部增量重排（验证修改局部边界内节点时 `visited_nodes` 受限于局部子树且零多余文本测量）、高分屏 `scale_factor` 像素对齐相邻零裂缝及三重诊断归零（`VirtualTextMeasurer::assert_clean()` + `LayoutTree::diagnostics().is_clean()` + `@delta.Runtime::diagnostics().is_clean()`）测试。
- **验收命令**：`C-01` + `C-02`。
- **量反映不了的完成条件**：对齐 W3C Flexbox / Taffy / Yoga 的全维度测试矩阵无遗漏项；对抗性审查在基线传播、绝对定位、`content_size` 与 `RelayoutBoundary` 集成上零阻塞缺陷。
- **初始步划分**：`M-02 Step 1`（一次工作会话完成实现与全维度测试提交，预期 6–9 分钟）。

### M-03（普通合并 `origin/main`、PR 合入 `main` 与 `origin/main` 干净克隆独立终验）
- **可观察结果**：
  1. 在 `layout-flex-solver` 分支执行 `git fetch origin && git merge --no-edit origin/main`（禁用 rebase），本地全量 `bash scripts/ci.sh` 三后端零警告通过后推送 `origin layout-flex-solver`。
  2. 执行 `gh pr create --base main --head layout-flex-solver --fill` 与 `gh pr merge layout-flex-solver --merge` 正式合入 `main`（不阻塞等待远端云端 runner）。
  3. 验收者在 `origin/main` 独立临时干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）运行 `bash scripts/ci.sh` 通过并复核合并提交零越界、零 `extern`、`.deps/delta` 零改动。
- **验收命令**：`C-01` + `C-02`（以 `<merge_commit>^1..<merge_commit>` 核验路径边界）+ `C-03`。
- **量反映不了的完成条件**：PR 为 `MERGED`、历史无 rebase、临时干净克隆无缓存污染验证通过。
- **初始步划分**：`M-03 Step 1`（预期 2–4 分钟）。

## 7. 估算与硬预算

- **预计总圈数 `C = 5`**（下一次核对点：`M-01` 完成后按实测周期与缺陷数核对）：
  - **依据（引用本仓前序同规模任务 Q-04 `layout-arena-tree` 终态总结实测单位成本，`docs/layout-arena-tree/retro.md` 第 476–481 行）**：
    - 独立评审均值：`3.5 分钟/次`；
    - 工作者均值：`4.4 分钟/步`（大核心实现步 `5–8 分钟`，缺陷续做步 `3–3.5 分钟`，PR 合入步 `2.5 分钟`）；
    - 验收者均值：`3.4 分钟/圈`（含干净克隆建环境、三后端 CI 与对抗探针）；
    - 运行期复评频率：`0 / 5 = 0.0`；
    - `bash scripts/ci.sh` 实测单次增量 `421 ms` / 冷编译 `3.13 s`（`evidence/d0/contract-slice-run.txt`）。
  - **分里程碑圈数假设**：`M-01` 预计 1–2 圈（预留 1 圈对抗审查缺陷闭环），`M-02` 预计 1–2 圈（预留 1 圈对齐/基线/绝对定位边界闭环），`M-03` 预计 1 圈，合计 `C = 5` 圈；预计总活动墙钟约 35–48 分钟。
- **硬预算（来源于 Task 价值判断，不可上调）**：
  - **付费验证费用上限**：`0 美元`；**当前已用量**：`0 美元`。
  - **圈数/时间硬上限**：Task 未设硬上限（`C = 5` 仅作进度估算参照）。
