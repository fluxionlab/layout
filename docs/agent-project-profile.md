# layout 项目画像

## 1. 项目定位

`fluxionlab/layout` 是 FluxionLab 全栈跨端技术栈的 **L2 纯 MoonBit 增量约束布局与文本测量缓存内核**，直接构建在 L0 无环响应式与集合代数底座 `fluxionlab/delta`（`@delta`）之上，并严格遵循跨仓规范 [`docs/l2-architecture-and-seam-contract.md`](l2-architecture-and-seam-contract.md)。

它在整个五端体系中的职责是：**为所有非 DOM 原生目标——包括 L3 Desktop 桌面组（`macOS + Windows`，配合 `@locus` GPU 场景图）、L3 Mobile 移动组（`fluxionlab/basis`：`iOS + Android` 原生控件树）以及跨端 `<LocusSurface>` 内部自动排版——提供统一、零平台宿主耦合的 W3C Flexbox / CSS Grid / Box Model 几何求解器，并将 `@delta` 的细粒度响应式闭包与 `ListPatch` 转化为 `O(|Δ_layout|)` 增量 `LayoutPatch` 流与 8 字节对齐单帧扁平二进制指令缓冲。**（Web 组 `fluxionlab/facet` 的常规 DOM 视图直接使用浏览器原生 CSS 引擎，不经过本库。）

---

## 2. 功能目标与核心设计契约

1. **Arena 无环布局树、响应式闭包绑定与环境 `OwnerScope` 托管（`LayoutTree`）**：
   - 节点句柄 `LayoutNodeId` 采用带代数校验的私有构造 `#valtype`（仅暴露 `invalid()` 与 `to_u64()` / `from_u64()`），禁止外部伪造裸下标。
   - 每个节点携带 **64 位 `user_tag : UInt64`**（无损编码 `@locus.SceneNodeId::to_u64()` 含 32 位代数或 Mobile `NativeViewId`，彻底消除同帧槽位销毁复用的 ABA 误写问题）。
   - **打破 `Atom`/`Computed` 类型墙**：响应式样式绑定 `bind_style` 统一接收可追踪读取闭包 `() -> BoxStyle`（支持可选 `scheduler? : &@core.Scheduler`），同时支持 `@delta.RxList` 子节点列表 `ListPatch`（`Splice`、`Reorder`、`SetAt`、`Clear`、`ReplaceAll`）`O(|Δ|)` 增量拓扑同步。
   - **完备生命周期与幂等解绑**：`create_node` 在省略 `scope?` 时自动吸附 `rt.current_scope()`（`rt.on_cleanup`），显式传入已死 `!scope.is_alive()` 时安全拒绝分配；每个节点在槽位自身持有 `style_effect : @core.EffectHandle?` 与幂等令牌，确保无论是外层 `scope.dispose()`、手动 `remove_node(id)` 还是重复 `bind_style` 覆盖，均立即释放旧 Effect 且精确扣减一次 `active_bindings`。
2. **完备 W3C 盒模型、Flexbox、CSS Grid 与嵌套互操作开放分派（`ChildSolver`）**：
   - `src/style` 统一定义完整 `BoxStyle`：包含 `box_sizing`（默认 `BorderBox`）、`aspect_ratio : Double?`（禁存 `NaN`）、`DimensionEdges`（支持 `Auto | Px | Percent` 的 `inset` 与 `margin`，覆盖 `margin: auto` 居中与绝对定位拉伸）、`AlignContent`（多行折行交叉轴分布）及完整 CSS Grid 轨道与放置字段（`GridTrackSize` 含 `MinMax`、`GridAutoFlow`、`GridPlacement`）。
   - **消除 `flex <-> grid` 循环依赖死锁**：在 `src/tree` 中定义开放递归分派契约 `pub(open) trait ChildSolver`，集中处理约束缓存命中、`Display::None` 短路与叶子文本测量；`src/flex` 与 `src/grid` 均通过 `&@tree.ChildSolver` 递归测量与定位任意嵌套子项（`Flex -> Grid -> Flex`），由根门面包 `src/` 组装 `UnifiedSolver`。
   - **同时输出未滚动父相框与滚动域尺寸**：`LayoutFrame` 包含未滚动父相 `rect : Rect`、溢出总宽高 `content_size : Size`、`first_baseline : Double?`、`last_baseline : Double?` 与 `shaped_text : ShapedTextId`；高分屏像素对齐严格采用**累积绝对边缘对齐（`snap_rect_edges`）**杜绝相邻子项 `1px` 裂缝与溢出。
3. **文本测量、塑形句柄钉选回收与 UTF-16 光标几何契约（`TextMeasurer` & `TextLayoutQuery`）**：
   - `TextMeasurer` 提供 `measure(text_id, max_width, max_height) -> TextMeasureResult` 与 `release(ShapedTextId)`；`LayoutTree` 在缓存替换或节点销毁时将退役 `ShapedTextId` 推入内部 `retired_shaped_texts` 队列并在布局提交时排空回调 `release`，防止宿主 `CTFrame` / `IDWriteTextLayout` / `StaticLayout` 内存泄漏或使用期被误淘汰。
   - 定义基于 **UTF-16 代码单元偏移（`Int32`）** 的 `TextLayoutQuery` Trait（`caret_rect`、`selection_rects`、`hit_test_point`），直接支撑 Desktop L3 的 CJK 输入法候选框定位与光标选区渲染。
