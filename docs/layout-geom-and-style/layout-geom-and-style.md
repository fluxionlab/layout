```text
status: 实现中
design-round: 1/3
cycle: 2/5
current-milestone: M-03
milestones: 2/3
risks: 3/3
progress: remaining-milestones(down): 3, 2, 1
reentries: 0
next-step: M-03 / Step 1：合并最新 origin/main、通过本地全量 bash scripts/ci.sh、推送分支并通过 gh pr create / gh pr merge 合入 main，保存证据并提交检查点，标 M-03 为待审
```

# 设计文档：layout-geom-and-style

## 1. 背景与基线

- **任务目标**：按队列 `Q-01` 要求，在 `fluxionlab/layout` 从零构建最底层的两个单向无环纯 MoonBit 子包：`src/geom/`（`fluxionlab/layout/geom`，零内部子包依赖）与 `src/style/`（`fluxionlab/layout/style`，仅依赖 `src/geom`），并在三后端全绿后通过 PR 合入 `main`。
- **基线状态**（证据：`docs/layout-geom-and-style/evidence/d0/baseline-ci.txt`）：
  - Git revision：`deec6dc2505cf6832249f6a794cd0cb808d8b6b4`（分支 `layout-geom-and-style`，自 `main` 切出）。
  - 工具链：`moon 0.1.20261207 (454d7df 2026-12-07)`，`node v26.13.0`，`gh` 已登录 `github.com`。
  - 既有源码：仅根包 `src/`（`moon.pkg`、`layout.mbt`、`layout_test.mbt`、`pkg.generated.mbti`），无 `src/geom/` 与 `src/style/`。
  - 既有上游依赖：`.deps/delta` 指向只读 `/Users/draco/Work/fluxionlab/delta`（已在 `.deps/delta/src/core/ids.mbt` 与 `.deps/delta/src/patch/pkg.generated.mbti` 核实 MoonBit 1.0 `#valtype`、`#derive(Eq, Hash, Debug)`、`Int32` 与 `pub` / `pub(all)` 约定）。
  - 基线全量门禁：`bash scripts/ci.sh` 通过（`native` / `js` / `wasm-gc` 各 1 项测试通过、0 警告、`.mbti` 同步、`.deps/delta` 零改动，热缓存墙钟约 1 秒）。

## 2. 目标与完成定义

| 任务目标 / 要求 | 对应子包与交付 | 确立方式 |
|---|---|---|
| 核心目标 1 / REQ-01 | `src/geom/`：`LayoutNodeId`（`#valtype` 私有构造、`NodeIdAllocator` 受控分配、`invalid()`/`is_valid()`/`index()`/`generation()`、`to_u64()`/`from_u64()`）、`ShapedTextId`（`none()`/`is_none()`/`to_u64()`/`from_u64()`） | `src/geom/` 黑盒/白盒测试覆盖 64 位往返、非法位模式、代数复用防 ABA、不可裸下标伪造（`.mbti` 核对） + `bash scripts/ci.sh` 三后端全绿 |
| 核心目标 1 / REQ-02 | `src/geom/`：`Point`、`Size`、`Edges`（轴求和与内缩）、`Rect`（边界净化、空矩形 `union` 单位元、`contains` 恒假） | `src/geom/` 测试覆盖 `NaN`/`±Inf`/`-0.0` 净化与 `Eq` 自反性、空矩形 `union` 左右单位元与 `contains` 边界矩阵 + `bash scripts/ci.sh` 三后端全绿 |
| 核心目标 1 / REQ-03 | `src/geom/`：`LayoutFrame`（`rect`/`content_size`/`padding`/`border`/`first_baseline`/`shaped_text_id`）与 `LayoutPatch`（`Remove`/`Upsert` 携带 `user_tag : UInt64`） | `src/geom/` 测试覆盖构造、净化、`first_baseline` 非有限归一为 `None` 及 `Eq`/`Hash`/`Debug` + `bash scripts/ci.sh` 三后端全绿 |
| 核心目标 1 / REQ-04 | `src/geom/`：父子累积原点边缘像素对齐函数（`round_rect_to_pixel_grid`、`round_rect_with_origin`、`round_layout_frame_to_pixel_grid`） | `src/geom/` 测试在 `1.0`/`1.25`/`1.5`/`2.0`/`3.0` 缩放因子下运行 >= 200 组任意分数切分相邻兄弟矩形（横纵双轴与多级嵌套），断言物理边缘零裂缝与 IEEE-754 1 ULP 内闭合 + 负对照证明独立 `round(width)` 会产生裂缝 + `bash scripts/ci.sh` |
| 核心目标 2 / REQ-05 | `src/style/`：`AvailableSpace`、`Dimension`、`LengthPercentage`、`DimensionEdges`、`LengthPercentageEdges`、`BoxSizing`、`Display`、`Position`、`Overflow`、`OverflowAxes` | `src/style/` 测试覆盖全部枚举变体、默认 `BorderBox`、`NaN`/`±Inf` 构造净化与 `Eq` 自反性 + `bash scripts/ci.sh` |
| 核心目标 2 / REQ-06 | `src/style/`：Flexbox 完整 6 个枚举与 CSS Grid 6 组核心类型（含 `GridTrackSize` 单轨道、`MinMax`、重复轨道 `Repeat` 及 `expand_tracks`） | `src/style/` 测试覆盖全部变体、`GridLine` 合法化、`Repeat` 展开（含嵌套与零/负次数边界）与浮点净化 + `bash scripts/ci.sh` |
| 核心目标 2 / REQ-07 | `src/style/`：统一 `BoxStyle`（`default()`、全套函数式修改器 `with_*`、正有限 `aspect_ratio`、Flex/Grid 字段及 `is_relayout_boundary_candidate` / `is_relayout_boundary_candidate_in_parent`） | `src/style/` 测试覆盖 `BoxStyle` 全部字段修改器、非法 `aspect_ratio` / `NaN` 净化后 `Eq` 自反性及 `RelayoutBoundary` 谓词真值表 + `bash scripts/ci.sh` |
| 核心目标 3 / REQ-08 | 严格隔离目录（仅 `src/geom/`、`src/style/`、`docs/layout-geom-and-style/`）、100% 纯 MoonBit、`.mbti` 同步、PR 合入 `main` | `git diff --name-only origin/main...HEAD` 边界检查 + 本地 `bash scripts/ci.sh` + `gh pr create`/`gh pr merge` + 验收者在 `origin/main` 干净克隆运行 `bash scripts/ci.sh` |

