# layout 项目画像

## 1. 项目定位

`fluxionlab/layout` 是 FluxionLab 全栈跨端技术栈的 **L2 纯 MoonBit 增量约束布局与文本测量缓存内核**，直接构建在 L0 无环响应式与集合代数底座 `fluxionlab/delta`（`@delta`）之上，并严格遵循跨仓规范 [`docs/l2-architecture-and-seam-contract.md`](l2-architecture-and-seam-contract.md)。

它在整个五端体系中的职责是：**为所有非 DOM 原生目标——包括 L3 Desktop 桌面组（`macOS + Windows`，配合 `@locus` GPU 场景图）与 L3 Mobile 移动组（`fluxionlab/basis`：`iOS + Android` 原生控件树）以及跨端 `<LocusSurface>` 内部自动排版——提供统一、零平台宿主耦合的 W3C Flexbox / CSS Grid / Box Model 几何求解器，并将 `@delta` 的细粒度信号与 `ListPatch` 转化为 `O(|Δ_layout|)` 增量 `LayoutPatch` 流与单帧扁平二进制指令缓冲。**（注：Web 组 `fluxionlab/facet` 的常规 DOM 视图直接使用浏览器原生 CSS 引擎，不经过本库。）

核心架构方向：**100% 纯 MoonBit 三后端同构（`native` / `js` / `wasm-gc`）、Arena 代数句柄（`#valtype` `LayoutNodeId`）无环树存储、`@delta.OwnerScope` 自动生命周期回收、`RelayoutBoundary` 脏冒泡截断 + 多槽位约束测量缓存，以及文本塑形句柄（`ShapedTextId`）零重复计算直通协议。**

---

## 2. 功能目标与核心概念

1. **Arena 无环布局树与 `@delta` 响应式直连（`LayoutTree`）**：
   - 支持命令式静态写属性（供基准测试与底层直接驱动）与**响应式信号直绑**（`bind_style_atom`、`bind_children_rx_list`）：
     - 样式 `@delta.Atom` 变更自动标记目标节点脏并沿父链冒泡；
     - 子节点 `@delta.RxList` 发出的 `ListPatch`（`Splice`、`Reorder`、`SetAt`、`Clear`、`ReplaceAll`）以 `O(|Δ|)` 增量维护子节点邻接表，无需重建父容器或未变更兄弟子树。
   - 每个 `LayoutNode` 携带调用方注入的 `user_tag : Int32`（用于 L3 `O(1)` 映射至 `@locus.SceneNodeId` 或 Mobile `NativeViewId`），并在活跃 `@delta.OwnerScope` 销毁时自动释放槽位、测量缓存与响应式订阅。
2. **W3C 标准盒模型、Flexbox 与 CSS Grid 求解**：
   - 完整支持 `margin` / `padding` / `border` / `inset`、`box-sizing`、`min/max-width`、`min/max-height`、`aspect_ratio`、`Display::None` 以及 `Position::Relative` / `Position::Absolute`；
   - 完整支持 CSS Flexbox（主轴/交叉轴方向、单行/多行 `FlexWrap`、`flex_grow` / `flex_shrink` / `flex_basis`、`gap`、对齐属性及 `AlignItems::Baseline` 首行基线对齐）；
   - 支持核心 CSS Grid 轨道求解（定长、百分比、`fr` 弹性分数、`minmax`、`auto` 及显式/自动网格放置）；
   - **同时输出视口框与滚动内容框**：每个节点的 `LayoutFrame` 同时包含 `rect : Rect` 与溢出内容总尺寸 `content_size : Size`（直接服务于桌面滚动条、原生 `UIScrollView` 与 `@headless` 虚拟滚动容器）。
