```text
status: 已完成
design-round: 2/3
cycle: 3/5
current-milestone: M-03
milestones: 3/3
risks: 4/4
progress: remaining-milestones(down): 3, 2, 1, 0
reentries: 0
next-step: 无（任务已完成，由主 agent 补充终态总结、合入终态记录至 main 并执行队列接力）
```

# 设计文档：layout-text-and-cache

## 1. 背景与基线

- **任务目标**：按队列 `Q-02` 要求，在隔离新子包 `src/text/`（包路径 `fluxionlab/layout/text`，仅依赖 `src/geom` 与 `src/style`）实现纯 MoonBit 1.0 同步文本测量与释放契约、UTF-16 光标/选区/命中几何查询契约、消除多趟布局协商重复跨界测量的 `MeasureCache` 与 `ShapedTextId` 确定性退役生命周期账本，以及 100% 纯内存确定性测试测量桩 `VirtualTextMeasurer`；三后端全绿后通过 PR 合入 `main` 并在 `origin/main` 干净克隆独立核验。
- **基线状态**（证据：`docs/layout-text-and-cache/evidence/d0/baseline-ci.txt`）：
  - Git revision：`c2dd7f290005b9ba7db3ed66a1308b126b7a73ef`（分支 `layout-text-and-cache`，自 `main` 切出，工作树干净）。
  - 工具链：`moon 0.1.20261207 (454d7df 2026-12-07)`，`node v26.13.0`，`gh` 已就绪。
  - 既有子包：根包 `src/`、`src/geom/`（提供 `Point`、`Size`、`Rect`、`ShapedTextId`、`sanitize_finite`、`sanitize_non_negative`、`try_finite`、`try_positive_finite`）与 `src/style/`（提供 `AvailableSpace`），尚无 `src/text/`。
  - 上游只读契约：`.deps/delta` 指向只读 `/Users/draco/Work/fluxionlab/delta`（已在 `.deps/delta/src/core/pkg.generated.mbti` 与 `.deps/delta/src/time/pkg.generated.mbti` 核实 FluxionLab MoonBit 1.0 `pub(open) trait` + `&Trait` 特征对象约定）。
  - 基线全量门禁：`bash scripts/ci.sh` 退出码 `0`（`native` / `js` / `wasm-gc` 三后端均为 `25/25` 通过、0 警告、`.mbti` 零漂移、`.deps/delta` 零改动，实测总墙钟约 `2.8` 秒）。

## 2. 目标与完成定义

| 任务目标 / 要求 | 对应交付与位置 | 确立方式 |
|---|---|---|
| 核心目标 1 / REQ-01 | `src/text/moon.pkg`（仅导入 `fluxionlab/layout/geom` 与 `fluxionlab/layout/style`）、仅改动 `src/text/` 与 `docs/layout-text-and-cache/`、100% 纯 MoonBit 零 `extern` | 静态边界检查（`git diff --name-only`、`grep -rn 'extern "' src/text`、`src/text/moon.pkg` 核对） + `bash scripts/ci.sh` 三后端全绿 |
| 核心目标 1 / REQ-02 | `src/text/`：`TextStyle`（`font_family`、`font_size`、`line_height : LineHeight`、`font_weight : FontWeight`、`font_style : FontStyle`、`wrap : TextWrap`、`max_lines : Int32?`）与 `TextMeasureResult`（`size : @geom.Size`、`first_baseline`、`last_baseline`、`line_count : Int32`、`shaped_text_id : @geom.ShapedTextId`），全员 `#derive(Eq, Hash, Debug)` 且构造边界零 `NaN`/`±Inf`/`-0.0` | 黑盒/白盒单元与边界净化测试（验证 `NaN`/`±Inf`/`-0.0`/负值净化后 `Eq` 自反性与 `Hash` 一致性、`try_*` 拒绝非法输入） + `bash scripts/ci.sh` |
| 核心目标 1 / REQ-03 | `src/text/`：`pub(open) trait TextMeasurer`（`measure` / `release`）、`pub(open) trait TextLayoutQuery`（UTF-16 `Int32` 偏移的 `caret_rect` / `selection_rects` / `hit_test_point`）、`TextAffinity`、`TextHitResult` | 黑盒测试（包含外部自定义实现 `TextMeasurer`/`TextLayoutQuery` 与 `&TextMeasurer`/`&TextLayoutQuery` 特征对象调用） + `src/text/pkg.generated.mbti` 签名核对 + `bash scripts/ci.sh` |
| 核心目标 2 / REQ-04 | `src/text/`：`MeasureCache` 多槽位约束缓存（`MinContent`、`MaxContent`、有界 LRU `Definite` 槽位）与 W3C/Yoga 宽度包含复用 + 高度兼容 + 浮点容差 | 黑盒测试：Flexbox/Grid 多趟探测序列（`MaxContent` -> `MinContent` -> `Definite` 多次微调）断言零冗余 `measure_calls()`；负对照验证 `MinContent -> Definite`、`Definite(w_req > w_prev)`、`Definite(w_req < w_actual)` 与更紧 `Definite(h_req < h_actual)` 必未命中 + `bash scripts/ci.sh` |
| 核心目标 2 / REQ-05 | `src/text/`：`MeasureCache` 的 `ShapedTextId` 引用计数与待退役队列（追踪缓存槽位 + `adopted_shaped_text_id`；`invalidate` 保留采纳帧、`adopt` 切换后仅引用归零时入队、`clear_all` 全部退役、`drain_retired`/`drain_retired_into`/`release_retired`） | 黑盒交错状态机测试（LRU 淘汰命中采纳帧、文本/样式变更后旧帧未切换、重复同 ID 多槽位、`adopt(none())`、同 ID 重复 `adopt`、节点销毁），配合 `VirtualTextMeasurer` 断言零早释、零重复释放且终态 `active_shaped_count() == 0`、`invalid_release_calls() == 0` + `bash scripts/ci.sh` |
| 核心目标 3 / REQ-06 | `src/text/`：`VirtualTextMeasurer` 纯内存确定性测量、折行与 UTF-16 `TextLayoutQuery`（ASCII 窄字符、CJK 全角宽字符、显式 `\n`/`\r\n`、`Definite`/`MinContent`/`MaxContent`、`TextWrap`、`max_lines`、UTF-16 Emoji 代理对不可拆分） | 黑盒矩阵测试：ASCII/CJK/Emoji 混合多行折行、单超窄宽度下 Emoji 强制前进不切裂、`caret_rect`/`selection_rects`/`hit_test_point` 在代理对内部偏移与左右半区命中均不切裂代理对 + `bash scripts/ci.sh` |
| 核心目标 3 / REQ-07 | `src/text/`：`VirtualTextMeasurer` 诊断计数器（`measure_calls()`、`release_calls()`、`active_shaped_count()`、`invalid_release_calls()`、`double_release_calls()`、`unknown_release_calls()`、`none_release_calls()`、`assert_no_invalid_releases()`、`assert_clean()` 与可选 `strict_abort? : Bool`） | 黑盒正反对照测试（正常路径计数归零 + 主动触发重复释放/未知 ID/`none()` 释放验证检测器精确捕获并由 `assert_no_invalid_releases` / `assert_clean` 报错） + `bash scripts/ci.sh` |
| 核心目标 3 / REQ-08 | `src/text/pkg.generated.mbti` 同步、三后端全绿、合入 `main` 与干净克隆独立复验 | `bash scripts/update-mbti.sh` + 本地 `bash scripts/ci.sh` + `git fetch origin && git merge --no-edit origin/main` + `gh pr create`/`gh pr merge` + 验收者在 `origin/main` 干净克隆运行 `bash scripts/ci.sh` 及 `<merge_commit>^1..<merge_commit>` 路径检查 |

