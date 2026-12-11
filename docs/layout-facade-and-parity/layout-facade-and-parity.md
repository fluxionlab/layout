```text
status: 已完成
design-round: 0/3
cycle: 3/4
current-milestone: M-03
milestones: 3/3
risks: 5/5
progress: remaining-milestones(down): 3, 2, 1, 0
reentries: 0
next-step: 已完成（全部里程碑已完成、全部风险已退休；交主 agent 补充终态总结、回推文档提交至 main 并执行队列接力）
```

# 统一布局引擎门面与全栈跨模块一致性门禁（`layout-facade-and-parity` / Q-07）设计文档

## 1. 背景与基线

- **任务来源**：队列文档 `/Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md`「各项共同约定」与「Q-07 正文」，任务文件 [`docs/layout-facade-and-parity/layout-facade-and-parity-task.md`](layout-facade-and-parity-task.md)。
- **Git 与工作树基线**（证据：[`evidence/d0/baseline-ci.txt`](evidence/d0/baseline-ci.txt)）：
  - 基线提交：`60ad0dbdce1af151e6312b1c25a3a2b23e6e16e3`（分支 `layout-facade-and-parity`，从 `main` 切出）。
  - 工作树状态：除新建任务目录 `docs/layout-facade-and-parity/` 外完全干净；上游 `.deps/delta` 零改动（`delta_dirty_files=0`）。
- **前置子包基线**（证据：[`evidence/d0/exports-inventory.txt`](evidence/d0/exports-inventory.txt)、[`evidence/d0/pure-moonbit-qual.txt`](evidence/d0/pure-moonbit-qual.txt)）：
  - `src/{geom,style,text,wire,tree,flex,grid}/` 共 7 个单向无环子包已全部合入 `main`，共导出 `110` 个公开符号，子包间 **0 处命名冲突**。
  - 全仓 `55` 个 `.mbt` 源文件经正则扫描 **0 处 `extern` 声明**（100% 纯 MoonBit）。
  - 根包 `src/` 当前仅有 `version() -> String` 与 1 个 `@delta` 烟雾测试，`README.mbt.md` 仅有 1 个 `version()` doctest。
- **门禁基线实测**（证据：[`evidence/d0/baseline-ci.txt`](evidence/d0/baseline-ci.txt)）：
  - `bash scripts/ci.sh`：通过，`native` / `js` / `wasm-gc` 三后端均为 `Total tests: 144, passed: 144, failed: 0`，零警告，`.mbti` 零漂移（暖缓存墙钟 `454 ms`）。
  - 三后端 `--release` `moon test`（覆盖全子包与 `README.mbt.md`）：`native`（`74 ms`）、`js`（`139 ms`）、`wasm-gc`（`89 ms`）全部 `144/144` 通过。

## 2. 目标与完成定义

| Task 目标 / 编号要求 | 承重关系 | 确立方式（契约与测试） | 归属里程碑 |
|---|---|---|---|
| **核心目标 1**：统一布局引擎与正交顶层门面 | 顶层目标 | 契约 `C-01`（`bash scripts/ci.sh` + 导出面零泄漏检查 + 仅导入 `@layout` 与 `@delta` 黑盒测试与 `README.mbt.md` doctest） | `M-01` |
| **REQ-01** 统一 `@tree.ChildSolver` 分派器与任意深度嵌套互操作 | 承重：核心目标 1 | `UnifiedSolver`（`Flex` / `Grid` / `Block` / `None`）白盒测试 + `M-01` 4+ 层嵌套黑盒测试 + `C-01` | `M-01` |
| **REQ-02** `LayoutEngine` 顶层门面与 UTF-16 查询/二进制转发 | 承重：核心目标 1 | `LayoutEngine` 全 API 与 `caret_rect`/`selection_rects`/`hit_test_point`/`compute_wire` 黑盒测试 + `C-01` | `M-01` |
| **REQ-03** 根包正交重导出与 `src/pkg.generated.mbti` 洁净门禁 | 承重：核心目标 1 | `src/reexports.mbt` + `src/builders.mbt` + `bash scripts/update-mbti.sh` + `C-01` 导出面零泄漏静态门禁 | `M-01` |
| **REQ-04** 可执行 `README.mbt.md` 文档示例 | 承重：核心目标 1 | `README.mbt.md` `mbt check` doctest 纳入 `bash scripts/ci.sh` 与三后端 `--release` 执行 | `M-01` |
| **核心目标 2**：全栈一致性、高分屏闭合、增量复杂度与双重零泄漏门禁 | 顶层目标 | 契约 `C-02`（`bash scripts/ci.sh` + 三后端 `--release` `moon test` 全量通过） | `M-01`, `M-02` |
| **REQ-05** 4+ 层 `Flex <-> Grid <-> Text` 交替嵌套与一次塑形复用门禁 | 承重：核心目标 2 | `src/facade_nesting_test.mbt` 4+ 层工作台黑盒测试 + 零冗余 `measure_calls()` + UTF-16 代理对查询 + 退役归零 + `C-02` | `M-01` |
| **REQ-06** 高分屏无裂缝像素网格闭合门禁 | 承重：核心目标 2 | `src/parity_stress_test.mbt` `1.25x`/`1.5x`/`2.0x`/`3.0x` Grid `1fr 2fr 1fr` + Flex 三等分嵌套物理像素边缘闭合断言 + `C-02` | `M-02` |
| **REQ-07** 5,000+ 节点严格 `O(|Δ_layout|)` 增量复杂度与扁平二进制门禁 | 承重：核心目标 2 | `src/parity_stress_test.mbt` 5,000+ 节点含 `RelayoutBoundary` 树（静态 `visited_nodes == 0` / 局部 `< 50` / `WireEncoder` 往返等价 / `RxList` `splice`+`reorder` 且 `Remove` 先于 `Upsert`）+ `C-02` | `M-02` |
| **REQ-08** 2,000+ 轮 Perceus 与 `@delta` 双重零泄漏三后端 `--release` 压力门禁 | 承重：核心目标 2 | `src/parity_stress_test.mbt` 2,000+ 轮确定性种子压力循环，debug 与 `--release` 三后端三重诊断归零 + `C-02` | `M-02` |
| **核心目标 3 / REQ-09** 纯 MoonBit、只读 `.deps/delta` 与 PR 合入 `main` 干净克隆验收 | 承重：核心目标 3 | 契约 `C-03`（零 `extern`、`.deps/delta` 零改动、普通合并 `origin/main` + `gh pr merge --merge` + `origin/main` 干净克隆全量 debug & `--release` 复验） | `M-03` |