3. **可注入文本测量与塑形句柄缓存（`TextMeasurer` & `MeasureCache`）**：
   - 通过纯同步 `TextMeasurer` Trait 解耦 OS 字体引擎（测试中使用确定性 `MonospaceTestMeasurer`，生产环境由 L4 注入 `CoreText` / `DirectWrite` / `StaticLayout` / Canvas 测量器）；
   - 内置量化宽度容差与多槽位约束缓存，防止 Flexbox 多趟协商反复跨 C-FFI 测量同一文本；
   - 将采纳的宿主段落塑形句柄 `shaped_text_id : Int32` 直接随 `LayoutFrame` 与 `LayoutPatch` 透传给 `@locus` 或原生绘制层，消除“布局测一次、渲染再塑形一次”的双倍开销。
4. **真正的 `O(|Δ_layout|)` 增量求解与扁平二进制编码（`LayoutPatch` & `wire`）**：
   - **向上截断（`RelayoutBoundary`）**：具备明确固定宽高且 `Overflow != Visible` 的容器构成重排隔离边界，内部子节点变更不向边界外部祖先冒泡脏标记；
   - **向下剪枝（Constraint Memoization）**：未标脏且父容器传入的可用尺寸约束与上次缓存命中的子树直接 `O(1)` 跳过递归；
   - **增量输出**：仅收集并输出 `LayoutFrame`（或像素对齐后的帧）真正发生改变的节点 `Array[LayoutPatch]`，并支持通过 `src/wire` 编码为小端连续二进制缓冲供 Native C-FFI / JNI 单帧单次读取。

### 明确的非目标

- 不直接绑定任何 OS 字体库（不链接 CoreText / HarfBuzz / DirectWrite）或浏览器 DOM；
- 不解析 CSS 原始文本字符串或选择器级联（样式在编译期/运行期以强类型 `BoxStyle` 结构化传入）；
- 不承担视觉材质（颜色、圆角、阴影）、自由 2D 旋转缩放矩阵或几何指针 Hit-Testing（归属 `fluxionlab/locus`）。

---

## 3. 技术目标与不变量

1. **Perceus 零内存泄漏**：树中父子/兄弟拓扑一律通过 `#valtype` `LayoutNodeId` 整型槽位表达，严禁双向对象强引用；所有单测必须同时验证 `tree.diagnostics().is_clean()` 与 `rt.diagnostics().is_clean()`。
2. **严格的增量复杂度断言**：在万级节点树中修改 `RelayoutBoundary` 内部单个叶节点尺寸时，`TextMeasurer` 调用次数、参与重算节点数及输出的 `LayoutPatch` 数量必须为 `O(1)` 常数级，单测中必须包含显式的节点访问计数断言。
3. **跨仓标量与坐标零偏差**：集合索引与计数统一使用 `Int32`，逻辑坐标与尺寸统一使用 `Double`（左上角原点，`+X` 向右，`+Y` 向下），严格遵守 [`docs/l2-architecture-and-seam-contract.md`](l2-architecture-and-seam-contract.md)。
4. **三后端一等公民门禁**：`--target native`、`--target js`、`--target wasm-gc` 编译零警告、测试 100% 全绿。

---

## 4. 子包分层与代码职责

仓库按严格单向无环 DAG 划分为 6 个子包与 1 个根门面包：