**完成定义**：全部核心目标契约 `C-01..C-03` 通过，风险 `R-01..R-04` 全部退休，里程碑 `M-01..M-03` 全部为 `已完成`。

## 3. 决定登记

- **D-01（单向无环子包边界与纯 MoonBit 约束）**：新建 `src/text/`（`fluxionlab/layout/text`），`src/text/moon.pkg` 仅导入 `"fluxionlab/layout/geom"` 与 `"fluxionlab/layout/style"`；严禁依赖 `fluxionlab/delta` 或其它子包，严禁使用 `extern "js"` / `extern "C"`，严禁修改 `src/text/` 与 `docs/layout-text-and-cache/` 以外的任何仓库文件。
  - 理由：满足 `REQ-01` 与并行 `Q-03`（`src/wire/`）强隔离零冲突约定。
  - 证据：`docs/agent-project-profile.md` 第 4 节、`docs/layout/layout.md` Q-02 边界条款。
  - 被否方案：在 `src/text/` 引入 `@delta` 响应式绑定——违反分层职责（响应式绑定归 `Q-04` `src/tree/`）。
  - 若错返工：影响 `Q-03` 合并冲突与 `Q-04` 依赖图。

- **D-02（`TextStyle` 与 `TextMeasureResult` 边界净化数据契约）**：
  - `LineHeight` 为只读 `pub enum`（`Normal`、`Multiple(Double)`、`Px(Double)`），`#derive(Eq, Hash, Debug)`；提供 `normal()`、`multiple(Double)`（经 `@geom.sanitize_non_negative`）、`px(Double)`（经 `@geom.sanitize_non_negative`）及严格构造 `try_multiple(Double) -> Self?`、`try_px(Double) -> Self?`（拒绝非有限或负值）。
  - `FontWeight` 为 `#valtype` + `#derive(Eq, Hash, Debug)` 的 `pub struct`（`priv value : Int32`，夹紧至 `1..=1000`），提供 `normal()`（`400`）、`bold()`（`700`）、`new(Int32)`、`try_new(Int32) -> Self?`、`value(Self) -> Int32`。
  - `FontStyle` 为 `#derive(Eq, Hash, Debug)` 的 `pub(all) enum { Normal; Italic }`；`TextWrap` 为 `#derive(Eq, Hash, Debug)` 的 `pub(all) enum { Wrap; NoWrap; BreakWord }`（默认 `Wrap`）。
  - `TextStyle` 为 `#derive(Eq, Hash, Debug)` 的 `pub struct`（全部 `priv` 字段 + `pub` getter + 函数式修改器 `with_*`）：`font_family : String`（默认 `"system"`）、`font_size : Double`（默认 `16.0`，`with_font_size` 经 `@geom.sanitize_non_negative`，另提供 `try_with_font_size`）、`line_height : LineHeight`（默认 `Normal`）、`font_weight : FontWeight`（默认 `400`）、`font_style : FontStyle`（默认 `Normal`，另提供 `is_italic()` 与 `with_italic(Bool)` 便捷修改器）、`wrap : TextWrap`（默认 `Wrap`）、`max_lines : Int32?`（默认 `None`，`<= 0` 归一化为 `None`）。
  - `TextMeasureResult` 为 `#derive(Eq, Hash, Debug)` 的 `pub struct`（`priv` 字段 + 净化构造 `new` + `empty()` + `pub` getter）：`size : @geom.Size`、`first_baseline : Double`（`@geom.sanitize_non_negative`）、`last_baseline : Double`（`@geom.sanitize_non_negative`）、`line_count : Int32`（`< 0` 夹紧为 `0`）、`shaped_text_id : @geom.ShapedTextId`。
  - 理由：与 `src/geom` 和 `src/style` 的 `priv` 字段 + 边界净化风格完全一致，从类型系统层面彻底杜绝 `NaN`/`±Inf`/`-0.0` 污染 `Eq + Hash` 导致 `@delta` 相等性短路失效或 `Map` 桶失配。
  - 证据：`src/geom/pkg.generated.mbti`、`src/style/pkg.generated.mbti`、`docs/l2-architecture-and-seam-contract.md` 第 2.2 节。
  - 被否方案：暴露裸 `pub(all) struct` 含裸 `Double` 字段——调用方可绕过净化塞入 `NaN` 破坏 `Eq` 自反性。
  - 若错返工：影响 `src/tree` 中 `TextStyle` 比较短路及缓存键一致性。

- **D-03（`TextMeasurer`、`TextLayoutQuery` 与 `&Trait` 特征对象约定）**：
  - `pub(open) trait TextMeasurer`：
    - `fn measure(Self, String, TextStyle, @style.AvailableSpace, @style.AvailableSpace) -> TextMeasureResult`
    - `fn release(Self, @geom.ShapedTextId) -> Unit`
  - `pub(open) trait TextLayoutQuery`：
    - `fn caret_rect(Self, @geom.ShapedTextId, Int32) -> @geom.Rect?`
    - `fn selection_rects(Self, @geom.ShapedTextId, Int32, Int32) -> Array[@geom.Rect]`
    - `fn hit_test_point(Self, @geom.ShapedTextId, @geom.Point) -> TextHitResult?`
  - `TextAffinity` 为 `#derive(Eq, Hash, Debug)` 的 `pub(all) enum { Leading; Trailing }`；`TextHitResult` 为 `#derive(Eq, Hash, Debug)` 的 `pub struct`（`priv` 字段 + `new` + getter：`utf16_offset : Int32`（夹紧 `>= 0`）、`affinity : TextAffinity`、`line_index : Int32`（夹紧 `>= 0`））。
  - `MeasureCache::measure` 与 `MeasureCache::release_retired` 接收特征对象 `&TextMeasurer`（与 `.deps/delta` 中 `&Clock`、`&Scheduler` 一致），使下游 `Q-04` `LayoutTree` 可直接持有 `&@text.TextMeasurer` 而无需整棵树泛型化。
  - 理由：已通过实证确认 MoonBit 1.0 `pub(open) trait` 的 `fn` 语法与 `&Trait` 自动协变在三后端零警告通过。
  - 证据：`.deps/delta/src/time/pkg.generated.mbti`、`.deps/delta/src/core/pkg.generated.mbti`、`docs/layout-text-and-cache/evidence/d0/moonbit-utf16-trait-exp.txt`。
  - 被否方案：仅在 `MeasureCache` 使用泛型 `[M : TextMeasurer]`——若下游 `LayoutTree` 存 `&@text.TextMeasurer` 特征对象，调用泛型边界可能受限或迫使 `LayoutTree` 与 `ChildSolver` 传染泛型参数。
  - 若错返工：涉及 `Q-04` `src/tree` 所有持有测绘器的接口签名改动。