- **完成定义**：全部核心目标契约 `C-01..C-03` 通过、全部风险 `R-01..R-05` 标为 `已退休`、全部里程碑 `M-01..M-03` 标为 `已完成`，且无未闭合阻塞缺陷。

## 3. 决定登记

### D-01：根包 `src/` 模块划分与依赖边界

- **结论**：根包 `src/` 拆分为职责清晰的 5 个产品源码文件与 3 个测试文件：
  - `src/layout.mbt`：保留 `version() -> String`。
  - `src/reexports.mbt`：通过 MoonBit `pub using` 聚合重导出 7 个子包的核心公开类型、错误、Trait 与函数。
  - `src/dispatcher.mbt`：无状态统一 `@tree.ChildSolver` 实现 `UnifiedSolver` 与 `compute_block_layout`。
  - `src/engine.mbt`：顶层门面 `LayoutEngine`（封装 `@tree.LayoutTree`、`UnifiedSolver`、`@wire.WireEncoder`、UTF-16 文本查询转发及诊断接口）。
  - `src/builders.mbt`：面向下游 L3 的人体工学样式/尺寸/轨道构建器辅助函数。
  - `src/dispatcher_wbtest.mbt`（白盒）：`Display::Block` 与分派器边界细节单元测试。
  - `src/facade_nesting_test.mbt`（黑盒，仅使用 `@layout` 与 `@delta`）：`M-01` 门面单包可用性、4+ 层 `Flex <-> Grid <-> Block <-> Text` 工作台嵌套、一次塑形复用、UTF-16 代理对查询与退役归零测试。
  - `src/parity_stress_test.mbt`（黑盒，仅使用 `@layout` 与 `@delta`）：`M-02` 高分屏 `1.25x/1.5x/2.0x/3.0x` 无裂缝嵌套、5,000+ 节点 `O(|Δ_layout|)` + 二进制往返、`RxList` `splice`/`reorder` 及 2,000+ 轮三重零泄漏压力门禁测试。
  - `src/moon.pkg`：生产 `import` 仅导入直接用到的 `fluxionlab/delta/core`、`fluxionlab/delta/list` 与 `fluxionlab/layout/{geom,style,text,tree,flex,grid,wire}`（严格避免 `--deny-warn` 未用导入警告）；`for "test"` 保留 `fluxionlab/delta`（供 `README.mbt.md` doctest 及黑盒测试仅以 `@delta` + `@layout` 编写）。
- **理由**：模块职责正交，黑盒测试与 `README.mbt.md` 不导入任何 `fluxionlab/layout/<subpkg>` 即可直接验证 REQ-03 单包可用性，并延续 `fluxionlab/delta/src/facade.mbt` 的仓库惯例。
- **证据位置**：`.deps/delta/src/facade.mbt`、`src/moon.pkg`、`evidence/d0/exports-inventory.txt`。
- **被否的替代方案**：把全部门面逻辑塞进单个 `src/layout.mbt`（可读性与维护性差）；或在黑盒测试中直接导入子包（无法验证下游仅导入 `@layout` 时的真实可用性）。
- **若它错了的返工后果**：测试或 `README.mbt.md` 编译失败，需调整 `src/moon.pkg` 导入表或重导出列表（局部返工，不跨子包）。

### D-02：统一 `@tree.ChildSolver` 分派器（`UnifiedSolver`）与 `Display::Block` 求解语义

- **结论**：定义无状态公开结构体 `pub struct UnifiedSolver {}`（`UnifiedSolver::new()`）实现 `@tree.ChildSolver`：
  - `Display::Flex` -> 直接调用 `@flex.compute_flex_layout(ctx, node_id, input)`；
  - `Display::Grid` -> 直接调用 `@grid.compute_grid_layout(ctx, node_id, input)`；
  - `Display::Block` -> 调用 `compute_block_layout(ctx, node_id, input)`；
  - `Display::None` -> 防御性返回 `@tree.LayoutOutput::zero()`（`@tree` 已前置短路）。
  - `compute_block_layout` 完整实现 CSS 块级容器盒模型语义：
    1. 按 `parent_width` 解析 `padding`/`border`（`PerformLayout` 时调 `ctx.set_node_edges`），按 `BoxSizing` 与 `SizingMode` 解析 `width`/`height`/`min_*`/`max_*` 及 `aspect_ratio`；
    2. 空块叶快速路径直接返回夹紧外框；
    3. 非空块容器跳过 `Display::None` 子项、分离 `Position::Absolute` 子项；流内子项沿垂直轴顺序堆叠（计入 `row_gap` 与子项 `margin`），水平方向当子项 `width` 为 `Auto` 且左右 `margin` 均非 `Auto` 且容器内宽确定时水平拉伸至可用内宽减左右 `margin`，当左右 `margin` 均为 `Auto` 时水平居中（仅左 `Auto` 右对齐），并支持子项自身 `min_width`/`max_width`；
    4. 绝对定位子项相对容器 padding box 解析 `inset`（双边拉伸、单边锚定、默认静态位置、`margin: auto` 与 `min`/`max`）；
    5. 向上传播首个提供 `first_baseline` 的流内子项基线（加上其 `y` 偏移），并汇总全部子项未裁剪溢出尺寸为容器 `content_size`。
- **理由**：`Display::Flex` 与 `Display::Grid` 底层均已导出零分配直接入口（`compute_flex_layout` / `compute_grid_layout`），而 `BoxStyle::default()` 的 `flex_direction` 为 `Row`，不能把 `Display::Block` 误路由给 `Flex`；独立 `compute_block_layout` 使 `Block` 在任意嵌套（`Flex > Block > Grid` / `Grid > Block > Text`）下具有准确块级垂直流、基线传播与绝对定位行为，且 `UnifiedSolver` 无字段，保证 0 个 Perceus 引用环。
- **证据位置**：`src/flex/pkg.generated.mbti`、`src/grid/pkg.generated.mbti`、`src/tree/solver.mbt`、`src/grid/solver.mbt#L5-L224`。
- **被否的替代方案**：把 `Display::Block` 伪装为 `Column` Flex 或转发给 `GridSolver` 的内部非 Grid 回退（前者在 `margin: auto` / `row_gap` / 宽度拉伸语义上与块布局有偏差，后者 `compute_non_grid_box` 为包内私有函数且未处理子项 `margin` 与 `Position::Absolute`）。
- **若它错了的返工后果**：`Display::Block` 嵌套在 `Flex`/`Grid` 中尺寸、基线或溢出偏移出错，局部修订 `src/dispatcher.mbt` 即可，不影响 `src/flex` / `src/grid`。