**完成定义**：核心目标 1、2、3 的验收契约全部通过，风险 `R-01..R-03` 全部退休，里程碑 `M-01..M-03` 全部为 `已完成`。

## 3. 决定登记

- **D-01（单向无环子包边界与依赖）**：新建 `src/geom/`（`fluxionlab/layout/geom`，`moon.pkg` 零内部及外部依赖）与 `src/style/`（`fluxionlab/layout/style`，`moon.pkg` 仅导入 `"fluxionlab/layout/geom"`）。严禁修改根包 `src/` 既有文件、`moon.mod`、`scripts/` 或 `.deps/delta`。
  - 理由：严格满足队列 Q-01 与 `docs/agent-project-profile.md` 第 4 节单向分层，保证与下游并行任务零合并冲突。
  - 证据：`docs/agent-project-profile.md`、`src/moon.pkg`、`moon.mod`。
  - 被否方案：在根包 `src/` 直接导出或引入 `@delta` 依赖——违反 Q-01 隔离边界且引入不必要耦合。
  - 若错返工：涉及跨包重命名与下游队列依赖调整。
- **D-02（代数安全句柄 `LayoutNodeId`、`NodeIdAllocator` 与 `ShapedTextId`）**：
  - `LayoutNodeId` 为 `#valtype` + `#derive(Eq, Hash, Debug)` 的 `pub struct`，含私有字段 `priv index : Int32`、`priv generation : Int32`，不提供任何接受裸 `(index, generation)` 的公开构造器。`LayoutNodeId::invalid()` 为 `{ index: -1, generation: 0 }`；`is_valid()` 为 `self.index >= 0 && self.generation > 0`。
  - 提供受控分配辅助 `pub struct NodeIdAllocator`（维护 `generations : Array[Int32]` 与空闲槽位栈 `free_list : Array[Int32]`，代数从 `1` 起单调递增且跳过 `<= 0` 回绕），公开 `new()`、`allocate() -> LayoutNodeId`、`free(LayoutNodeId) -> Bool`、`is_alive(LayoutNodeId) -> Bool`、`live_count() -> Int32`、`slot_count() -> Int32`，供下游 `src/tree` 安全创建与回收句柄。
  - 64 位编解码：`to_u64()` 为 `(self.generation.reinterpret_as_uint().to_uint64() << 32) | self.index.reinterpret_as_uint().to_uint64()`；`from_u64(raw)` 还原高 32 位为 `generation`、低 32 位为 `index`（供 `src/wire` 无损反序列化；任意 `index < 0 || generation <= 0` 包括 `0UL` 均使 `is_valid() == false`）。
  - `ShapedTextId` 为 `#valtype` + `#derive(Eq, Hash, Debug)` 的 `pub struct`，含 `priv raw : UInt64`：`none()` 返回 `0UL`，`is_none()` 判断 `raw == 0UL`，`from_u64(UInt64)` / `to_u64() -> UInt64` 逐比特无损往返。
  - 理由：匹配 `.deps/delta/src/core/ids.mbt` MoonBit 1.0 惯例；`index = -1` 哨兵防止误下标访问槽 0；`NodeIdAllocator` 既满足「不暴露裸下标伪造」又直接服务 Q-04 `src/tree`。
  - 证据：`.deps/delta/src/core/ids.mbt`、MoonBit builtin `.mbti`（`Int32::reinterpret_as_uint`、`UInt64::to_uint`）。
  - 被否方案：公开 `LayoutNodeId::new(index, gen)`（违反 REQ-01 禁止裸下标伪造）；或把 `invalid()` 设为 `{ index: 0, gen: 0 }`（易误索引数组第 0 槽）。
  - 若错返工：影响 `src/wire` 与 `src/tree` 句柄 API。