- **D-04（`MeasureCache` 槽位布局与 W3C/Yoga 宽/高包含复用规则）**：
  - 单文本节点 `MeasureCache` 持有当前缓存键 `(last_text : String?, last_style : TextStyle?)`、专用槽 `min_content : CachedMeasure?`、专用槽 `max_content : CachedMeasure?`、以及有界 LRU 列表 `definite_slots : Array[CachedMeasure]`（默认容量 `8`，构造器支持 `max_definite_slots? : Int32 = 8`，非法 `<= 0` 夹紧为 `1`）。
  - 当 `measure(measurer, text, style, avail_w, avail_h)` 被调用时，若 `(text, style)` 与已缓存内容不同，先调用内部 `invalidate_slots()`（清空缓存槽位并递减槽位引用计数，保留 `adopted_shaped_text_id`）再更新当前 `(text, style)`。
  - **非对称单向容差与 `D-06` 口径耦合**：定义 `DBL_EPSILON = 2.220446049250313e-16` 与 `cache_tol(a, b) = max(1.0e-7, 16.0 * DBL_EPSILON * max(|a|, |b|, 1.0))`（与 `D-06` 折行容差 `wrap_tol(limit) = max(1.0e-6, 64.0 * DBL_EPSILON * max(|limit|, 1.0))` 严格满足全量程 `cache_tol(a, b) <= wrap_tol(b)`；在 `100..1.0e7` 量级 `cache_tol == 1.0e-7`、在 `1.0e8` 量级 `cache_tol ≈ 3.55e-7`，全量程稳定拒绝任意 `>= 0.001 px` 真实收窄）。
  - **宽度兼容规则**（给定缓存项 `E = (E.req_w, E.req_h, E.res)`，实际宽度 `w_actual = E.res.size().width()`）：
    - `E.req_w == MaxContent`：命中 `MaxContent`；命中任意 `Definite(w_req)` 当且仅当 `w_actual <= w_req + cache_tol(w_actual, w_req)`（因 `cache_tol <= wrap_tol`，凡命中该条件的 `w_req` 在未缓存 `D-06` 下同样必不软折行）；**不命中** `MinContent`。
    - `E.req_w == MinContent`：**仅**命中 `MinContent`（反例已证：`0 < w_req <= w_min` 时短词可合并成更少行，严禁误命中 `Definite`）。
    - `E.req_w == Definite(w_prev)`：命中 `Definite(w_req)` 当且仅当 **`w_req == w_prev`（严格相等，保障宽度溢出与临界带重复查询稳定命中）** 或 **（`w_req <= w_prev` 且 `w_actual <= w_req + cache_tol(w_actual, w_req)`）**（严格上界禁止任何大于 `w_prev` 的上浮松弛；因无上浮松弛，永不跨越折行跳变点误合并/误复用；因 `cache_tol <= wrap_tol`，任意命中结果与未缓存 `D-06` 在 `0..1.0e8` 全量程含临界抖动严格等价）。
  - **高度兼容规则**（实际高度 `h_actual = E.res.size().height()`）：
    - `E.req_h == MaxContent`：命中 `MaxContent`；命中 `Definite(h_req)` 当且仅当 `h_actual <= h_req + cache_tol(h_actual, h_req)`；不命中 `MinContent`。
    - `E.req_h == MinContent`：仅命中 `MinContent`。
    - `E.req_h == Definite(h_prev)`：命中 `Definite(h_req)` 当且仅当 **`h_req == h_prev`（严格相等，保障不截断高度溢出重复查询稳定命中）** 或 **（`h_req <= h_prev` 且 `h_actual <= h_req + cache_tol(h_actual, h_req)`）**（严格上界禁止上浮松弛）。
  - 命中查找顺序：对 `MinContent` 查 `min_content`；对 `MaxContent` 查 `max_content`；对 `Definite(w_req)` 先查 `max_content`（若命中直接返回），再从最近到最旧查 `definite_slots`（命中时将该槽移至 LRU 最新端）。未命中时调用 `measurer.measure(...)`，写入对应槽位时按 `D-05` **先增新引用再减旧引用**（`definite_slots` 满时淘汰最旧槽并释放其引用计数）。
  - 理由：可复核脚本 `verify_d2_invariants.mjs` 已在 `100..1.0e8` 量级、`w_max`/`w_crit` 边界抖动（132 组）、`1.1e7` 大坐标（72 组）、常规区间（118 组）、3 组反例及 4 组溢出/临界带 8 次重复查询（各 `measure_calls == 1`、`lru_slots == 1`）上全数验证 `0` 偏差与 `0` 误命中。
  - 证据：`docs/layout-text-and-cache/evidence/d2/verify_d2_invariants.mjs`、`docs/layout-text-and-cache/evidence/d2/d2-reverify.txt`。
  - 被否方案：对 `w_prev` 施加对称上浮容差或使用大于 `wrap_tol` 的 `CACHE_EPS = 1e-5`（`B-02` 复现高度分歧）；删除 `w_req == w_prev` / `h_req == h_prev` 严格相等分支（`B-03` 复现溢出与临界带 8 次重复查询全部未命中并挤满 LRU 槽位）；仅按精确键哈希缓存（无法满足多趟 Flexbox/Grid 宽度包含复用）；或允许 `MinContent` 命中 `Definite(<= w_min)`（反例 1 证伪）。
  - 若错返工：影响 `Q-05`/`Q-06` 文本在 Flex/Grid 中的正确折行高度与测量次数。