### D-03：顶层 `LayoutEngine` 门面、UTF-16 文本查询转发与零稳态重分配二进制编码

- **结论**：在 `src/engine.mbt` 定义 `pub struct LayoutEngine`：
  - 内部字段：`priv tree : @tree.LayoutTree`、`priv solver : UnifiedSolver`、`priv wire_encoder : @wire.WireEncoder`（严格单向无环所有权链 `LayoutEngine -> LayoutTree -> @delta.Runtime`，不持有任何 `TextMeasurer` 或回调闭包的回指引用）。
  - 核心方法：
    - 构造与底层访问：`LayoutEngine::new(@core.Runtime) -> Self`、`runtime(Self) -> @core.Runtime`、`tree(Self) -> @tree.LayoutTree`、`diagnostics(Self) -> @tree.RetainedDiagnostics`、`node_count(Self) -> Int32`。
    - 节点与拓扑操作：完整转发 `create_node`、`create_text_node`、`remove_node`、`is_alive`、`is_dirty`、`is_relayout_boundary`、`is_text_node`、`parent`、`child_count`、`first_child`、`last_child`、`prev_sibling`、`next_sibling`、`child_at`、`children`、`for_each_child`、`append_child`、`insert_child_at`、`remove_child`、`replace_child`、`set_children`、`style`、`set_style`、`text`、`text_style`、`set_text`、`clear_text`、`user_tag`、`set_user_tag`、`committed_frame`。
    - `@delta` 响应式绑定：完整转发 `bind_style`、`unbind_style`、`has_style_binding`、`bind_text`、`unbind_text`、`has_text_binding`、`bind_children`、`unbind_children`、`has_children_binding`。
    - 增量求解与二进制编码：
      - `compute_incremental(Self, @geom.LayoutNodeId, @style.AvailableSpace, @style.AvailableSpace, &@text.TextMeasurer, scale_factor? : Double) -> @tree.ComputeResult`（使用内置 `UnifiedSolver`，对 JS/wasm-gc 零序列化）；
      - `compute(Self, @geom.LayoutNodeId, Double, Double, &@text.TextMeasurer, scale_factor? : Double) -> @tree.ComputeResult`（以确定视口 `(width, height)` 构造 `AvailableSpace::definite` 的人体工学快捷入口）；
      - `compute_with_solver(Self, ..., &@tree.ChildSolver, &@text.TextMeasurer, scale_factor? : Double) -> @tree.ComputeResult`（允许高级调用方注入自定义分派器）；
      - `compute_wire(Self, @geom.LayoutNodeId, @style.AvailableSpace, @style.AvailableSpace, &@text.TextMeasurer, scale_factor? : Double) -> (@tree.ComputeResult, Bytes)` 与 `compute_wire_view(...) -> (@tree.ComputeResult, ArrayView[Byte])`（复用内部 `self.wire_encoder` 编码本帧 `patches`，提供 `wire_encoder_reallocation_count(Self) -> Int32` 供零稳态重分配核验）；
      - `drain_retired_shaped_texts(Self) -> Array[@geom.ShapedTextId]` 与 `release_retired_shaped_texts(Self, &@text.TextMeasurer) -> Int32`。
    - UTF-16 文本几何查询转发（基于节点已提交帧 `committed_frame(node_id)` 的 `shaped_text_id`）：
      - `caret_rect(Self, @geom.LayoutNodeId, Int32, &@text.TextLayoutQuery) -> @geom.Rect?`
      - `selection_rects(Self, @geom.LayoutNodeId, Int32, Int32, &@text.TextLayoutQuery) -> Array[@geom.Rect]`
      - `hit_test_point(Self, @geom.LayoutNodeId, @geom.Point, &@text.TextLayoutQuery) -> @text.TextHitResult?`
      语义：先读取 `self.tree.committed_frame(node_id)`；若节点不存在、未提交或 `shaped_text_id.is_none()`，直接安全返回 `None` / `[]`；否则将 `shaped_text_id` 透传给 `query` 执行 UTF-16 偏移查询（坐标系与 `TextLayoutQuery` 契约一致为已塑形段落内容局部坐标，调用方若需父相/节点内坐标可叠加 `frame.content_box().origin()`）。
- **理由**：同时覆盖 `--target native`（单帧复用 `WireEncoder` 零稳态分配批量输出）与 `--target js` / `wasm-gc`（结构化 `ComputeResult` 零序列化），并通过 `committed_frame` 透传 `shaped_text_id` 闭合“一次塑形 -> 布局提交 -> 光标/选区/点击查询 -> 退役释放”跨层语义。
- **证据位置**：`docs/l2-architecture-and-seam-contract.md` 第 3.3–3.5 节、`src/tree/pkg.generated.mbti`、`src/text/traits.mbt`、`src/wire/pkg.generated.mbti`。
- **被否的替代方案**：让 `LayoutEngine` 持有 `&@text.TextMeasurer` 字段（若宿主 measurer 捕获闭包回指引擎会引入隐蔽 Perceus 循环风险，且每次调用传 `&TextMeasurer` 更灵活，与 `LayoutTree::compute_incremental` 保持一致）。
- **若它错了的返工后果**：仅影响根包 `src/engine.mbt` 签名与测试调用方式，不影响下层子包。

### D-04：根包正交重导出清单与内部符号隔离策略