- **D-03（类型系统边界强制零 `NaN` 污染与空矩形单位元）**：
  - 在 `src/geom` 提供净化函数：`sanitize_finite(v : Double) -> Double`（非有限 `NaN`/`±Inf` 归 `0.0`，`-0.0` 归 `+0.0`）、`sanitize_non_negative(v : Double) -> Double`（非有限或 `< 0.0` 归 `0.0`）、`try_finite(v : Double) -> Double?`、`try_positive_finite(v : Double) -> Double?`。
  - 所有含裸 `Double` 的结构体（`Point`、`Size`、`Edges`、`Rect`、`LayoutFrame`、`BoxStyle`）均使用 `priv` 字段 + 净化构造器（`new`/`try_new`/`zero`/`uniform`/`xy`/`default`/`with_*`）+ `pub` getter；所有含 `Double` 载荷的枚举（`AvailableSpace`、`Dimension`、`LengthPercentage`、`GridMinTrack`、`GridMaxTrack`、`GridTrackSize`）使用只读 `pub enum`（外部可模式匹配，只能经净化函数构造）；无浮点枚举与全字段已净化的复合类型（`LayoutPatch`、`DimensionEdges`、`LengthPercentageEdges`、`OverflowAxes`、`GridPlacement`）可按惯例开放匹配与构造。
  - `Size` 与 `Rect` 的宽高经 `sanitize_non_negative` 净化（负宽高归一为 `0.0` 从而视为非正空矩形；同时 `Rect::try_new` 对非有限或负宽高返回 `None` 供严格校验调用方使用）。`Rect::is_empty()` 为 `width <= 0.0 || height <= 0.0`；`Rect::union(self, other)` 在 `self.is_empty()` 时返回 `other`（若 `other` 也空则返回 `Rect::empty()`），在 `other.is_empty()` 时返回 `self`，严禁拉向 `(0.0, 0.0)`；`Rect::contains(self, p)` 在 `is_empty()` 时恒返回 `false`，否则按半开区间 `x <= p.x && p.x < x + width && y <= p.y && p.y < y + height` 判定。
  - `Edges` 含 `top`/`right`/`bottom`/`left`（经 `sanitize_finite` 净化，允许负边距场景，并另提供 `non_negative` 构造器），提供 `horizontal_sum()`、`vertical_sum()`、`sum_size() -> Size` 及 `Rect::inset(self, edges : Edges) -> Rect`（内缩后负宽高夹紧为 `0.0`）。
  - 理由：在编译期阻断外部绕过构造器注入 `NaN` 的路径，确保所有 `Eq` 结构天然满足自反性 `x == x`，保护 `@delta` 相等性短路。
  - 证据：`.deps/delta/src/patch/pkg.generated.mbti` 验证 `pub` vs `pub(all)` 语义；`docs/l2-architecture-and-seam-contract.md` 第 2 节。
  - 被否方案：`pub(all) struct Rect` 暴露公开字段（外部可直接 `Rect::{ x: 0.0/0.0, ... }` 破坏 `NaN` 零逃逸不变量）。
  - 若错返工：影响 `src/style` 及下游包字段访问方式（getter vs 字段读取）。
- **D-04（高分屏无裂缝累积边缘像素对齐算法与 IEEE-754 精度口径）**：
  - 核心算法：输入未舍入的父节点累积绝对逻辑原点 `parent_origin : Point`、子节点父相逻辑框 `rect : Rect` 与缩放因子 `scale_factor : Double`。若 `scale_factor` 非有限或 `<= 0.0`，直接返回 `rect`。否则利用 MoonBit core 跨后端一致的 round-half-up 舍入（`Double::round()`，并将 `-0.0` 归 `0.0`），并**严格使用右结合 `ox + (rect.x + rect.width)` 与 `oy + (rect.y + rect.height)`**（与相邻兄弟 `x_{i+1} = rect_i.x + rect_i.width`、`y_{i+1} = rect_i.y + rect_i.height` 保持逐比特同一浮点加和，消除 `ox != 0` 时左结合 `(ox + x) + w` 的 1 ULP 跨越舍入边界裂缝）：
    - `parent_x_px = (ox * scale).round()`，`parent_y_px = (oy * scale).round()`
    - `left_px = ((ox + rect.x) * scale).round()`，`right_px = ((ox + (rect.x + rect.width)) * scale).round()`
    - `top_px = ((oy + rect.y) * scale).round()`，`bottom_px = ((oy + (rect.y + rect.height)) * scale).round()`
    - `rel_left = (left_px - parent_x_px) / scale`，`rel_right = (right_px - parent_x_px) / scale`，`width = if rel_right > rel_left { rel_right - rel_left } else { 0.0 }`（纵轴 `rel_top`/`rel_bottom`/`height` 同理）。
  - 提供 `round_rect_to_pixel_grid(parent_origin, rect, scale_factor) -> Rect`、`round_rect_with_origin(parent_origin, rect, scale_factor) -> (Rect, Point)`（第二返回值是未舍入的绝对子原点 `Point::new(ox + rect.x, oy + rect.y)` 供递归下传，避免二次舍入漂移），以及 `round_layout_frame_to_pixel_grid(parent_origin, frame, scale_factor) -> LayoutFrame`。
  - **闭合断言口径**：依据立项实验 `docs/layout-geom-and-style/evidence/d0/pixel-grid-ieee754-exp.txt` 与复核实验 `docs/layout-geom-and-style/evidence/d1/pixel-grid-r01-reverify.txt`（覆盖非零 `ox`、负坐标及 `1.0e7` 大坐标共 7,500 组兄弟对），在 IEEE-754 `Double` 下对非 2 的幂次缩放（如 `1.25` 下 `14/1.25 = 11.2` 与 `58/1.25 = 46.4`）不存在任何双精度数 `w` 满足 `11.2 + w == 46.4` 逐比特相等。因此测试同时断言：(1) 物理像素严格零裂缝 `((left_i + width_i) * scale).round() == (left_{i+1} * scale).round()` 且绝对物理边缘 `((snapped_parent_x + left_i + width_i) * scale).round() == ((snapped_parent_x + left_{i+1}) * scale).round()`（误差 `0` 物理像素）；(2) 相对 ULP 逻辑闭合：`((left_i + width_i) - left_{i+1}).abs() <= 4.0 * 2.220446049250313e-16 * max(|left_i|, |left_{i+1}|, 1.0)`（兼容常规与 `1.0e7` 大坐标，且对 `1.0`/`2.0` 断言严格 `== 0.0`）；(3) 负对照证明独立 `round(width * scale) / scale` 在同批测试数据上确实产生物理像素裂缝。
  - 理由：右结合求右/下绝对边缘彻底消除 `ox != 0` 时的浮点结合律裂缝；相对 ULP 口径在大坐标 `1.0e7` 下同样严格成立。
  - 证据：`docs/layout-geom-and-style/evidence/d0/pixel-grid-ieee754-exp.txt`、`docs/layout-geom-and-style/evidence/d1/pixel-grid-r01-reverify.txt`、MoonBit core `$HOME/.moon/lib/core/double/alias.mbt`。
  - 被否方案：独立舍入 `x` 与 `width`（产生 1px 裂缝）；左结合 `ox + rect.x + rect.width`（独立评审复现 `ox != 0` 下 353 处 1px 裂缝）；固定绝对阈值 `1.0e-12`（在 `1.0e7` 大坐标下被 1 ULP 误差 `3.725e-9` 击穿）。
  - 若错返工：影响 `src/tree` 帧提交阶段的像素对齐集成。