- `src/geom/`（`fluxionlab/layout/geom`）：`LayoutNodeId`、`ShapedTextId`、`Point`、`Size`、`Rect`、`Edges`、`LayoutFrame`、`LayoutPatch` 及高分屏物理像素对齐函数 `snap_to_pixel_grid`。最底层包，不依赖仓库内任何其它子包。
- `src/style/`（`fluxionlab/layout/style`）：`Dimension`、`AvailableSpace`、`Display`、`Position`、`FlexDirection`、`FlexWrap`、`AlignItems`、`AlignSelf`、`AlignContent`、`JustifyContent`、`Overflow`、Grid 轨道类型及 `BoxStyle`。仅依赖 `src/geom`。
- `src/text/`（`fluxionlab/layout/text`）：`TextMeasureResult`、`TextMeasurer` Trait、确定性测试用 `MonospaceTestMeasurer` 及量化约束测量缓存 `MeasureCache`。仅依赖 `src/geom`、`src/style`。
- `src/tree/`（`fluxionlab/layout/tree`）：Arena 节点槽位表、`@delta.OwnerScope` 自动清理、`@delta.Atom` / `@delta.RxList` 响应式桥接、`RelayoutBoundary` 判定与脏传播状态机、多槽位布局缓存与 `RetainedDiagnostics`。依赖 `fluxionlab/delta`、`src/geom`、`src/style`、`src/text`。
- `src/flex/`（`fluxionlab/layout/flex`）：W3C Flexbox 单行/多行主交叉轴协商、基线对齐、绝对定位偏移与 `content_size` 求解器。依赖 `src/geom`、`src/style`、`src/text`、`src/tree`。
- `src/grid/`（`fluxionlab/layout/grid`）：CSS Grid 显式/隐式轨道尺寸解析、自动放置与网格项定位求解器。依赖 `src/geom`、`src/style`、`src/text`、`src/tree`。
- `src/wire/`（`fluxionlab/layout/wire`）：`Array[LayoutPatch]` 的小端扁平二进制帧编码与解码校验器（服务 Native C-FFI / JNI 零堆指针批量传输）。仅依赖 `src/geom`。
- `src/`（根门面 `fluxionlab/layout`）：重导出核心公开类型、构建器与增量求解入口，不含底层算法实现。

**禁止事项**：严禁反向跨层依赖（如 `src/geom` 或 `src/style` 引用 `src/tree`），严禁在任何包引入宿主平台 FFI。

---

## 5. 推荐演进里程碑（供后续独立 Session 接力执行）

1. **M1 — Arena 布局树、响应式拓扑同步与测量缓存底座（`geom` + `style` + `text` + `tree`）**：完成代数句柄 Arena、`@delta.OwnerScope` 销毁零残留、`Atom` 样式绑定、`RxList` 子列表 `ListPatch` 同步、`RelayoutBoundary` 脏冒泡截断及 `MeasureCache` 白盒与黑盒测试。
2. **M2 — W3C Flexbox 完整求解与 `LayoutPatch` 增量输出（`flex`）**：实现完整 Flexbox 主/交叉轴弹性分配、折行、基线对齐、绝对定位、`content_size` 溢出统计与 `scale_factor` 像素网格对齐，对齐 Taffy / Yoga 核心 Flexbox 几何用例集，并验证局部脏子树 `O(|Δ_layout|)` 重算计数不变量。
3. **M3 — CSS Grid 核心轨道求解（`grid`）**：实现定长/百分比/`fr`/`minmax`/`auto` 轨道求解与自动放置，并与 Flexbox 嵌套互操作。
4. **M4 — 扁平二进制指令协议与万级节点基准门禁（`wire` + `bench`）**：实现 `LayoutPatch` 小端二进制编码器/解码往返验证，建立 10,000 节点初始布局与局部增量更新基准测试。

---

## 6. 编码原则、上游入口与 CI 门禁

- **上游只读契约**：`../delta/src/pkg.generated.mbti`、`../delta/src/core/pkg.generated.mbti`、`../delta/src/list/pkg.generated.mbti`、`../delta/src/patch/pkg.generated.mbti`（严格只读）。
- **跨仓拼接铁律**：修改 `LayoutNodeId`、`LayoutFrame`、`LayoutPatch`、`TextMeasurer` 或 `wire` 二进制头格式前，必须核对 [`docs/l2-architecture-and-seam-contract.md`](l2-architecture-and-seam-contract.md) 确保与 `fluxionlab/locus` 及 L3（Desktop / `basis`）无缝兼容。
- **统一本地门禁（A 类验收契约）**：
  ```bash
  bash scripts/ci.sh
  ```
  依次强制检查：`scripts/ensure-deps.sh` 工作区链接、`moon fmt --check ./src`、`moon info ./src` 后 `*.mbti` 零未提交漂移、`moon check --deny-warn`（`native` / `js` / `wasm-gc`）及三后端 `moon test` 全量通过。