- **D-05（`ShapedTextId` 确定性引用计数与严格互斥去重退役账本）**：
  - `MeasureCache` 内部维护 `ref_counts : Map[@geom.ShapedTextId, Int32]`、`adopted : @geom.ShapedTextId`（初始 `none()`）、待退役去重集合 `pending_set : Map[@geom.ShapedTextId, Unit]` 与保序队列 `pending_order : Array[@geom.ShapedTextId]`；所有内部 `retain(id)` / `dec_ref(id)` 对 `id.is_none()` 直接空操作（`none()` 永不计入引用计数亦永不入待退役集合）。
  - **严格互斥与去重结构不变量**：任意时刻 `keys(ref_counts) ∩ keys(pending_set) == ∅`，且 `ref_counts[id]` 严格等于 `id` 在（`min_content`、`max_content`、`definite_slots` 各槽位中出现次数）+（`if adopted == id { 1 } else { 0 }`）之和。由唯一写口强制维护：
    - `retain(id)`：若 `!id.is_none()`，**先** `pending_set.remove(id)`（立即撤销任何尚未排空的待退役登记，恢复严格互斥），再将 `ref_counts[id]` 加 `1`。
    - `dec_ref(id)`：若 `!id.is_none()`，当 `ref_counts[id]` 从 `1` 降至 `0` 时，从 `ref_counts` 移除 `id`，且仅当 `!pending_set.contains(id)` 时写入 `pending_set[id] = ()` 并推入 `pending_order`（单 ID 永不重复排空）；否则计数减 `1`。
    - **所有槽位覆写与帧切换一律「先 `retain(new_id)` 再 `dec_ref(old_id)`」**（涵盖 `min_content`、`max_content`、`definite_slots` 覆写/淘汰及 `adopt`），从结构上消除 `old_id == new_id` 瞬态归零误入退役队列。
  - **核心生命周期接口**：
    - `adopt(self, id : @geom.ShapedTextId) -> Unit`：若 `id == self.adopted` 直接返回；否则先 `retain(id)`（若 `id` 刚被槽位淘汰尚在 `pending_set` 中则同步撤销退役！）再 `dec_ref(old_adopted)` 并更新 `self.adopted = id`。
    - `invalidate(self) -> Unit`：清空 `min_content`、`max_content`、`definite_slots` 及 `(last_text, last_style)` 并递减对应槽位引用计数，**绝不释放 `self.adopted`**。
    - `clear_all(self) -> Unit`：执行 `invalidate()` 并执行 `adopt(ShapedTextId::none())`，使所有残留活跃 `ShapedTextId` 计数归零进入 `pending_set`。
    - `drain_retired(self) -> Array[@geom.ShapedTextId]` / `drain_retired_into(self, out : Array[@geom.ShapedTextId]) -> Unit` / `release_retired(self, measurer : &TextMeasurer) -> Int32`：遍历 `pending_order`，仅对仍在 `pending_set` 中的 `id` 执行 `pending_set.remove(id)` 并输出/回调 `measurer.release(id)`，随后清空 `pending_order`（若长期反复 `retain`/`dec_ref` 而不排空，当 `pending_order.length() > pending_set.length() * 2 + 16` 时自动压缩以保内存有界）。
    - 诊断视图（直接支撑 `Q-04` `RetainedDiagnostics`）：`cached_entry_count()`、`live_shaped_count()`、`pending_retirement_count()`（严格返回 `pending_set.length()`）、`adopted_shaped_text_id()`、`cache_hits()`、`cache_misses()`。
  - 理由：已通过 `verify_d1_invariants.mjs` Part 2 在 `B-01` 精确复现路径（`evict -> adopt(evicted_id) -> release_retired -> clear_all -> release_retired`、同 ID 槽位覆写及未排空前 `dec_ref -> retain -> dec_ref` 去重）验证零早释、零重复释放与零泄漏，且 `MeasureCache` 不持有 `&TextMeasurer` 引用，零 Perceus 强引用环。
  - 证据：`docs/layout-text-and-cache/evidence/d1/verify_d1_invariants.mjs`、`docs/layout-text-and-cache/evidence/d1/d1-reverify.txt`、`docs/l2-architecture-and-seam-contract.md` 第 3.3 节与第 3.5 节。
  - 被否方案：仅用无去重 `Array` 维护 `pending_retirements` 且 `retain` 不撤销待退役登记（已在 d0 评审 `B-01` 复现早释与重复释放）；或在槽位淘汰时直接调用 `measurer.release(id)`（无法在不知道 `adopted` 帧的情况下防止早释）。
  - 若错返工：会在 `Q-04`/`Q-07` 触发原生字体段落悬空句柄崩溃或泄漏门禁失败。