- **D-05（`LayoutFrame` 与 `LayoutPatch` 契约）**：
  - `LayoutFrame` 持有 `rect : Rect`、`content_size : Size`、`padding : Edges`、`border : Edges`、`first_baseline : Double?`（经 `try_finite` 净化，非有限归一为 `None`）、`shaped_text_id : ShapedTextId`，提供 `empty()`、`new(...)`、字段 getter、`with_*`、`padding_box() -> Rect`、`content_box() -> Rect`，派生 `#derive(Eq, Hash, Debug)`。
  - `LayoutPatch` 为 `pub(all) enum LayoutPatch { Remove(node_id~ : LayoutNodeId, user_tag~ : UInt64); Upsert(node_id~ : LayoutNodeId, user_tag~ : UInt64, frame~ : LayoutFrame) }`，派生 `#derive(Eq, Hash, Debug)`。
  - 理由：逐字段对齐 REQ-03、Q-03（`src/wire` 序列化）与 Q-04（`src/tree` 增量提交）。
  - 证据：`docs/l2-architecture-and-seam-contract.md` 第 3.2 节、队列文档 Q-01/Q-03/Q-04。
  - 被否方案：省略 `user_tag` 或 `shaped_text_id`（违背防 ABA 与文本一次塑形透传契约）。
  - 若错返工：影响 `src/wire` 与 `src/tree`。
- **D-06（盒模型尺度、`Percent` 单位约定与双轴 `Overflow` 净化约定）**：
  - **`Percent(Double)` 统一单位约定（覆盖 `Dimension`、`LengthPercentage` 及 `D-07` 全部 Grid 轨道 `Percent`）**：全仓统一采用**比例制（`0.0..1.0` 对应 `0%..100%`）**，例如 `Percent(0.5)` 表示 `50%`、`Percent(1.0)` 表示 `100%`（与项目画像参考的 Taffy 约定一致，且解析时直接 `basis * p` 避免非二进制精确数 `/ 100.0` 带来的额外舍入）。
  - `AvailableSpace`（`pub enum`：`Definite(Double)` / `MinContent` / `MaxContent`）：`definite(v)` 对有限值夹紧 `>= 0.0`、对 `+Inf` 归 `MaxContent`、对 `NaN`/`-Inf` 归 `Definite(0.0)`；另提供 `try_definite(v) -> AvailableSpace?`。
  - `Dimension`（`pub enum`：`Auto` / `Px(Double)` / `Percent(Double)`）：`px(v)` / `percent(v)` 经 `sanitize_finite` 净化（允许负有限值以支持负 `margin` 与负 `inset`），另提供 `try_px` / `try_percent` 及 `resolve(basis : Double) -> Double?`（`Auto => None`，`Px(v) => Some(v)`，`Percent(p) => Some(sanitize_finite(sanitize_non_negative(basis) * p))`——`basis` 为 `NaN`/`±Inf`/负值时统一按 `0.0` 处理，且乘法溢出受 `sanitize_finite` 保护）。
  - `LengthPercentage`（`pub enum`：`Px(Double)` / `Percent(Double)`）：用于 `padding`/`border`/`gap`，`px(v)` / `percent(v)` 经 `sanitize_non_negative` 净化（按 CSS 规范不允许负值），提供 `resolve(basis : Double) -> Double`（`Px(v) => v`，`Percent(p) => sanitize_non_negative(sanitize_non_negative(basis) * p)`——当 `basis` 为 `NaN`/`±Inf`/负值时返回 `0.0`，且乘法溢出保护为有限非负值）。
  - `DimensionEdges` / `LengthPercentageEdges` 含 `top`/`right`/`bottom`/`left`，提供 `zero()`、`auto()`（仅 `DimensionEdges`）、`uniform(v)`、`xy(h, v)`。
  - `BoxSizing`（默认 `BorderBox`、`ContentBox`）、`Display`（`Flex`、`Grid`、`Block`、`None`）、`Position`（`Relative`、`Absolute`）、`Overflow`（`Visible`、`Hidden`、`Scroll`、`Clip`）及 `OverflowAxes { x : Overflow, y : Overflow }`（默认双轴 `Visible`，提供 `visible()`、`both(o)`、`xy(x, y)`）。
  - 理由：统一比例制消除跨包 100 倍歧义，精准区分可负尺度（`margin`/`inset`）与非负尺度（`padding`/`border`/`gap`/`AvailableSpace`），消除下游重复防御代码。
  - 证据：CSS Box Model / Flexbox 规范、Taffy `LengthPercentage::Percent` 比例制、REQ-05。
  - 被否方案：百分数制 `0.0..100.0`（每次解析须 `/ 100.0` 引入二进制浮点舍入误差且与 Taffy 反向）；令 `Dimension::px` 禁止负值（会破坏负 `margin` 与负 `inset` 合法用例）。
  - 若错返工：影响 `src/flex` 与 `src/grid` 的百分比、边距和定位求解。