- **结论**：
  - `src/reexports.mbt` 使用 `pub using` 精确重导出以下核心公开符号（经 `evidence/d0/exports-inventory.txt` 验证 0 冲突）：
    - `@geom`：`type Point`, `type Size`, `type Edges`, `type Rect`, `type LayoutNodeId`, `type ShapedTextId`, `type LayoutFrame`, `type LayoutPatch`, `round_rect_to_pixel_grid`, `round_rect_with_origin`, `round_layout_frame_to_pixel_grid`；
    - `@style`：全部 23 个公开样式类型（`AvailableSpace`, `Dimension`, `LengthPercentage`, `DimensionEdges`, `LengthPercentageEdges`, `BoxSizing`, `Display`, `Position`, `Overflow`, `OverflowAxes`, `FlexDirection`, `FlexWrap`, `JustifyContent`, `AlignItems`, `AlignSelf`, `AlignContent`, `GridMinTrack`, `GridMaxTrack`, `GridTrackSize`, `GridAutoFlow`, `GridLine`, `GridPlacement`, `BoxStyle`）；
    - `@text`：`type FontStyle`, `type FontWeight`, `type LineHeight`, `type TextWrap`, `type TextStyle`, `type TextMeasureResult`, `type TextAffinity`, `type TextHitResult`, `type TextMeasurerError`, `type MeasureCache`, `type VirtualTextMeasurer`, `trait TextMeasurer`, `trait TextLayoutQuery`；
    - `@tree`：`type RunMode`, `type SizingMode`, `type LayoutInput`, `type LayoutOutput`, `type SolverStats`, `type ComputeResult`, `type RetainedDiagnostics`, `type LayoutContext`, `type LayoutTree`, `trait ChildSolver`；
    - `@flex`：`type FlexSolver`, `compute_flex_layout`；
    - `@grid`：`type GridSolver`, `compute_grid_layout`；
    - `@wire`：`type WireError`, `type WireHeader`, `type WireEncoder`, `encode_patches`, `decode_patches`, `decode_patches_view`, `decode_patches_array_view`, `decode_header`, `decode_header_view`, `decode_header_array_view`, `checked_frame_byte_length`。
  - **明确禁止重导出至根包 `src/pkg.generated.mbti` 的内部/低层符号**：`NodeIdAllocator`、`sanitize_finite`、`sanitize_non_negative`、`try_finite`、`try_positive_finite` 以及 `HEADER_OFFSET_*`/`REMOVE_OFFSET_*`/`UPSERT_OFFSET_*` 逐字段裸偏移常量（需要生成 C/Rust FFI 偏移表头文件的工具可直接导入 `fluxionlab/layout/wire`）。
  - `src/builders.mbt` 提供少量无命名冲突的人体工学构建快捷函数（如 `px`、`percent`、`auto_dim`、`lp_px`、`lp_percent`、`fr`、`track_px`、`track_percent`、`track_auto`、`track_minmax`、`track_repeat`、`edges_uniform`、`edges_xy`、`dim_edges_uniform`、`dim_edges_xy`、`flex_row`、`flex_column`、`grid_style`、`block_style`），使 L3 调用方和 `README.mbt.md` 示例简洁可读。
- **理由**：完整覆盖 Q-07 要求下游仅导入 `@layout` 即可使用的全部能力，同时满足 `src/pkg.generated.mbti` 正交清晰、零内部槽位分配器或未封装辅助结构泄漏的验收约束。
- **证据位置**：`evidence/d0/exports-inventory.txt`、`.deps/delta/src/facade.mbt`。
- **被否的替代方案**：把所有子包的全部 110 个符号无差别导出（会泄漏 `NodeIdAllocator`、`sanitize_*` 与 25+ 底层偏移常量，违反 REQ-03）。
- **若它错了的返工后果**：若 `README.mbt.md` 或黑盒测试发现遗漏常用符号，在 `src/reexports.mbt` 增补并重跑 `bash scripts/update-mbti.sh` 即可。

### D-05：全栈回归、复杂度、高分屏闭合与 2,000 轮三后端 `--release` 压力门禁设计

- **结论**：在 `src/facade_nesting_test.mbt`（`M-01`）与 `src/parity_stress_test.mbt`（`M-02`）中构建确定性、可重复、仅导入 `@layout` + `@delta` 的全栈黑盒门禁套件：
  1. **4+ 层 `Flex <-> Grid <-> Block <-> Text` 工作台场景（REQ-05）**：
     - 第 1 层：响应式 `Grid` 工作台根容器（列 `200px 1fr`，行 `48px 1fr`，含 `gap`）；
     - 第 2 层：顶部 `Flex(Row, AlignItems::Baseline)` 工具栏 + 左侧固定尺寸 `Overflow::Scroll` `RelayoutBoundary` 侧边栏 + 右侧主区自适应 `Flex(Row, Wrap)` 卡片流；
     - 第 3 层：卡片内部 `Grid` 表单（`auto 1fr`）+ `Display::Block` 说明区 + 嵌套 `Flex(Row, AlignItems::Baseline)` 操作栏；
     - 第 4+ 层：含 ASCII、CJK 全角汉字与 Emoji UTF-16 代理对（如 `"布局 🚀✨ 引擎"`）的多行折行文本叶节点；
     - 显式断言：各层几何坐标与 `Baseline` 对齐精确值；多趟协商期间记录每节点文本测量次数验证同一 `(text, constraint)` 零重复塑形；通过 `engine.caret_rect` / `selection_rects` / `hit_test_point` 验证 `shaped_text_id` 透传且所有光标/选区/命中 UTF-16 偏移绝不落在代理对中间；动态改字与卸载卡片子树后 `measurer.active_shaped_count()` 严格减少至剩余存活文本数，全部卸载后 `engine.diagnostics().is_clean()`、`rt.diagnostics().is_clean()`、`measurer.assert_clean()` 三重归零。
  2. **高分屏物理像素闭合门禁（REQ-06）**：
     - 在 `scale_factor` ∈ `{1.25, 1.5, 2.0, 3.0}` 下，构造含奇数/分数逻辑宽高的外层容器（如 `width: 333.0`、`415.0`、`799.0`）嵌套 `1fr 2fr 1fr` CSS Grid 与三等分 `flex_grow: 1` Flexbox（含多层偏移与 `padding`），端到端执行 `engine.compute_incremental(..., scale_factor=sf)`；
     - 对每组相邻兄弟 `(a, b)` 断言物理像素对齐边缘完全闭合：`((ox + a.x + a.w) * sf).round() == ((ox + b.x) * sf).round()` 且逻辑坐标满足 `abs((a.x + a.w) - b.x) <= 1.0e-9`，且首项左边缘对齐容器内容左边缘、末项右边缘闭合对齐容器内容右边缘（行轴同理）。
  3. **5,000+ 节点 `O(|Δ_layout|)` + 扁平二进制 + `RxList` 门禁（REQ-07）**：
     - 构建 `>= 5,000` 节点的层级 UI 树（例如 `250` 个 `RelayoutBoundary` 面板 × 每面板 `20` 节点 = `5,000+` 节点，混合 `Grid`、`Flex`、`Block` 与文本叶，绑定 `@delta.Atom`、`@delta.Computed` 样式闭包与 `RxList` 子节点列表）；
     - 断言：(a) 首次全量布局后再次调用静态帧 `stats.visited_nodes == 0` 且 `patches.length() == 0`；(b) 修改单个 20 节点 `RelayoutBoundary` 内单个叶节点的文本 `Atom` 或尺寸 `Atom` 后，`stats.visited_nodes < 50`、`patches.length() > 0` 且 `decode_patches(wire_bytes) == res.patches`（同时验证 `engine.compute_wire` 复用 `WireEncoder` 稳态 `reallocation_count` 不增长）；(c) 对目标 `RelayoutBoundary` 内部的 `RxList` 执行 `splice`（删除旧节点并插入新节点）与 `reorder`，断言仅局部更新（`visited_nodes < 50`）且产出 `patches` 中所有 `Remove` 严格排在所有 `Upsert` 之前并完整往返二进制编解码。
  4. **2,000+ 轮 Perceus 与 `@delta` 双重零泄漏压力门禁（REQ-08）**：
     - 使用确定性 PRNG（如 LCG/xorshift32 固定种子）执行 `2,000` 轮循环：每轮创建子 `@delta.OwnerScope`，在其内构建绑定 `Atom`/`Computed`/`RxList` 的小型混合 `Flex`/`Grid`/`Block`/`Text` 子树，执行布局计算、高频翻转样式与文本闭包、在 `Flex`/`Grid`/`Block`/`None` 间切换 `Display`、`RxList` 执行增删重排、再计算一帧并经 `WireEncoder` 编码，随后交替通过「提前手动 `remove_node` + `scope.dispose()`」或「直接 `scope.dispose()`」卸载并计算清理帧（释放退役 `ShapedTextId`）；
     - 循环结束后（以及周期性检查点）在 `native` / `js` / `wasm-gc` 的 debug 与 `--release` 下同时断言 `engine.diagnostics().is_clean()`、`rt.diagnostics().is_clean()`、`measurer.active_shaped_count() == 0` 且 `measurer.assert_clean()` 无错误。