- **D-06（`VirtualTextMeasurer` 确定性度量、折行与 UTF-16 代理对安全语义）**：
  - 字符与行高采用精确二进制浮点（避免跨平台小数尾数漂移）：
    - ASCII 窄字符（`cp < 0x80`，除 `\r`/`\n`）：宽 `font_size * 0.5`；
    - CJK 全角字符（含常用 CJK 统一表意/扩展/标点/假名/谚文/全角区段：`0x1100..=0x115F`, `0x2E80..=0xA4CF`, `0xAC00..=0xD7AF`, `0xF900..=0xFAFF`, `0xFE10..=0xFE6F`, `0xFF00..=0xFF60`, `0xFFE0..=0xFFE6`）与所有非 BMP 字符（`cp >= 0x10000`，即全部 UTF-16 代理对 Emoji）：宽 `font_size * 1.0`；
    - 其余 BMP 非 ASCII 字符：宽 `font_size * 0.5`（确定性、无平台依赖）。
    - 行高：`LineHeight::Normal` -> `font_size * 1.25`；`Multiple(m)` -> `font_size * m`；`Px(p)` -> `p`。
    - 行内基线偏移：`ascent = font_size * 0.75 + max(0.0, (line_height - font_size) * 0.5)`（`font_size = 16.0, Normal` 时 `line_height = 20.0, ascent = 14.0`）。
  - **UTF-16 扫描与代理对保护**：直接按 `text.length()` 与 `text.at(i)` 扫描 `UInt16` 代码单元；当 `0xD800 <= hi <= 0xDBFF` 且 `i + 1 < len` 且 `0xDC00 <= lo <= 0xDFFF` 时，合并为一个不可拆分的 `VirtualCluster`（`utf16_start = i, utf16_end = i + 2`）；`\r\n` 合并为一个硬换行单元（`utf16_end = i + 2`），单 `\n` 为 `1` 单元；孤立代理项按单单元安全处理不 panic。
  - **折行规则**：先按硬换行 `\n`/`\r\n` 切分为段落；`MaxContent` 或 `TextWrap::NoWrap` 不软折行；`MinContent`（非 `NoWrap`）按最小不可分单元（ASCII 连续非空白词、单个 CJK 字符、单个非 BMP 代理对、或 `BreakWord` 下单个 cluster）逐一换行；`Definite(max_w)`（非 `NoWrap`）贪心装箱，行宽判定使用与 `D-04` 耦合的容差 `wrap_tol(max_w) = max(1.0e-6, 64.0 * DBL_EPSILON * max(|max_w|, 1.0))`（保证 `cache_tol <= wrap_tol`，消除边界抖动下缓存与未缓存高度分歧），行首单个超宽词在 `Wrap`/`BreakWord` 下按 cluster 紧急断行且每行至少放入 1 个完整 cluster（保证单调前进且绝不切裂代理对）；最后应用 `max_lines` 截断。
  - **空串与行计数**：空串 `""` 测得 `size = (0.0, 0.0)`、`line_count = 0`、`first_baseline = 0.0`、`last_baseline = 0.0`（同时保留有效已分配 `ShapedTextId`，其 `caret_rect(id, 0)` 返回 `Some(Rect(0.0, 0.0, 1.0, line_height))`，`hit_test_point` 返回 `Some(TextHitResult(0, Leading, 0))`，`selection_rects` 返回 `[]`）；非空串（含 `"\n"` 产生 2 行）按实际行数计算 `size.width = max(line.width)`、`size.height = line_count * line_height`、`first_baseline = ascent`、`last_baseline = (line_count - 1) * line_height + ascent`。
  - **`TextLayoutQuery` UTF-16 不切裂不变量**：
    - 未知、`none()` 或已释放的 `ShapedTextId`：`caret_rect` 与 `hit_test_point` 返回 `None`，`selection_rects` 返回 `[]`。
    - `caret_rect(id, utf16_offset)`：将偏移夹紧到 `[0, utf16_len]`，若落入代理对（或 `\r\n`）内部（`cluster.utf16_start < off < cluster.utf16_end`），吸附至 `cluster.utf16_start`；返回宽 `1.0` 逻辑像素（保证 `Rect::is_empty() == false` 可直接作为 IME 候选框锚点）、高 `line_height` 的 `@geom.Rect`。
    - `selection_rects(id, start_utf16, end_utf16)`：夹紧至 `[0, utf16_len]`；若 `start == end` 返回 `[]`；若 `start > end` 自动交换支持反向拖拽；若 `start` 落在代理对内部向下吸附到 `utf16_start`，若 `end` 落在代理对内部向上扩展到 `utf16_end`（绝不半选代理对）；按触及的行每行输出一个非空 `@geom.Rect`（空换行行可视需要输出最小换行高亮或按行覆盖范围严格保证跨多行返回多矩形）。
    - `hit_test_point(id, local_point)`：按 `y` 定位行（越界夹紧首/末行），按 `x` 定位 cluster；落入 cluster `[c.x, c.x + c.width]` 左半返回 `(c.utf16_start, Leading, line_index)`，右半返回 `(c.utf16_end, Trailing, line_index)`——因此返回偏移永远落在合法 UTF-16 簇边界，绝不落入代理对中间。
  - 理由：100% 确定性、纯二进制浮点、无 OS 字体依赖、天然满足 `native`/`js`/`wasm-gc` 同构一致。
  - 证据：`docs/layout-text-and-cache/evidence/d0/moonbit-utf16-trait-exp.txt`、`docs/l2-architecture-and-seam-contract.md` 第 2.4 节。
  - 被否方案：按 `String::iter()`（Unicode `Char` 索引）计算偏移——会混淆码点偏移与 UTF-16 代码单元偏移，直接违反 `REQ-03`/`REQ-06`。
  - 若错返工：破坏桌面 IME 候选框与选区渲染契约。

- **D-07（`VirtualTextMeasurer` 诊断计数器与非法释放检测器）**：
  - 内部使用单调递增 `next_id : UInt64`（从 `1UL` 起永不复用已释放 ID）、存活表 `active : Map[@geom.ShapedTextId, ShapedRecord]` 与已释放集合 `released : Map[@geom.ShapedTextId, Unit]`。
  - 提供方法：`measure_calls() -> Int32`、`release_calls() -> Int32`（成功释放次数）、`active_shaped_count() -> Int32`、`is_active(@geom.ShapedTextId) -> Bool`、`invalid_release_calls() -> Int32`、`double_release_calls() -> Int32`、`unknown_release_calls() -> Int32`、`none_release_calls() -> Int32`。
  - 构造器 `VirtualTextMeasurer::new(strict_abort? : Bool = false)`：默认记录所有非法释放（重复释放已释放 ID、释放未知 ID、释放 `ShapedTextId::none()`）并递增对应计数器，同时提供强类型错误 `pub suberror TextMeasurerError { DoubleRelease(@geom.ShapedTextId); UnknownShapedTextId(@geom.ShapedTextId); NoneShapedTextId; LeakedShapedTexts(Int32); InvalidReleases(Int32) }` 与 `assert_no_invalid_releases(Self) -> Unit raise TextMeasurerError`、`assert_clean(Self) -> Unit raise TextMeasurerError`；若 `strict_abort=true` 则在非法 `release` 当场 `abort(...)`。
  - 理由：兼顾“单测可安全验证非法释放检测器对负例的精确拦截（不炸进程）”与“显式 `assert_clean()` 报错及可选当场 `abort`”。
  - 证据：`docs/layout/layout.md` Q-02 第 3 点与验收约束。
  - 被否方案：所有非法释放无条件 `abort`——导致负例单测难以在三后端统一用普通 `test` 断言捕获。
  - 若错返工：仅影响测试辅助接口。