- **D-07（Flexbox 与 CSS Grid 样式类型与重复轨道展开）**：
  - Flexbox 枚举：`FlexDirection`、`FlexWrap`、`JustifyContent`、`AlignItems`、`AlignSelf`、`AlignContent` 逐一按 REQ-06 变体命名，全部 `pub(all) enum` + `#derive(Eq, Hash, Debug)`。
  - Grid 轨道：`GridMinTrack`（`Auto | MinContent | MaxContent | Px(Double) | Percent(Double)`，长度非负有限净化，`Percent` 同 `D-06` 比例制）、`GridMaxTrack`（`Auto | MinContent | MaxContent | Px(Double) | Percent(Double) | Fr(Double)`，长度与 `fr` 非负有限净化，`Percent` 同 `D-06` 比例制）、`GridTrackSize`（`Auto | MinContent | MaxContent | Px(Double) | Percent(Double) | Fr(Double) | MinMax(GridMinTrack, GridMaxTrack) | Repeat(Int32, Array[GridTrackSize])`，`Percent` 同 `D-06` 比例制），提供 `GridTrackSize::expand_tracks(tracks : Array[GridTrackSize]) -> Array[GridTrackSize]`（扁平展开所有 `Repeat`，`count <= 0` 展开为空，含递归深度保护避免栈溢出）。
  - `GridAutoFlow`（`Row | Column | RowDense | ColumnDense`）；`GridLine`（只读 `pub enum`：`Auto | Index(Int32) | Span(Int32)`，其中 `index(0)` 归一为 `Auto`，`span(n)` 夹紧 `>= 1`）；`GridPlacement`（`row_start`, `row_end`, `column_start`, `column_end`，默认全 `Auto`）。
  - 理由：覆盖 Q-01 与 Q-06（`src/grid`）所需的全部轨道模板、重复轨道展开与网格线定位表达，且与 `D-06` 共享同一比例制百分比单位。
  - 证据：REQ-06、队列 Q-06 正文。
  - 被否方案：不提供 `Repeat` 变体或展开函数（缺 REQ-06 要求的重复轨道展开描述）。
  - 若错返工：影响 `src/grid` 显式轨道构建。
- **D-08（统一 `BoxStyle` 完整默认值表与 `RelayoutBoundary` 候选资格纯函数谓词）**：
  - `BoxStyle`（`pub struct` 私有字段 + `#derive(Eq, Hash, Debug)`）聚合 REQ-07 全部字段，提供 `BoxStyle::default()`、全部 getter 及不可变函数式修改器 `with_*`。`BoxStyle::default()` 逐字段权威默认值表如下：
    - `display`：`Display::Flex`
    - `position`：`Position::Relative`
    - `box_sizing`：`BoxSizing::BorderBox`
    - `overflow`：`OverflowAxes::visible()`（`x = Overflow::Visible`, `y = Overflow::Visible`）
    - `width` / `height` / `min_width` / `min_height` / `max_width` / `max_height`：全部为 `Dimension::Auto`
    - `aspect_ratio`：`None`（修改器经 `try_positive_finite` 过滤，仅接受 `> 0.0` 且有限的值，非法值归一为 `None`）
    - `margin`：`DimensionEdges::zero()`（四边均为 `Dimension::Px(0.0)`）
    - `padding`：`LengthPercentageEdges::zero()`（四边均为 `LengthPercentage::Px(0.0)`）
    - `border`：`LengthPercentageEdges::zero()`（四边均为 `LengthPercentage::Px(0.0)`）
    - `inset`：`DimensionEdges::auto()`（四边均为 `Dimension::Auto`，严禁默认为 `0.0`）
    - `row_gap` / `column_gap`：`LengthPercentage::Px(0.0)`
    - `order`：`0`（`Int32`）
    - `flex_direction`：`FlexDirection::Row`
    - `flex_wrap`：`FlexWrap::NoWrap`
    - `justify_content`：`JustifyContent::FlexStart`
    - `align_items`：`AlignItems::Stretch`
    - `align_self`：`AlignSelf::Auto`
    - `align_content`：`AlignContent::Stretch`
    - `flex_grow`：`0.0`（修改器经 `sanitize_non_negative` 净化）
    - `flex_shrink`：`1.0`（修改器经 `sanitize_non_negative` 净化）
    - `flex_basis`：`Dimension::Auto`
    - `grid_template_rows` / `grid_template_columns` / `grid_auto_rows` / `grid_auto_columns`：空数组 `[]`
    - `grid_auto_flow`：`GridAutoFlow::Row`
    - `grid_placement`：`GridPlacement::auto()`（四条线均为 `GridLine::Auto`）
  - `RelayoutBoundary` 候选纯函数谓词：
    - `BoxStyle::is_relayout_boundary_candidate(self) -> Bool`：当且仅当 `self.display != Display::None`、`self.width` 与 `self.height` 均为非负 `Dimension::Px(_)`、`self.overflow.x != Overflow::Visible && self.overflow.y != Overflow::Visible`、且 `self.align_self != AlignSelf::Baseline`。
    - `BoxStyle::is_relayout_boundary_candidate_in_parent(self, parent_align_items : AlignItems) -> Bool`：在自身候选成立的前提下，额外排除 `self.align_self == AlignSelf::Auto && parent_align_items == AlignItems::Baseline`（防止通过默认继承向父容器贡献首行基线）。
  - 理由：逐字段锁定 `BoxStyle::default()`（特别是 `display = Flex`、`box_sizing = BorderBox`、`inset = Auto`、`flex_shrink = 1.0`）对齐 Taffy/CSS 与 Q-04/Q-05/Q-06 预期，消除下游歧义；`RelayoutBoundary` 谓词与 Q-04 严格一致。
  - 证据：REQ-05、REQ-07、队列 Q-04/Q-05/Q-06 正文。
  - 被否方案：`inset` 默认 `0.0`（会破坏绝对定位缺省静态位置回退）；`display` 默认 `Block`（与 Taffy 现代 UI 默认 Flex 容器不一致）；仅检查 `width`/`height` 为 `Px` 而忽略 `overflow` 或 `Baseline`（会破坏边界截断正确性）。
  - 若错返工：影响 `src/tree`、`src/flex`、`src/grid` 全部默认样式行为。