- **理由**：直接把 Q-07 全部核心不变量转化为确定性可执行黑盒断言，三后端结果严格一致，且测试规模兼顾严格性（`5,000+` 节点、`2,000+` 轮）与快速反馈（纯内存毫秒至秒级完成）。
- **证据位置**：Task 正文 `REQ-05..REQ-08`、`evidence/d0/baseline-ci.txt`。
- **被否的替代方案**：在测试中降低节点规模到 500 或循环次数到 100（违背 Task 明文要求，禁止放宽）；或依赖非确定性随机源（导致三后端复现不一致）。
- **若它错了的返工后果**：若暴露底层跨模块协作缺陷，按 `D-06` 定位根因并在对应子包修复。

### D-06：下层子包最小无破坏根因修复与 `main` 合入规程

- **结论**：
  - 按 Q-07 边界，默认仅修改根包 `src/`、`README.mbt.md` 与 `docs/layout-facade-and-parity/`；
  - 若 `M-01` 或 `M-02` 端到端测试暴露了 `src/{geom,style,text,wire,tree,flex,grid}/` 中的真实跨模块根因缺陷（如 `Flex <-> Grid` 嵌套下的固有尺寸协商、基线传递、像素对齐或 `MeasureCache` 泄漏），必须按「根因修复原则」在对应子包中先建立失败回归测试再做最小无破坏修复，运行 `bash scripts/update-mbti.sh`（如有可见性补充），绝不在 `src/` 用兜底全树重算或特判绕过；
  - 严禁修改 `.deps/delta`、严禁修改队列文档、严禁引入 `extern`；
  - `M-03` 执行普通合并最新 `origin/main`（`git fetch origin && git merge --no-edit origin/main`，不用 rebase），本地跑通 `bash scripts/ci.sh` 与三后端 `--release` `moon test` 后推送 `origin layout-facade-and-parity`，通过 `gh pr create --base main --head layout-facade-and-parity --fill` 与 `gh pr merge layout-facade-and-parity --merge` 合入 `main`，并由验收者在 `origin/main` 独立干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）复验全量 debug 与 `--release` 门禁。
- **理由**：确保全栈集成中暴露的真实边界缺陷在根因处彻底闭合，同时遵守项目画像与工作流合入规程。
- **证据位置**：`docs/agent-project-profile.md` 第 5 节、Task 特定说明第 2 条。
- **被否的替代方案**：在根包 `src/` 中写 workaround 掩盖下层 bug，或使用 `rebase` 改写历史（均违反明确工程纪律）。
- **若它错了的返工后果**：合入冲突或隐藏缺陷逃逸到下游 L3。

## 4. 风险清单