- **D-08（隔离 worktree 合入 `main` 与干净克隆验收协议）**：
  - 最后一个里程碑 `M-03` 覆盖 `git fetch origin && git merge --no-edit origin/main`（禁用 rebase）、本地 `bash scripts/ci.sh` 全绿、推送 `origin layout-text-and-cache`、`gh pr create --base main --head layout-text-and-cache --fill`、`gh pr merge layout-text-and-cache --merge`。
  - 合并后路径隔离核验统一使用 `<merge_commit>^1..<merge_commit>`（及基线到合并提交区间）确认仅含 `src/text/` 与 `docs/layout-text-and-cache/`，避免已合并分支上 `origin/main...HEAD` 为空的问题（吸取 `Q-01` 复盘建议）。
  - 验收者在临时干净克隆的 `origin/main` 上设置 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta` 独立运行 `bash scripts/ci.sh`。
  - 证据：任务特定说明、`docs/layout-geom-and-style/retro.md` 改进建议第 2 条。

## 4. 风险清单

| 编号 | 状态 | 不确定的量 | 依赖它的决定 | 消除方式与分支 |
|---|---|---|---|---|
| **R-01** | **已退休**（d2 重验通过） | `MeasureCache` 宽/高包含复用规则在多行贪心折行、`max_lines`、`MinContent`、紧高度、`w_max`/`w_crit` 临界抖动、`1.0e7` 大坐标量级及宽/高溢出与临界带重复查询下是否存在误命中、分歧或 LRU 槽位挤占 | `D-04`、`D-06` | 已在 d2 运行可复核脚本 `docs/layout-text-and-cache/evidence/d2/verify_d2_invariants.mjs`（输出：`docs/layout-text-and-cache/evidence/d2/d2-reverify.txt`）：验证 `100..1.0e8` 全量程 `cache_tol <= wrap_tol` 且稳定拒绝 `>= 0.001 px` 收窄；`w_max`/`w_crit` 边界抖动 `132` 组、`1.1e7` 大坐标 `72` 组、常规区间 `118` 组全数 `0` 偏差，3 组关键反例全部精确未命中；4 类溢出/临界带（超宽 Emoji、`NoWrap`、不截断多行高、`[w_max-wrap_tol, w_max-cache_tol]` 临界带）各连续 8 次重复查询均保持 `measure_calls == 1`、`lru_slots == 1` 且严格拒绝上浮放宽。若未来发现非贪心宿主测量器需关闭宽包含，可通过配置开关降级，但首期标准贪心契约成立。 |
| **R-02** | **已退休**（d0） | MoonBit 1.0 `String::at`/`length` 对 UTF-16 代理对在 `native`/`js`/`wasm-gc` 三后端的表现及 `pub(open) trait` + `&Trait` 特征对象编译兼容性 | `D-03`、`D-06` | 已在 d0 运行独立三后端探针（证据：`docs/layout-text-and-cache/evidence/d0/moonbit-utf16-trait-exp.txt`）：`"A中😀"` 在三后端均返回 `length == 4`、`at(2) == 0xD83D`、`at(3) == 0xDE00`、`cp == 0x1F600`，`&MeasurerProbe` 三后端 `--deny-warn` 零警告通过。 |
| **R-03** | **已退休**（Cycle 2 验收通过） | `MeasureCache` 中 `ShapedTextId` 引用计数与待退役集合在复杂交错操作（LRU 淘汰命中当前采纳帧、同帧内淘汰或 `invalidate` 后再 `adopt(evicted_id)`、同 ID 槽位覆写、未排空前 `dec_ref -> retain -> dec_ref` 去重、宿主对不同查询返回同一 ID、重复 `adopt` 同一 ID、`adopt(none())` 与 `clear_all()`）下是否存在早释、泄漏或重复释放 | `D-05` | 已在 `M-02` 真实 MoonBit 实现上完成确定性交错矩阵（含 `B-01` 淘汰/`invalidate` 后再 `adopt` 复现）、300 步黑盒 + 260 步白盒伪随机交错状态机及 Cycle 2 独立干净克隆 500 步 `strict_abort=true` 压测（证据：`docs/layout-text-and-cache/evidence/cycle-2/acceptance-verify.txt`），全程零早释、零重复释放、零泄漏且终态 `active_shaped_count() == 0`、`assert_clean()` 通过。 |
| **R-04** | **已退休**（Cycle 3 验收通过） | 与并行运行的 `Q-03`（`src/wire/`）先后合入 `main` 时可能产生的并发合入与 `.mbti`/路径隔离冲突 | `D-01`、`D-08` | 已在 `M-03` 通过普通合并 `0890c5570faa9195033a80ebfe79851c49292182` 零源码与零 `.mbti` 冲突纳入并发合入的 `Q-03`（`src/wire/`），PR #3 已 `MERGED` 至 `main`（`217049471f9f76dc9043e6ad69951c9fb09c180e`），Cycle 3 验收者在 `origin/main` 独立干净克隆运行 `bash scripts/ci.sh` 三后端 `54/54` 全绿、0 警告、0 越界文件、`.deps/delta` 零改动（证据：`docs/layout-text-and-cache/evidence/cycle-3/acceptance-verify.txt`）。 |

## 5. 验收契约

### C-01（核心目标 1：同步文本测量与 UTF-16 几何查询契约完备且无 `NaN` 污染）

- **类型**：A 类可执行契约。
- **人口的权威来源**：`src/text/` 全部公开类型与 Trait（权威源为 `src/text/pkg.generated.mbti` 与 `src/text/moon.pkg`）及 `src/text/*_test.mbt` / `*_wbtest.mbt` 全量测试。
- **信任基**：MoonBit 1.0 编译器（`moon 0.1.20261207`）、仓库既有门禁 `bash scripts/ci.sh`（涵盖 `moon fmt --check`、`moon info` 零漂移校验、三后端 `moon check --deny-warn` 与 `moon test`、`.deps/delta` 零改动校验）与上游只读 `src/geom`、`src/style`。
- **未知即失败**：任何非预期编译警告、未跟踪或漂移 `.mbti`、含 `NaN` 导致 `x != x`、非 `src/geom`/`src/style` 依赖或 `extern "` 声明均直接判定失败。
- **残余容忍**：`Eq` 结构 `NaN` 污染 `0`；非归属路径修改 `0`；三后端编译警告与测试失败 `0`（抄录自 Task 价值判断）。
- **资格化方式**：正向对照验证全部公开类型/Trait 构造、净化、`Eq + Hash`、外部自定义实现 `&TextMeasurer` / `&TextLayoutQuery` 通过；负向对照验证 `try_*` 对 `NaN`/`±Inf`/负值/非法 `FontWeight` 返回 `None`，且 `src/text/moon.pkg` 依赖与 `extern "` 检查能拒绝越界声明。
- **一次真实切片上的运行**：
  - 切片 1：基线 `bash scripts/ci.sh`（证据：`docs/layout-text-and-cache/evidence/d0/baseline-ci.txt`）——三后端各 25 项既有测试：`25` 通过、`0` 失败、`0` 未知，全量门禁墙钟 `2.8` 秒（单测试平均 `< 0.04` 秒）。
  - 切片 2：d0 MoonBit 三后端 `&Trait` + UTF-16 探针（证据：`docs/layout-text-and-cache/evidence/d0/moonbit-utf16-trait-exp.txt`）——3 个后端目标：`3` 通过、`0` 失败、`0` 未知，单目标编译+运行中位墙钟 `< 1.0` 秒。
- **验收命令**：
  ```bash
  bash scripts/ci.sh
  ! grep -rn 'extern "' src/text
  ```

### C-02（核心目标 2：多槽位 `MeasureCache` 精确宽度包含复用与 `ShapedTextId` 零早释/零泄漏退役）

- **类型**：A 类可执行契约。
- **人口的权威来源**：`src/text/` 中 `MeasureCache` 全部公开方法（`src/text/pkg.generated.mbti`）与多趟探测 / 负对照 / 生命周期交错状态机测试集。
- **信任基**：`VirtualTextMeasurer` 精确调用/释放/存活计数器与非法释放检测器（由 `C-03` 独立验证）+ `bash scripts/ci.sh` 三后端运行器。
- **未知即失败**：任意预期缓存命中产生冗余 `measure_calls()`、任意预期未命中发生误复用、任意活跃采纳帧 `is_active(adopted) == false`、终态 `active_shaped_count() != 0` 或 `invalid_release_calls() != 0` 均判定失败。
- **残余容忍**：`ShapedTextId` 泄漏、早释、重复释放容忍均为 `0`（抄录自 Task 价值判断）。
- **资格化方式**：正向对照（Flexbox/Grid 多趟探测序列 `MaxContent -> MinContent -> Definite` 多次微调与容差微抖动断言 `measure_calls()` 严格不增；完整生命周期闭环断言 `assert_clean()` 通过）；负向对照（`MinContent -> Definite`、`Definite(w_req > w_prev)`、`Definite(w_req < w_actual)`、`Definite(h_req < h_actual)` 断言 `measure_calls()` 严格递增；主动构造重复释放/未知释放验证 `assert_no_invalid_releases()` 报错失败）。
- **一次真实切片上的运行**：d2 可复核宽/高包含、溢出精确重复与互斥退役账本验证脚本（脚本：`docs/layout-text-and-cache/evidence/d2/verify_d2_invariants.mjs`，输出：`docs/layout-text-and-cache/evidence/d2/d2-reverify.txt`）——样本量 `325` 组宽/高包含核对（含 `132` 组 `w_max`/`w_crit` 边界抖动、`72` 组 `1.1e7` 大坐标、`118` 组常规区间与 `3` 组反例）+ `6` 个量级（`100..1.0e8`）容差检验 + `4` 类溢出/临界带 8 次重复查询及 `3` 组零上浮放宽检验 + `3` 组 `B-01` 退役互斥/去重场景：`全部通过`、`0` 失败、`0` 未知；总执行耗时 `< 0.1` 秒（单样本 `< 1 ms`）。
- **验收命令**：
  ```bash
  bash scripts/ci.sh
  ```

### C-03（核心目标 3：100% 纯内存确定性 `VirtualTextMeasurer` 与全量三后端合入 `main`）

- **类型**：A 类可执行契约。
- **人口的权威来源**：`VirtualTextMeasurer`（实现 `TextMeasurer` 与 `TextLayoutQuery`）在 ASCII / CJK / 显式 `\n` / `\r\n` / UTF-16 代理对（Emoji）矩阵下的全部行为，以及 PR 合入后 `origin/main` 干净克隆的全仓库包列表。
- **信任基**：MoonBit 1.0 三后端测试执行环境、`git` 与 `gh` CLI、`bash scripts/ci.sh`（含 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）。
- **未知即失败**：任意测试在任一后端失败或报警告、任意 Emoji 代理对在折行/光标/选区/命中中返回或切裂于代理对内部偏移、PR 未 `MERGED` 或合并提交触及 `src/text/` 与 `docs/layout-text-and-cache/` 之外路径，均判定失败。
- **残余容忍**：UTF-16 代理对切裂容忍为 `0`；非归属路径修改容忍为 `0`；三后端编译警告与测试失败容忍为 `0`（抄录自 Task 价值判断）。
- **资格化方式**：正向对照验证 ASCII/CJK/Emoji 混合折行、多行选区拆分、左右半区点击命中与 `assert_clean()` 全绿；负向对照验证故意传入代理对内部偏移 `hi + 1` 时 `caret_rect` 吸附至合法簇起点、`selection_rects` 向外完整包裹代理对（返回矩形对应整簇宽度）、已释放 ID 查询返回 `None`/`[]` 且重复释放触发 `TextMeasurerError`。
- **一次真实切片上的运行**：d0 基线全仓 CI 与 UTF-16 三后端探针（证据：`docs/layout-text-and-cache/evidence/d0/baseline-ci.txt`、`docs/layout-text-and-cache/evidence/d0/moonbit-utf16-trait-exp.txt`）——三后端全绿，`bash scripts/ci.sh` 单次全量门禁实测墙钟 `2.8` 秒。
- **验收命令**：
  ```bash
  # 本地分支验收
  bash scripts/ci.sh
  # M-03 合入后在 origin/main 临时干净克隆验收
  export DELTA_DIR="/Users/draco/Work/fluxionlab/delta"
  bash scripts/ci.sh
  ```

## 6. 圈计划

当前初始进度量：`remaining-milestones(down): 3`（待完成里程碑数，随 `M-01`、`M-02`、`M-03` 依次验收通过递减至 `0`）。

| 里程碑 | 状态 | 覆盖要求 | 前置 | 退休风险 | 预计圈数 |
|---|---|---|---|---|---|
| **M-01（竖切片：文本测量/查询契约 + `VirtualTextMeasurer` 与 UTF-16 代理对安全）** | 已完成 | REQ-01, REQ-02, REQ-03, REQ-06, REQ-07 | 无 | 无（R-01/R-02 已于 d0 退休） | 1–2 圈（标称 1 圈） |
| **M-02（`MeasureCache` 多槽位宽/高包含复用 + `ShapedTextId` 确定性退役账本）** | 已完成 | REQ-01, REQ-04, REQ-05, REQ-07 | M-01 | R-03 | 1–2 圈（标称 1 圈） |
| **M-03（合并最新 `origin/main`、PR 合入 `main` 与干净克隆独立终验）** | 已完成 | REQ-01, REQ-08 | M-02 | R-04 | 1 圈 |

### M-01 详细定义

- **可观察结果**：`src/text/` 独立子包建成且仅依赖 `src/geom` 与 `src/style`；完整实现 `TextStyle`（含 `LineHeight`/`FontWeight`/`FontStyle`/`TextWrap`）、`TextMeasureResult`、`pub(open) trait TextMeasurer`、`pub(open) trait TextLayoutQuery`（含 `TextAffinity`/`TextHitResult`）与 100% 纯内存确定性 `VirtualTextMeasurer`（含 ASCII/CJK/`\n`/`\r\n`/UTF-16 Emoji 代理对折行、光标、跨行选区、命中反查、诊断计数器与非法释放检测器），`bash scripts/update-mbti.sh` 同步 `.mbti` 且 `bash scripts/ci.sh` 三后端零警告全绿。
- **验收命令**：`bash scripts/ci.sh` + 隔离边界与零 `extern` 静态检查。
- **量反映不了的完成条件**：
  1. `src/text/moon.pkg` 仅导入 `"fluxionlab/layout/geom"` 与 `"fluxionlab/layout/style"`；未修改 `src/text/` 与 `docs/layout-text-and-cache/` 之外的任何文件；
  2. 测试覆盖 `NaN`/`±Inf`/`-0.0`/负值净化后 `TextStyle`/`TextMeasureResult` 的 `Eq` 自反性与 `Hash` 一致性，及 `try_*` 负对照；
  3. 测试覆盖外部自定义实现 `&TextMeasurer` / `&TextLayoutQuery` 特征对象调用；
  4. 测试覆盖 ASCII、CJK、显式 `\n`/`\r\n`、`Definite`/`MinContent`/`MaxContent`、`TextWrap`、`max_lines`、空串 `""` 及多组 UTF-16 Emoji 代理对在极窄宽度折行、`caret_rect`（含传入代理对内部偏移 `hi+1` 吸附）、跨多行 `selection_rects`（含反向与内部偏移外扩）及 `hit_test_point`（左右半区与多行）均零切裂；
  5. 测试覆盖 `VirtualTextMeasurer` 的 `measure_calls()`、`release_calls()`、`active_shaped_count()` 与非法释放（重复释放、未知 ID、`none()` 释放）负对照检测及 `assert_no_invalid_releases()`/`assert_clean()` 报错。
- **初始步划分**：1 步（`M-01 Step 1`：搭建 `src/text/` 契约、实现 `VirtualTextMeasurer`、同步 `.mbti`、编写全维度测试并运行 `bash scripts/ci.sh`，按 Q-01 实测工作者 ~4–5 分钟可在单步完成并提交检查点）。

### M-02 详细定义

- **可观察结果**：在 `src/text/` 实现 `MeasureCache`（`MinContent` / `MaxContent` / 有界 LRU `Definite` 多槽位约束缓存、精确宽/高包含复用与浮点容差、基于引用计数的 `ShapedTextId` 存活槽位与当前采纳帧 `adopted` 生命周期追踪、待退役队列及 `invalidate`/`clear_all`/`adopt`/`drain_retired`/`drain_retired_into`/`release_retired` 与诊断查询），退休 `R-03`，更新 `.mbti` 并通过 `bash scripts/ci.sh` 三后端全绿。
- **验收命令**：`bash scripts/ci.sh` + 隔离边界与零 `extern` 静态检查。
- **量反映不了的完成条件**：
  1. 多趟 Flexbox/Grid 典型探测序列（`MaxContent` -> `MinContent` -> 宽 `Definite` -> 窄折行 `Definite` -> 区间内多次 `Definite` 微调 -> 兼容高度 `Definite` -> `cache_tol` 内浮点微抖动 `1e-7` 且结果与冷测量 `VirtualTextMeasurer` 严格一致），以及 **4 类溢出/临界带重复查询切片（窄容器超宽 Emoji、`TextWrap::NoWrap` 溢出宽、不截断多行溢出高、`[w_max - wrap_tol, w_max - cache_tol]` 临界带各重复 8 次，断言 `measure_calls == 1` 且 `cached_entry_count()` 不重复增长）**，验证精确命中无冗余 `measure_calls()`；
  2. 负对照测试验证 `MinContent -> Definite`、`Definite(w_req > w_prev)`（含 `max_lines` 场景与临界抖动反向放宽）、`Definite(w_req < w_actual - 0.001)`（含 `1.0e7` 大坐标量级）、`Definite(h_req < h_actual - 0.001)` 均精确未命中（`measure_calls()` 递增），且在 `w_max`/`w_crit` 邻域暖缓存与冷测量高度零分歧；
  3. 确定性交错生命周期矩阵与 >= 200 步伪随机交错测试覆盖 LRU 容量淘汰命中当前采纳帧、**同帧淘汰或 `invalidate` 后再 `adopt(evicted_id)` 再 `release_retired`（`B-01` 复现场景）**、同 ID 槽位覆写、未排空前 `dec_ref -> retain -> dec_ref` 去重、宿主返回重复 ID 驻留多槽位、同 ID 重复 `adopt`、`adopt(none())` 与 `clear_all()` 节点销毁，断言每步采纳帧均存活（零早释），最终排空释放后 `active_shaped_count() == 0`、`live_shaped_count() == 0`、`pending_retirement_count() == 0`、`invalid_release_calls() == 0` 且 `assert_clean()` 通过。
- **初始步划分**：1 步（`M-02 Step 1`：实现 `MeasureCache` 与 `ShapedTextId` 退役账本、同步 `.mbti`、编写正/负对照与交错压力测试并运行 `bash scripts/ci.sh`）。

### M-03 详细定义

- **可观察结果**：分支 `layout-text-and-cache` 合入最新 `origin/main`（`git merge --no-edit origin/main`，禁用 rebase），本地 `bash scripts/ci.sh` 全绿，推送分支并创建/合入 PR 至 `main`，验收者在 `origin/main` 干净克隆上（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）独立运行 `bash scripts/ci.sh` 全绿且 `<merge_commit>^1..<merge_commit>` 变更严格限于 `src/text/` 与 `docs/layout-text-and-cache/`，退休 `R-04`。
- **验收命令**：
  - 工作者：`git fetch origin && git merge --no-edit origin/main && bash scripts/ci.sh && git push -u origin layout-text-and-cache && gh pr create --base main --head layout-text-and-cache --fill && gh pr merge layout-text-and-cache --merge`
  - 验收者：在临时干净克隆目录 `git clone` `origin/main` 后 `export DELTA_DIR=/Users/draco/Work/fluxionlab/delta && bash scripts/ci.sh`，核验 `gh pr view` 为 `MERGED`、`<merge_commit>^1..<merge_commit>` 零越界、零 `extern "`、`.deps/delta` 零改动。
- **量反映不了的完成条件**：PR 状态为 `MERGED`、`origin/main` 干净克隆三后端全绿、零越界修改。
- **初始步划分**：1 步（`M-03 Step 1`：合并 `origin/main`、本地全量门禁、推送并合入 PR）。

## 7. 估算与硬预算

- **预计总圈数 `C = 5`**（历史值：无，首次估算）。
  - **实测单位成本依据**：直接引用本仓库前序同类任务 `Q-01`（`docs/layout-geom-and-style/retro.md` 终态总结）在同一工具链与模型放置下的实测单位成本：
    - 工作者：平均 `~4.0 分钟/步`；
    - 验收者：平均 `~2.3 分钟/圈`；
    - 独立评审：平均 `~3.0 分钟/次`；
    - 全量门禁 `bash scripts/ci.sh`：本任务基线实测 `2.8 秒/次`。
  - **估算假设**：`M-01`、`M-02`、`M-03` 各标称 1 圈（共 3 圈）+ 预留 2 圈作为 `M-01`/`M-02` 潜在边界缺陷修正缓冲，合计 `C = 5`；下一次核对点为 `M-01` 验收结束（Cycle 1）。
- **硬预算**：
  - **付费验证上限**：`0 美元`（来源：Task「价值判断」），当前已用量：`0 美元`。
  - **其他硬限额**：无用户指定的时间或圈数硬上限（`C = 5` 仅为估算参照，不触发自动停止）。