- **D-09（隔离 worktree 合入 `main` 与干净克隆终验）**：最后一个里程碑 `M-03` 按任务特定说明第 4 条完成 `origin/main` 合并、全量 `bash scripts/ci.sh`、推送与 `gh pr create`/`gh pr merge`，并由验收者在 `origin/main` 干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）上独立验证 `bash scripts/ci.sh` 与目录边界。
  - 理由：任务特定说明第 4 条硬性要求。
  - 证据：任务文件「任务特定说明」第 4 条。
  - 被否方案：停留在分支未合入 `main`——不满足核心目标 3。
  - 若错返工：导致队列下游 Q-02/Q-03 无法从 `main` 继承 `src/geom` 与 `src/style`。
- **D-10（`round_layout_frame_to_pixel_grid` 对齐范围，回答 M-01/Step 1 工作者提问）**：`round_layout_frame_to_pixel_grid(parent_origin, frame, scale_factor) -> LayoutFrame` 采纳方案 (A)：仅通过 `round_rect_to_pixel_grid(parent_origin, frame.rect(), scale_factor)` 对齐 `frame.rect`，保持 `content_size`、`padding`、`border`、`first_baseline` 与 `shaped_text_id` 原样不变；当 `scale_factor` 非有限或 `<= 0.0` 时原样返回 `frame`。
  - 理由：子节点定位基于父节点未舍入累积原点与解析内边距/边框偏移，若独立对 `padding`/`border` 舍入反而会在父内容区与首个子节点之间引入新的 1px 像素错位；同时避免破坏 `first_baseline` 与 `content_size` 逻辑度量。
  - 证据：REQ-04、D-04 及 `docs/l2-architecture-and-seam-contract.md` 第 3.2 节。
  - 被否方案：方案 (B) 独立舍入 `padding`/`border`/`content_size`/`first_baseline`（会与累积原点子项对齐产生错位）。
  - 若错返工：仅影响单个辅助函数，易于局部调整。

## 4. 风险清单

| 编号 | 状态 | 不确定的量 | 依赖它的决定 | 消除方式与分支 |
|---|---|---|---|---|
| R-01 | 已退休 | 非 2 的幂次缩放因子（`1.25`/`1.5`/`3.0`）、非零父原点与大坐标（`1.0e7`）下累积边缘像素对齐的 IEEE-754 浮点精度行为 | D-04 | 已在立项期通过 `docs/layout-geom-and-style/evidence/d0/pixel-grid-ieee754-exp.txt` 与 `docs/layout-geom-and-style/evidence/d1/pixel-grid-r01-reverify.txt`（覆盖 `ox != 0`、负坐标及 `1.0e7` 大坐标共 7,500 组兄弟对）退休：证实右结合 `ox + (x + w)` + `(l_px - p_px) / scale` 实现物理像素 0 裂缝且逻辑相对误差 `<= 4 * DBL_EPSILON * max(|left_i|, |left_{i+1}|, 1.0)`。 |
| R-02 | 已退休 | MoonBit `0.1.20261207` 在 `native`/`js`/`wasm-gc` 三后端下 `#valtype` + `#derive(Eq, Hash, Debug)`、`Double::round()`（含负半值）与 `Int32`/`UInt64` 位重解释的行为一致性 | D-02, D-03, D-04 | 已在 Cycle 1 经干净克隆三后端 `bash scripts/ci.sh`（14/14 通过，证据：`evidence/cycle-1/acceptor-verify.txt`）退休：证实三后端 `Double::round()` 在正负半值与大坐标 `1.0e7 + 0.125` 均严格一致（round-half-up 趋向 `+Inf`），`#valtype` + `#derive(Eq, Hash, Debug)` 与 `Int32`/`UInt64` 位重解释完全一致。 |
| R-03 | 已退休 | 含递归枚举数组 `Array[GridTrackSize]` 的大型结构体 `BoxStyle` 在三后端下 `#derive(Eq, Hash, Debug)` 及 `bash scripts/update-mbti.sh` 的编译与零警告表现 | D-07, D-08 | 已在 Cycle 2 经干净克隆三后端 `bash scripts/ci.sh`（25/25 通过，证据：`evidence/cycle-2/acceptor-verify.txt`）及对抗性验证退休：证实自动 `#derive(Eq, Hash, Debug)` 对递归 `GridTrackSize` 与 33 字段 `BoxStyle` 在 `native`/`js`/`wasm-gc` 三后端均零警告编译、`.mbti` 零漂移且 `Eq`/`Hash`/`Debug` 行为一致（无需手写 `Hash` 备选分支）。 |