4. **`RelayoutBoundary` 工作队列与严格保序 `O(|Δ_layout|)` `LayoutPatch`**：
   - 区分节点自身样式变脏（向上穿透）与后代变脏（在固定像素宽高且 `Overflow != Visible` 且非基线对齐的 `RelayoutBoundary` 处截断，推入 `dirty_roots` 工作队列）；局部重算 `RelayoutBoundary` 时锁定父容器分配的外框 `(x, y, width, height)`，消除自顶向下 `O(N)` 寻脏扫描。
   - `compute_incremental` 输出的 `Array[LayoutPatch]` 严格保证**所有 `Remove` 排在所有 `Upsert` 之前**，同帧瞬态增删自动抵消；`src/wire` 提供 16 字节帧头、全程 **8 字节自然对齐**且保持 `Double` 精度的扁平小端二进制编码。

---

## 3. 子包分层与单向依赖 DAG

- `src/geom/`（`fluxionlab/layout/geom`）：`LayoutNodeId`（含 `invalid()` / `to_u64()` / `from_u64()`）、`ShapedTextId`、`Point`、`Size`、`Rect`、`Edges`、`LayoutFrame`、`LayoutPatch`（`user_tag : UInt64`）与累积边缘像素对齐 `snap_rect_edges`。零内部依赖。
- `src/style/`（`fluxionlab/layout/style`）：`Dimension`、`DimensionEdges`（服务 `margin` / `inset`）、`AvailableSpace`、`BoxSizing`、`Display`、`Position`、`FlexDirection`、`FlexWrap`、`AlignItems`、`AlignSelf`、`AlignContent`、`JustifyContent`、`Overflow`、`GridMinTrack`、`GridMaxTrack`、`GridTrackSize`（含 `MinMax`）、`GridAutoFlow`、`GridLine`、`GridPlacement` 及 `BoxStyle`。仅依赖 `src/geom`。
- `src/text/`（`fluxionlab/layout/text`）：`TextMeasureResult`、`TextMeasurer` Trait（含 `measure` 与 `release`）、`TextLayoutQuery` Trait（UTF-16 光标/选区/命中查询）、测试用 `MonospaceTestMeasurer` 及量化约束缓存 `MeasureCache`。仅依赖 `src/geom`、`src/style`。
- `src/tree/`（`fluxionlab/layout/tree`）：Arena 节点池、环境/显式 `OwnerScope` 托管、槽位自有 `EffectHandle` 响应式绑定、`dirty_roots` / `RelayoutBoundary` 状态机、`pending_removes` / `retired_shaped_texts` 队列、开放递归 `ChildSolver` Trait 及 `RetainedDiagnostics`。依赖 `fluxionlab/delta`、`src/geom`、`src/style`、`src/text`。
- `src/flex/`（`fluxionlab/layout/flex`）：W3C Flexbox 求解器（通过 `&@tree.ChildSolver` 递归任意子项）。依赖 `src/geom`、`src/style`、`src/text`、`src/tree`。
- `src/grid/`（`fluxionlab/layout/grid`）：CSS Grid 轨道与放置求解器（通过 `&@tree.ChildSolver` 递归任意子项）。依赖 `src/geom`、`src/style`、`src/text`、`src/tree`。
- `src/wire/`（`fluxionlab/layout/wire`）：16 字节帧头、8 字节对齐小端 `f64` `LayoutPatch` 二进制编码与往返解码器。仅依赖 `src/geom`。
- `src/`（根门面 `fluxionlab/layout`）：组装 `Flex` + `Grid` `UnifiedSolver` 并统一重导出全部核心类型、枚举与 Trait。

---

## 4. 演进里程碑（供后续独立 Session 接力执行）

1. **M1 — Arena 树拓扑、`RxList` 子节点同步、`RelayoutBoundary` 工作队列与 `MeasureCache`（`geom` + `style` + `text` + `tree`）**：补齐父子/兄弟拓扑操作、`bind_children_list`、`MeasureCache` 量化命中与退役 `ShapedTextId` 自动释放完整白盒/黑盒单测。
2. **M2 — W3C Flexbox 完整求解器与 `O(|Δ_layout|)` `LayoutPatch`（`flex` + `src/`）**：基于 `ChildSolver` 完成单行/多行 Flexbox、`margin: auto`、`inset` 绝对定位、基线对齐、累积边缘像素对齐与局部边界 `O(1)` 增量重算计数断言，对齐 Taffy / Yoga 核心几何用例。
3. **M3 — CSS Grid 核心求解与 `Flex <-> Grid` 深度嵌套互操作（`grid` + `src/`）**：实现定长/百分比/`fr`/`minmax`/`auto` 轨道求解与自动放置，通过 `UnifiedSolver` 验证多层 Flex/Grid 交替嵌套用例。
4. **M4 — 8 字节对齐扁平二进制协议与万级节点基准门禁（`wire` + `bench`）**：实现零堆指针小端字节流编码/解码往返测试与 10,000 节点初始/增量布局基准测试。

---

## 5. 开发纪律与门禁命令

- 接口更新：修改公开签名后执行 `bash scripts/update-mbti.sh`（严禁裸跑 `moon info` 污染 `.deps/delta`）。
- 标准验收门禁：`bash scripts/ci.sh`（强制校验格式、全子包 `.mbti` 零漂移与零未跟踪残留、`native` / `js` / `wasm-gc` 三后端零警告编译与测试全绿，并校验上游 `.deps/delta` 未被改动）。