| 编号 | 状态 | 不确定的量 | 依赖它的决定 | 消除方式与触发分支 |
|---|---|---|---|---|
| **R-01** | 已退休 | 7 个子包公开符号在根包 `src/` 聚合重导出是否存在命名冲突，以及漏导出内部符号（`NodeIdAllocator`/`sanitize_*`）能否被静态机检拦截 | `D-01`, `D-04` | **立项期已退休**：`evidence/d0/exports-inventory.txt` 扫描 7 子包全部 `110` 符号确认 **0 冲突**，并对 `src/pkg.generated.mbti` 泄漏检查完成正向（0 泄漏）+ 负向注入 `NodeIdAllocator`（精确检出 1 泄漏）资格化。 |
| **R-02** | 已退休 | 仓库当前基线在三后端 debug 与 `--release` 下是否全绿、纯 MoonBit 扫描与 `.deps/delta` 是否干净 | `D-05`, `D-06` | **立项期已退休**：`evidence/d0/baseline-ci.txt` 与 `evidence/d0/pure-moonbit-qual.txt` 实测 `bash scripts/ci.sh` 144/144（`454 ms`）、三后端 `--release` 144/144（`74/139/89 ms`）、55 `.mbt` 0 `extern`（负向探针检出 2）、`.deps/delta` 0 改动。 |
| **R-03** | 已退休 | `Flex <-> Grid <-> Block <-> Text` 4+ 层真实交替嵌套时，跨求解器 `ComputeSize` / `PerformLayout` 协商是否会触发冗余 `TextMeasurer::measure` 调用、基线偏移错误或 `LayoutCache` 误命中 | `D-02`, `D-03`, `D-06` | **Cycle 1（`M-01`）已退休**：干净克隆 `0c783db` 实跑 `src/facade_nesting_test.mbt`（5 层工作台零重复 `(text, constraint)` 塑形、`LayoutCache` 命中、UTF-16 代理对不切裂、退役归零）与 6 层交替嵌套独立对抗探针均 100% 通过，无需改动下层子包（证据：`evidence/cycle-1/acceptance-clean-clone.txt`）。 |
| **R-04** | 已退休 | 5,000+ 节点树在 `RelayoutBoundary` 内更新 / `RxList` `splice`+`reorder` 时是否存在意外 `O(N)` 扫描，以及 2,000+ 轮 `Display` 切换与 `OwnerScope` 混合销毁在三后端 `--release` 下是否存在 `ShapedTextId` 或 `@delta` 订阅残留/超时 | `D-05`, `D-06` | **Cycle 2（`M-02`）已退休**：干净克隆 `7a1dabf` 实跑 `src/parity_stress_test.mbt`（`5,201` 节点 `RelayoutBoundary` 静态 `0` 访问 / 局部 `< 50` 访问 / 二进制往返 / `RxList` `splice`+`reorder` 且 `Remove` 严格先于 `Upsert`；`2,048` 轮混合卸载三重归零；四档高分屏无裂缝嵌套闭合，按 `D-06` 先红后绿修复 `src/flex/sizing.mbt` 与 `src/geom/pixel_grid.mbt` 两处 ULP 根因），三后端 debug 与 `--release`（`native 8.82s` / `js 0.81s` / `wasm-gc 0.71s`）均 `158/158` 全绿且通过 200 视口扫频与负原点/嵌套子树 splice 对抗探针（证据：`evidence/cycle-2/acceptance-clean-clone.txt`）。 |
| **R-05** | 已退休 | 分支合入 `origin/main` 后在全新独立干净克隆（外部 `DELTA_DIR`）上运行 `bash scripts/ci.sh` 与三后端 `--release` 测试是否存在路径假设、`.mbti` 漂移或并发合入冲突 | `D-06` | **Cycle 3（`M-03`）已退休**：[PR #7](https://github.com/fluxionlab/layout/pull/7) 已以双父普通合并提交 `3dbf0b508af52fd1db133dd6d6e951f21e11f891`（父提交 `60ad0db` + `a7beab8`）合入 `main`，验收者在全新临时克隆 `origin/main`（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）独立复跑 `bash scripts/ci.sh`（`4.145s`，三后端 `158/158`）、三后端 `--release`（`native 9.067s` / `js 0.842s` / `wasm-gc 0.728s`，均 `158/158`）与 `C-01`/`C-03` 全部静态门禁均 0 警告、0 泄漏、0 `extern`、0 `.mbti` 漂移、`.deps/delta` 与队列文档 0 改动（证据：`evidence/cycle-3/acceptance-clean-clone.txt`）。 |

## 5. 验收契约

本任务为 **A 类（已有外部可执行判定器）**，每条核心目标对应一份确定性可执行契约：

### 契约 C-01（对应核心目标 1：`REQ-01..REQ-04`）

- **人口权威来源**：仓库 `src/` 下全部 `moon.pkg` 包、`README.mbt.md` 及自动生成的 `src/pkg.generated.mbti`。
- **信任基**：MoonBit 1.0 工具链（`moon fmt`、`moon info`、`moon check --deny-warn`、`moon test`）与仓库既有门禁 `scripts/ci.sh`。
- **未知即失败**：任何编译警告、未提交/未跟踪 `.mbti` 漂移、测试失败、或根包 `src/pkg.generated.mbti` 出现禁用内部符号（`NodeIdAllocator`、`sanitize_finite`、`sanitize_non_negative`、`try_finite`、`try_positive_finite`、`HEADER_OFFSET_`、`REMOVE_OFFSET_`、`UPSERT_OFFSET_`）即判失败。
- **残余容忍**：`0`（抄自 Task 价值判断）。
- **可执行命令清单**：
  1. `bash scripts/ci.sh`（须退出 `0`，`native` / `js` / `wasm-gc` 全绿且覆盖 `README.mbt.md` doctest，`.mbti` 零漂移）。
  2. 根包 `src/pkg.generated.mbti` 洁净门禁（退出 `0`）：验证不含禁用内部符号且包含 `LayoutEngine`、`UnifiedSolver` 及 7 个子包核心类型/Trait 导出。
  3. 根包黑盒单包可用性验证：`src/facade_nesting_test.mbt` 与 `README.mbt.md` 均不引用 `@geom`/`@style`/`@text`/`@tree`/`@flex`/`@grid`/`@wire`（仅使用 `@layout` 与 `@delta`）。
- **资格化方式**：`evidence/d0/exports-inventory.txt` 已完成正向（当前 `src/pkg.generated.mbti` 0 泄漏）与负向（注入 `pub using @geom {type NodeIdAllocator}` 检出 `1` 泄漏）对照；`bash scripts/ci.sh` 为仓库既有在运行门禁。
- **立项切片运行**：`evidence/d0/baseline-ci.txt` & `evidence/d0/exports-inventory.txt` —— 通过 `144` / 失败 `0` / 未知 `0`（`ci.sh` 墙钟 `454 ms`），7 子包 `110` 符号 0 冲突，泄漏检查 `0` 泄漏。

### 契约 C-02（对应核心目标 2：`REQ-05..REQ-08`）

- **人口权威来源**：仓库全包测试集（`find ./src -name "moon.pkg"` 全部子包 + `README.mbt.md`），重点覆盖 `src/facade_nesting_test.mbt`（`REQ-05`）与 `src/parity_stress_test.mbt`（`REQ-06..REQ-08`）在 `native`、`js`、`wasm-gc` 三后端的 debug 与 `--release` 双构建模式。
- **信任基**：MoonBit 1.0 三后端编译器与运行时、`@delta.Runtime::diagnostics()`、`@tree.RetainedDiagnostics`、`@text.VirtualTextMeasurer::assert_clean()` 与 `@tree.SolverStats`。
- **未知即失败**：任一后端 debug 或 `--release` 任一断言失败、警告、`visited_nodes` 越界（静态 `> 0` 或局部 `>= 50`）、相邻像素偏差、冗余 `measure_calls()` 或诊断非 clean 即判失败。
- **残余容忍**：`0`（抄自 Task 价值判断）。
- **可执行命令清单**：
  1. `bash scripts/ci.sh`（debug 三后端全量通过）。
  2. 三后端 `--release` 全量测试（全部退出 `0`）：
     ```bash
     PKGS=($(find ./src -name "moon.pkg" -exec dirname {} \; | sort))
     moon test --target native --release "${PKGS[@]}" README.mbt.md
     moon test --target js --release "${PKGS[@]}" README.mbt.md
     moon test --target wasm-gc --release "${PKGS[@]}" README.mbt.md
     ```
- **资格化方式**：基于仓库既有三后端测试道与显式不变量断言；每个新增回归/压力测试在实现期均须先确认缺失实现或破坏不变量时断言变红，正常实现后全绿。
- **立项切片运行**：`evidence/d0/baseline-ci.txt` —— 基线三后端 `--release` 全包实跑：通过 `144` / 失败 `0` / 未知 `0`（单后端墙钟 `native 74 ms`、`js 139 ms`、`wasm-gc 89 ms`，总计 `302 ms`）。

### 契约 C-03（对应核心目标 3：`REQ-09`）

- **人口权威来源**：仓库 `src/` 下全部 `.mbt` 文件、上游只读仓库 `.deps/delta`、GitHub PR 合并记录与最新 `origin/main` 独立临时干净克隆。
- **信任基**：Git、`gh` CLI、`scripts/ci.sh` 与三后端 `--release` `moon test`。
- **未知即失败**：存在任意 `extern` 声明、`.deps/delta` 有改动、改动了队列文档、PR 未 `MERGED` 或为 rebase 历史、或干净克隆运行 `C-01`/`C-02` 任一命令失败即判失败。
- **残余容忍**：`0`（抄自 Task 价值判断）。
- **可执行命令清单**：
  1. 纯 MoonBit 零 `extern` 扫描（全 `src/**/*.mbt` 匹配 `^\s*(?:pub\s+)?extern\b` 计数 `== 0`）。
  2. `git -C .deps/delta status --porcelain` 输出为空且 `git diff origin/main...HEAD -- docs/layout/layout.md` 为空。
  3. `gh pr view layout-facade-and-parity --json state,mergeCommit` 为 `MERGED` 且 `mergeCommit` 为双父普通合并提交。
  4. 在全新临时目录 `git clone` 最新 `origin/main`（设置 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta`），运行 `bash scripts/ci.sh` 及三后端 `--release` `moon test`，全部退出 `0`。
- **资格化方式**：`evidence/d0/pure-moonbit-qual.txt` 已对 `extern` 扫描完成正向（`55` 文件 `0` 命中）与负向（合成 `extern "js"` / `extern "C"` 检出 `2` 命中）对照。
- **立项切片运行**：`evidence/d0/baseline-ci.txt` & `evidence/d0/pure-moonbit-qual.txt` —— `55` 个 `.mbt` 文件通过 `55` / 失败 `0` / 未知 `0`，`.deps/delta` 0 改动（扫描耗时 `< 50 ms`）。

## 6. 圈计划

全局进度量：`remaining-milestones(down)`，初值 `3`（每完成一个里程碑递减 `1` 至 `0`）；进度量反映不了的细项完成条件逐条列于各里程碑下由验收者逐圈核对。

### M-01：统一分派器、`LayoutEngine` 顶层门面、正交重导出、`README.mbt.md` Doctest 与 4+ 层 `Flex <-> Grid <-> Text` 工作台门禁（竖切片）

- **状态**：已完成
- **可观察结果**：
  - `src/` 实现 `UnifiedSolver` + `compute_block_layout`（`src/dispatcher.mbt`）、`LayoutEngine`（`src/engine.mbt`）、正交重导出（`src/reexports.mbt`）与人体工学构建器（`src/builders.mbt`）；
  - `src/pkg.generated.mbti` 经 `bash scripts/update-mbti.sh` 更新且正交无内部符号泄漏；
  - `README.mbt.md` 更新为完整可执行 `mbt check` doctest 示例（覆盖 `@delta` 响应式绑定、`Flex <-> Grid` 嵌套、增量 Patch、UTF-16 文本查询、二进制编解码与三重归零）；
  - `src/dispatcher_wbtest.mbt` 与 `src/facade_nesting_test.mbt`（仅使用 `@layout` + `@delta`）通过 4+ 层交替嵌套工作台几何、基线传播、零冗余文本塑形、UTF-16 代理对光标/选区/命中查询及动态改字/卸载子树后旧 `ShapedTextId` 100% 退役释放与三重归零断言。
- **覆盖的 Task 要求**：`REQ-01`、`REQ-02`、`REQ-03`、`REQ-04`、`REQ-05`。
- **前置里程碑**：无（首个竖切片，直接消除最高跨模块集成风险）。
- **退休的风险**：`R-03`。
- **验收命令**：`C-01` 全部命令 + `C-02` 三后端 `--release` 命令 + `C-03` 静态纯 MoonBit / `.deps/delta` 检查。
- **进度量与完成条件**：`remaining-milestones(down)` 从 `3` 降至 `2`。量反映不了的完成条件：
  1. `src/facade_nesting_test.mbt` 与 `README.mbt.md` 严禁直接导入任何 `fluxionlab/layout/<subpkg>`；
  2. 4+ 层嵌套工作台真实涵盖 `Grid -> RelayoutBoundary + FlexWrap -> Grid 表单 + Block + Baseline 工具栏 -> CJK/Emoji 代理对文本叶`，验证精确 `measure_calls()` 零重复塑形及 `ShapedTextId` 100% 退役；
  3. `src/pkg.generated.mbti` 不含 `NodeIdAllocator`、`sanitize_*`、`try_*` 及 `*_OFFSET_*` 常量；
  4. `Display::Block` 白盒测试覆盖 `padding`/`border`/`margin`、`margin: auto` 居中、`row_gap`、`Position::Absolute`、`aspect_ratio`、首行基线传播与 `content_size`；
  5. 三后端 debug（`bash scripts/ci.sh`）与 `--release` 全部零警告通过，检查点已推送至 `origin layout-facade-and-parity`。
- **估算圈数及依据**：`1–2 圈`（参考 `layout-grid-solver` 实测单步工作者约 `7–10 分钟`、验收约 `4 分钟`；实现量约 800–1,100 行，1 个工作步可完成，预留 1 圈应对可能的跨求解器嵌套边角缺陷）。
- **初始步划分**：
  - `M-01 Step 1`：实现 `src/{reexports,dispatcher,engine,builders}.mbt`、`src/moon.pkg`、`README.mbt.md`、`src/dispatcher_wbtest.mbt` 与 `src/facade_nesting_test.mbt`，运行 `bash scripts/update-mbti.sh`、`bash scripts/ci.sh`、三后端 `--release` 与洁净门禁自查，推送检查点并标 `M-01` 为 `待审`。

### M-02：高分屏像素闭合、5,000+ 节点 `O(|Δ_layout|)` + 二进制往返与 2,000+ 轮三重零泄漏三后端 `--release` 压力门禁

- **状态**：已完成
- **可观察结果**：
  - 在 `src/parity_stress_test.mbt`（仅使用 `@layout` + `@delta`）完整落盘 `REQ-06`、`REQ-07`、`REQ-08` 三大端到端黑盒压力与一致性门禁套件；
  - 若压力门禁暴露任何下层 `tree`/`flex`/`grid`/`wire`/`text`/`geom` 根因缺陷，按 `D-06` 先红后绿完成根因修复并补子包回归测试；
  - debug 与 `--release` 三后端全部 100% 零警告通过且单后端 `--release` 执行时间合理稳定。
- **覆盖的 Task 要求**：`REQ-06`、`REQ-07`、`REQ-08`。
- **前置里程碑**：`M-01`。
- **退休的风险**：`R-04`。
- **验收命令**：`C-01`、`C-02`（含三后端 `--release`）与 `C-03` 静态纯 MoonBit / `.deps/delta` 检查。
- **进度量与完成条件**：`remaining-milestones(down)` 从 `2` 降至 `1`。量反映不了的完成条件：
  1. `REQ-06` 覆盖 `1.25x`、`1.5x`、`2.0x`、`3.0x` 四档缩放因子下 `1fr 2fr 1fr` Grid 与三等分 `flex_grow: 1` Flex 嵌套布局，逐对断言紧邻兄弟及父容器内边缘物理像素零裂缝闭合；
  2. `REQ-07` 真实构造 `>= 5,000` 节点含多个 `RelayoutBoundary`、`Atom`、`Computed` 与 `RxList` 的树，严格断言静态重跑 `visited_nodes == 0` & `patches == 0`、局部叶改字/改尺寸 `visited_nodes < 50` + 二进制编码往返完全等价 + `WireEncoder` 稳态零重分配、`RxList` `splice`+`reorder` 局部更新且全部 `Remove` 严格先于 `Upsert`；
  3. `REQ-08` 真实执行 `>= 2,000` 轮确定性种子循环（动态 `OwnerScope`、闭包高频翻转、`Flex`/`Grid`/`Block`/`None` 切换、`RxList` 增删重排、提前 `remove_node` 与 `OwnerScope::dispose()` 混合），三后端 debug 与 `--release` 同时断言 `engine.diagnostics().is_clean()`、`rt.diagnostics().is_clean()` 与 `measurer.active_shaped_count() == 0`（`measurer.assert_clean()`）；
  4. 检查点已推送至 `origin layout-facade-and-parity`。
- **估算圈数及依据**：`1–2 圈`（工作者编写综合压力套件 + 若遇隐藏泄漏/复杂度退化则修复，约 `8–10 分钟`；验收者在干净克隆复跑三后端 debug + `--release` 与对抗探针约 `4–5 分钟`）。
- **初始步划分**：
  - `M-02 Step 1`：编写 `src/parity_stress_test.mbt`（`REQ-06..REQ-08`），如发现下层根因缺陷则按 `D-06` 先红后绿修复，全量验证 `bash scripts/ci.sh` 与三后端 `--release`，完成自查、推送检查点并标 `M-02` 为 `待审`。

### M-03：普通合并 `origin/main`、PR 合入 `main` 与 `origin/main` 干净克隆独立终验

- **状态**：已完成
- **可观察结果**：
  - 分支 `layout-facade-and-parity` 普通合并最新 `origin/main`（不用 rebase），本地 `bash scripts/ci.sh`、三后端 `--release` `moon test` 与 `C-01`/`C-03` 静态检查全绿；
  - 推送分支并通过 `gh pr create --base main --head layout-facade-and-parity --fill` 与 `gh pr merge layout-facade-and-parity --merge` 正式合入 `main`；
  - 验收者在 `origin/main` 独立临时干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）复跑 `bash scripts/ci.sh`、三后端 `--release` `moon test` 与全部静态检查 100% 通过。
- **覆盖的 Task 要求**：`REQ-09`（及全量核心目标 1–3 终验）。
- **前置里程碑**：`M-02`。
- **退休的风险**：`R-05`。
- **验收命令**：`C-01`、`C-02`、`C-03` 全量命令（在 `origin/main` 独立临时干净克隆上运行）。
- **进度量与完成条件**：`remaining-milestones(down)` 从 `1` 降至 `0`。量反映不了的完成条件：
  1. PR 为 `MERGED` 且 `mergeCommit` 为双父普通合并提交（非 rebase）；
  2. `.deps/delta` 零改动，队列文档零改动，全仓 `src/` 零 `extern`；
  3. `origin/main` 独立干净克隆运行 `bash scripts/ci.sh` 与三后端 `--release` `moon test` 退出码均为 `0`、零警告、`.mbti` 零漂移。
- **估算圈数及依据**：`1 圈`（参考 `layout-grid-solver` `M-03` 实测：工作者约 `3 分钟`，验收者约 `2–3 分钟`）。
- **初始步划分**：
  - `M-03 Step 1`：普通合并最新 `origin/main`、运行全量 debug & `--release` 与静态检查、推送分支并创建/合并 PR 至 `main`、在 `origin/main` 临时干净克隆自查、保存证据并标 `M-03` 为 `待审`。

## 7. 估算与硬预算

- **单位成本来源**：优先采用本仓库上一任务 `docs/layout-grid-solver/retro.md` 终态总结实测值：
  - 工作者：平均约 `6.7 分钟/步`（`M-01`/`M-02` 实现步 `7–10 分钟`，`M-03` 合入步 `3 分钟`）；
  - 验收者：平均约 `3.3 分钟/圈`（含干净克隆、`bash scripts/ci.sh` 与独立对抗探针）；
  - 独立评审：平均约 `3.0 分钟/次`；
  - 运行期复评频率：`0 / 3 = 0.0`。
  - 本任务叠加三后端 `--release` 门禁，立项切片实测增加约 `0.3 秒`（纳入 5,000+ 节点与 2,000+ 轮压力测试后预计三后端 `--release` 单次增加 `2–10 秒`），对单圈墙钟影响极小。
- **总圈数估算**：`C = 4`（按 `M-01` 1 圈 + `M-02` 1 圈 + `M-03` 1 圈 + 1 圈跨模块缺陷闭环缓冲估算；下一次核对点为 Cycle 1 结束时，若实际跨模块缺陷暴露多于 1 圈则由独立评审修正 `C`）。
- **硬预算**：
  - **付费验证上限**：`0 美元`（来源：Task「价值判断」）。
  - **已用量**：`0 美元`（纯本地内存确定性测试，后续每圈均不得产生外部付费开销）。
  - **时间/圈数硬限额**：无（`C = 4` 为参照估算，不触发自动停止）。