## 5. 验收契约

本任务全部核心目标均为 **A 类可执行契约**。

### 契约 C-01（核心目标 1：`src/geom/`）
- **人口权威来源**：`src/geom/` 全部公开类型与函数（由 `src/geom/pkg.generated.mbti` 权威枚举）及 REQ-01..REQ-04 规定的全部边界矩阵（64 位句柄往返、`NaN`/`±Inf` 净化、空矩形 `union`/`contains`、`1.0`/`1.25`/`1.5`/`2.0`/`3.0` 缩放下 >= 200 组任意分数切分相邻兄弟矩形对齐）。
- **信任基**：MoonBit 1.0 编译器与标准库三后端运行时（`native`/`js`/`wasm-gc`）、`scripts/ci.sh` 门禁脚本。
- **未知即失败**：`moon check --deny-warn` 任何警告、`moon test` 任何失败、`.mbti` 漂移或未跟踪文件、或测试中出现任何 `NaN`/物理像素裂缝均判失败。
- **残余容忍**：`0`（与 Task 价值判断一致）。
- **资格化方式**：正向验证全部不变量测试通过；像素对齐另附负对照测试（独立 `round(width * scale) / scale` 在同一分数切分序列上产生 `>= 1` 物理像素裂缝），证明断言能拒绝错误实现。
- **真实切片运行与单位成本**：已在 `d0` 基线运行 `bash scripts/ci.sh`（证据：`docs/layout-geom-and-style/evidence/d0/baseline-ci.txt`，通过 1 / 失败 0 / 未知 0，热缓存墙钟约 1 秒；冷编译预计 5–15 秒）。

### 契约 C-02（核心目标 2：`src/style/`）
- **人口权威来源**：`src/style/` 全部公开样式枚举、结构体、`BoxStyle` 修改器与 `RelayoutBoundary` 谓词（由 `src/style/pkg.generated.mbti` 权威枚举）及 REQ-05..REQ-07 规定的 `NaN`/非法输入净化与 `Eq` 自反性矩阵。
- **信任基**：MoonBit 1.0 三后端运行时与 `scripts/ci.sh`。
- **未知即失败**：同 C-01。
- **残余容忍**：`0`（与 Task 价值判断一致）。
- **资格化方式**：正向覆盖全部枚举变体、默认 `BorderBox`、`Repeat` 展开、`BoxStyle` 修改器与 `RelayoutBoundary` 真值表；负向/边界输入注入 `0.0/0.0`、`1.0/0.0`、`-1.0/0.0`、负 `aspect_ratio`/`0.0`、负 `padding`/`Span(0)`/`Index(0)` 验证全部净化为合法有限值且满足 `x == x`。
- **真实切片运行与单位成本**：同 C-01（`docs/layout-geom-and-style/evidence/d0/baseline-ci.txt`，门禁单次运行约 1–15 秒）。

### 契约 C-03（核心目标 3：隔离边界与合入 `main`）
- **人口权威来源**：分支相对 `origin/main` 的全部变更文件集合（`git diff --name-only origin/main...HEAD`）以及合并后 `origin/main` 干净克隆仓库。
- **信任基**：Git、`gh` CLI、`scripts/ci.sh`（设置 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）。
- **未知即失败**：出现任何不在 `src/geom/`、`src/style/`、`docs/layout-geom-and-style/` 内的改动文件，或 `.deps/delta` 产生改动，或源码出现 `extern "js"`/`extern "C"`，或干净克隆 `bash scripts/ci.sh` 非零退出，均判失败。
- **残余容忍**：`0`（与 Task 价值判断一致）。
- **资格化方式**：自动化路径白名单检查命令 + 干净克隆执行 `bash scripts/ci.sh`。
- **真实切片运行与单位成本**：`d0` 基线 `bash scripts/ci.sh` 通过（`docs/layout-geom-and-style/evidence/d0/baseline-ci.txt`），干净克隆单次完整验证预计 1–2 分钟。

## 6. 圈计划

| 里程碑 | 状态 | 前置 | 覆盖要求 | 退休风险 | 进度量 | 估算圈数 |
|---|---|---|---|---|---|---|
| M-01 | 已完成 | 无 | 核心目标 1 / REQ-01..REQ-04 | R-02 | `remaining-milestones(down)` | 1–2 圈 |
| M-02 | 已完成 | M-01 | 核心目标 2 / REQ-05..REQ-07 | R-03 | `remaining-milestones(down)` | 1–2 圈 |
| M-03 | 开放 | M-02 | 核心目标 3 / REQ-08 | 无 | `remaining-milestones(down)` | 1 圈 |

### M-01（竖切片：`src/geom/` 基础几何、句柄、帧/Patch 契约与无裂缝像素对齐）
- **可观察结果**：`src/geom/` 子包建立，包含 `moon.pkg`、全部公开类型与算法、`pkg.generated.mbti` 与完备单元测试，三后端 `bash scripts/ci.sh` 零警告全绿。
- **验收命令**：
  ```bash
  export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH"
  export DELTA_DIR="/Users/draco/Work/fluxionlab/delta"
  bash scripts/ci.sh
  ```
  同时检查 `git diff --name-only origin/main...HEAD` 仅含 `src/geom/` 与 `docs/layout-geom-and-style/`，以及 `grep -rn 'extern "' src/geom/` 无输出。
- **量反映不了的完成条件**：
  1. `src/geom/pkg.generated.mbti` 中 `LayoutNodeId` 无公开裸 `(index, generation)` 构造入口，且含 `NodeIdAllocator` 受控分配、`invalid()`、`is_valid()`、`index()`、`generation()`、`to_u64()`、`from_u64()`；`ShapedTextId` 含 `none()`、`is_none()`、`to_u64()`、`from_u64()`。
  2. 测试覆盖：64 位往返与非法位模式；`NaN`/`±Inf`/`-0.0` 净化后全部几何与帧结构 `Eq` 自反性；空矩形 `union` 左右单位元与 `contains` 恒假；`1.0`/`1.25`/`1.5`/`2.0`/`3.0` 缩放因子（含非零 `ox`/`oy`、负坐标与 `1.0e7` 大坐标）下 >= 200 组分数切分相邻兄弟矩形零物理裂缝与相对 ULP 逻辑闭合，以及独立 `round(width)` 产生裂缝的负对照；`LayoutFrame`/`LayoutPatch` 全字段覆盖。
- **初始步划分**：
  - **M-01 / Step 1**：创建 `src/geom/` 全部实现与测试，运行 `bash scripts/update-mbti.sh` 与 `bash scripts/ci.sh` 通过，自查后提交检查点并推送 `origin layout-geom-and-style`，标 `M-01` 为 `待审`。

### M-02（`src/style/` 盒模型、Flexbox、CSS Grid 样式与 `BoxStyle`）
- **可观察结果**：`src/style/` 子包建立（仅依赖 `fluxionlab/layout/geom`），完整覆盖 REQ-05..REQ-07，`pkg.generated.mbti` 同步，三后端 `bash scripts/ci.sh` 零警告全绿。
- **验收命令**：同 M-01 `bash scripts/ci.sh`，并检查 `src/style/moon.pkg` 仅导入 `fluxionlab/layout/geom`、`git diff --name-only origin/main...HEAD` 仅含 `src/geom/`、`src/style/` 与 `docs/layout-geom-and-style/`、`grep -rn 'extern "' src/style/` 无输出。
- **量反映不了的完成条件**：
  1. REQ-05 全部基础尺度/盒模型/双轴 `Overflow` 类型完备，`BoxSizing` 默认 `BorderBox`，全包 `Percent` 统一采用 `0.0..1.0` 比例制，`LengthPercentage::resolve`/`Dimension::resolve` 覆盖非有限与负 `basis` 边界，浮点入口过滤 `NaN`/非有限值且 `Dimension` 允许负有限值、`LengthPercentage` 夹紧非负。
  2. REQ-06 全部 Flexbox 6 个枚举与 CSS Grid 6 组核心类型完备，含 `GridTrackSize::Repeat` 与 `expand_tracks` 展开及 `GridLine` 合法化。
  3. REQ-07 统一 `BoxStyle`（`default()`、全套 `with_*` 修改器、正有限 `aspect_ratio`、`RelayoutBoundary` 候选纯函数谓词）完整实现；测试验证异常/`NaN` 输入净化后 `BoxStyle` 及所有子类型 `Eq` 自反性，以及 `RelayoutBoundary` 谓词真值表全覆盖。
- **初始步划分**：
  - **M-02 / Step 1**：创建 `src/style/` 全部实现与测试，运行 `bash scripts/update-mbti.sh` 与 `bash scripts/ci.sh` 通过，自查后提交检查点并推送 `origin layout-geom-and-style`，标 `M-02` 为 `待审`。

### M-03（边界总检、合入 `main` 与 `origin/main` 干净克隆终验）
- **可观察结果**：分支合并最新 `origin/main`、本地全量 `bash scripts/ci.sh` 全绿、通过 GitHub PR 合入 `main`，且在 `origin/main` 干净克隆上独立运行 `bash scripts/ci.sh` 全部通过。
- **验收命令**：
  1. 工作者合并 `origin/main`（`git fetch origin && git merge --no-edit origin/main`），运行 `bash scripts/ci.sh`，推送 `git push -u origin layout-geom-and-style`，执行 `gh pr create --base main --head layout-geom-and-style --fill` 与 `gh pr merge layout-geom-and-style --merge`。
  2. 验收者在临时干净克隆的 `origin/main` 上（设置 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）执行 `bash scripts/ci.sh` 并核对合入提交仅包含 `src/geom/`、`src/style/` 与 `docs/layout-geom-and-style/`。
- **量反映不了的完成条件**：PR 状态为 `MERGED`，`origin/main` 包含全部 `src/geom/` 与 `src/style/` 交付且干净克隆三后端门禁全绿、零警告、零隔离越界。
- **初始步划分**：
  - **M-03 / Step 1**：执行合并、门禁、推送与 PR 合入，保存证据并提交检查点，标 `M-03` 为 `待审`。

## 7. 估算与硬预算

- **预计总圈数 `C = 5`**（3 个里程碑各 1 圈 + 2 圈缺陷修复/返工缓冲）。
- **估算假设**（本仓首个任务，无历史任务实测单位成本，记为假设并在 `M-01` 验收后核对）：
  - 单步工作者墙钟：约 3–6 分钟；
  - 单圈验收（含干净克隆 + `bash scripts/ci.sh`）：约 1–2 分钟；
  - 复评频率：预期 `0` 次运行期复评（A 类确定性契约）。
- **硬预算**：
  - 付费验证上限：`0 美元`（来源：Task 价值判断；已用量：`0 美元`）。
  - 时间与圈数：无用户硬上限。
