```text
status: 已完成
design-round: 1/3
cycle: 5/5
current-milestone: M-03
milestones: 3/3
risks: 5/5
progress: remaining-milestones(down): 3, 3, 2, 2, 1, 0
reentries: 0
next-step: 无（任务已完成）
```

# 设计文档：Arena 响应式布局树、RelayoutBoundary 局部重排与增量 Patch 引擎（`layout-arena-tree`）

## 1. 背景与基线

- **任务来源**：队列 `/Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md` 中的 **Q-04（`layout-arena-tree`）**，在独立子包 `src/tree/`（`fluxionlab/layout/tree`）构建 Arena 无环布局树、`@delta` 响应式绑定、`RelayoutBoundary` 局部重排与增量 `LayoutPatch` 提交引擎，供并行下游 Q-05（`src/flex/`）、Q-06（`src/grid/`）及 Q-07（根包门面）直接依赖。
- **基线 Git Revision 与工作树状态**：
  - 隔离 worktree：`/Users/draco/Work/fluxionlab/layout/layout-arena-tree`（分支 `layout-arena-tree`）
  - 基线提交：`ec7f8eb6e86c79c781b907deb2768cb17307bcc0`（`queue: mark Q-04 layout-arena-tree as 修复中`）
  - 基线门禁实测：`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 `54/54` 通过、零警告、`.mbti` 零漂移、`.deps/delta` 零改动，耗时 `359ms`（增量缓存命中）至 `2.05s`（冷编译）；证据：`docs/layout-arena-tree/evidence/d0/baseline-ci.txt`。
- **上游就绪事实（已核实源码与 `.mbti`）**：
  - `src/geom/`：`LayoutNodeId`（`#valtype`）、`NodeIdAllocator`（空闲链表 + 代数递增 + `live_count`/`slot_count`）、`ShapedTextId`、`Point`/`Size`/`Edges`/`Rect`、`LayoutFrame`、`LayoutPatch`（`Remove`/`Upsert`）、`round_layout_frame_to_pixel_grid` / `round_rect_with_origin`；
  - `src/style/`：`BoxStyle`（无 `NaN`、`Eq + Hash`、已含 `is_relayout_boundary_candidate()` 与 `is_relayout_boundary_candidate_in_parent(AlignItems)`）；
  - `src/text/`：`TextStyle`、`TextMeasureResult`、`TextMeasurer`、`MeasureCache`（含 `measure`、`adopt`、`invalidate`、`clear_all`、`drain_retired_into`、`cached_entry_count`、`live_shaped_count`、`pending_retirement_count`）、`VirtualTextMeasurer`（含 `active_shaped_count`、`assert_clean`）；
  - `.deps/delta`（严格只读）：`Runtime`、`OwnerScope`、`current_scope`（自动排除已销毁与正在销毁的 scope）、`without_owner`、`on_cleanup`、`autorun_with_options(rt, scheduler?, fn(TrackContext) -> Unit)`、`RxList::on_change`、`ListPatch` 5 变体及 `ReorderInfo`（`is_canonical_reposition`、`is_canonical_swap`、`is_permutation`、`affected_range`、`for_each_move`、`apply_to_array`）、`Runtime::diagnostics().is_clean()`。

## 2. 目标与完成定义

| 核心目标 / 编号要求 | 承重关系 | 确立方式 | 覆盖里程碑 |
|---|---|---|---|
| **核心目标 1**（Arena 无环拓扑与 `@delta` 响应式生命周期内核） | 核心目标 1 | `src/tree/` 确定性拓扑、`ListPatch` 与三重归零生命周期测试 + `bash scripts/ci.sh`（契约 `C-01`） | `M-01`, `M-02` |
| **核心目标 2**（`RelayoutBoundary` `O(\|Δ\|)` 局部重排、开放 `ChildSolver` 与保序 `LayoutPatch` 提交） | 核心目标 2 | `src/tree/` 1,000+ 节点复杂度计数、缓存命中、`Display::None`、顺序与高分屏对齐测试 + `bash scripts/ci.sh`（契约 `C-02`） | `M-02` |
| **核心目标 3**（子包强隔离、零 `extern`、三后端门禁与 PR 合入 `main`） | 核心目标 3 | 路径隔离校验 + `extern` 扫描 + `.deps/delta` 零改动 + `origin/main` 干净克隆 `bash scripts/ci.sh`（契约 `C-03`） | `M-01`, `M-02`, `M-03` |
| `REQ-01`（Arena 节点池、侵入式双向链表、无环校验、过期句柄拒绝） | 承重：核心目标 1 | 单元与对抗测试（自环/深层祖先环拒绝、过期代数句柄操作全部安全返回 `false`/`None`、槽位复用代数递增） | `M-01` |
| `REQ-02`（自动挂靠 `current_scope` 或显式 `OwnerScope`、已销毁/销毁中拒绝） | 承重：核心目标 1 | `create_node` 作用域自动清理、显式存活/已销毁/销毁中 scope 测试验证零分配与零泄漏 | `M-01` |
| `REQ-03`（闭包读取式 `bind_style` / `bind_text`、相等短路、可选 `scheduler`、三路径幂等释放） | 承重：核心目标 1 | `Atom`/`Computed`/内联闭包 + `QueueScheduler` + 重复绑定/手动移除/`OwnerScope::dispose` 三路径诊断归零测试 | `M-01` |
| `REQ-04`（`bind_children` 消费 5 类 `ListPatch` 的 `O(\|Δ\|)` 增量拓扑同步） | 承重：核心目标 1 | `Splice`/`SetAt`/`Reorder`（`Reposition`/`Swap`/`Sort`/显式 moves）/`Clear`/`ReplaceAll` 等价与兄弟节点不重建测试 | `M-01`, `M-02` |
| `REQ-05`（区分自身/后代变脏、`RelayoutBoundary` 截断与去重/祖先支配跳过的 `dirty_roots`） | 承重：核心目标 2 | 1,000+ 节点边界内单点修改 `visited_nodes < 20`、嵌套边界祖先支配不重复求解、自身样式变更不截断测试 | `M-02` |
| `REQ-06`（多槽位 `LayoutCache`、`Display::None` 短路隐藏、叶节点文本缓存与开放 `ChildSolver` 分派） | 承重：核心目标 2 | `MockStackSolver` 端到端测试：探测/终排缓存命中、`Display::None` 零尺寸与子树隐藏清理、文本 `MeasureCache` 命中与采纳 | `M-02` |
| `REQ-07`（保序 `LayoutPatch` 提交、可选 `scale_factor` 对齐、同帧增删抵消、退役塑形排空） | 承重：核心目标 2 | 同帧瞬态增删零输出、同帧删后槽位复用 `Remove` 先于 `Upsert`、静态重跑 0 Patch、`1.25x`/`1.5x`/`2.0x` 无裂缝与位移重对齐、退役 `ShapedTextId` 全释放 | `M-02` |
| `REQ-08`（`RetainedDiagnostics` 实时计数与三重归零） | 承重：核心目标 1 | 嵌套 `OwnerScope` 提前手动 `remove_node` 与 `scope.dispose()` 混合压测验证 `tree.diagnostics().is_clean()`、`rt.diagnostics().is_clean()` 与 `measurer.active_shaped_count() == 0` | `M-01`, `M-02` |
| `REQ-09`（强隔离、零 `extern`、`.mbti` 同步、PR 合入 `main` 与干净克隆复验） | 承重：核心目标 3 | `git diff --name-only`、`grep -rnE '\bextern\b' src/tree`、`bash scripts/ci.sh` 在分支与 `origin/main` 干净克隆全绿 | `M-01`, `M-02`, `M-03` |

- **完成定义**：全部核心目标契约（`C-01..C-03`）通过，全部编号要求（`REQ-01..REQ-09`）达成，全部风险（`R-01..R-05`）状态为 `已退休`，全部里程碑（`M-01..M-03`）状态为 `已完成`。

## 3. 决定登记

- **`D-01`（Arena 槽位复用与侵入式整型双向链表拓扑）**：
  - **结论**：`LayoutTree` 复用 `@geom.NodeIdAllocator` 管理代数句柄 `LayoutNodeId`，内部以扁平 `Array[NodeSlot]` 按 `id.index()` 索引；父子/兄弟拓扑完全使用 `Int32` 索引（`parent`/`first_child`/`last_child`/`prev_sibling`/`next_sibling`，`-1` 表示空）和 `child_count : Int32`，严禁节点对象之间相互引用；`remove_node` 使用显式栈做迭代子树卸载，避免 1,000+ 深度树栈溢出；所有挂载接口（`append_child`/`insert_child_at`/`remove_child`/`replace_child`/`set_children`）在挂载前均向上遍历 `parent` 链做无环校验，拒绝自环、祖先成环与过期/无效句柄。
  - **理由**：彻底消除 Perceus 双向强引用环，`O(1)` 拆离/头尾插入/子链切接，并直接复用 `Q-01` 的 `NodeIdAllocator` 避免重复实现代数状态机。
  - **证据**：`src/geom/ids.mbt`、`docs/layout-arena-tree/evidence/d0/verify_d0_invariants.mjs`（Part 1）。
  - **被否替代方案**：每节点持 `Array[NodeSlot]` 对象引用（违反无环铁律，拆离/重排需重寻位置且易形成双向强引用环）；递归 `remove_node`（极端深树存在原生栈溢出风险）。
  - **错误返工后果**：影响全包底层存储与全部树操作 API（高返工）。

- **`D-02`（`@delta` `OwnerScope` 挂靠与单所有权 `without_owner` 响应式绑定生命周期）**：
  - **结论**：
    1. `create_node(style?, user_tag?, owner?) -> @geom.LayoutNodeId`：
       - 若显式传入 `owner : @delta.OwnerScope`，先验证 `owner.is_alive()` 且在 `self.rt.with_scope(owner, () => self.rt.current_scope())` 中返回 `Some(_)`（同时拦截已销毁与正在销毁的 scope），不满足则安全返回 `@geom.LayoutNodeId::invalid()` 且零槽位分配、零注册；满足则分配节点并在 `owner` 上注册 `on_cleanup(() => ignore(self.remove_node(id)))`。
       - 若未传 `owner`，检查 `self.rt.current_scope()`；若为 `Some(_)` 则通过 `self.rt.on_cleanup(() => ignore(self.remove_node(id)))` 自动挂靠当前活跃作用域；否则创建独立节点（由调用方手动 `remove_node`）。
    2. `bind_style` / `bind_text` / `bind_children` 创建的 `@delta.EffectHandle` 与 `@delta.PatchSubscription` 均在 `self.rt.without_owner(...)` 内创建，由 `LayoutTree` 节点槽位作为**唯一生命周期所有者**统一管理：
       - 重复绑定时先幂等释放旧句柄再创建新句柄（`1 -> 0 -> 1`），不向 `OwnerScope` 堆积残留清理闭包；
       - 若读取闭包在首次同步执行期间意外移除了当前节点，返回前立即释放刚创建的句柄且不递增计数；
       - `unbind_*`、手动 `remove_node`（迭代整棵子树）与外层 `OwnerScope::dispose()`（触发节点清理调用 `remove_node(id)`，过期代数句柄自然幂等短路）三条路径汇聚至同一幂等销毁入口，绝不泄漏或重复扣减计数。
  - **理由**：避免 `@delta` 作用域静默销毁效果导致 `LayoutTree` 诊断计数失真，同时保证嵌套 `OwnerScope` 销毁与提前手动 `remove_node` 任意交错下 `tree.diagnostics()` 与 `rt.diagnostics()` 严格同步归零。
  - **证据**：`docs/layout-arena-tree/evidence/d0/delta-moonbit-probe.txt`（三后端 `--deny-warn` 实测通过）。
  - **被否替代方案**：将绑定直接挂在调用时 `current_scope`（重复绑定会在 scope 累积死闭包，且子 scope 提前销毁会导致 `LayoutTree` 计数与 `@delta` 实际存活态漂移）。
  - **错误返工后果**：生命周期测试失败、诊断计数漂移，需重构全部绑定模块。

- **`D-03`（`bind_style` / `bind_text` 值相等短路与 `bind_children` 5 类 `ListPatch` `O(|Δ|)` 增量同步）**：
  - **结论**：
    1. `bind_style(id, scheduler?, reader : () -> @style.BoxStyle)` 与 `bind_text(id, scheduler?, reader : () -> (String, @text.TextStyle))` 借助 `@delta.autorun_with_options(rt, scheduler?, fn(_ctx) { ... })` 自动追踪 `Atom`、`Computed` 及内联派生闭包；每次求值先校验 `is_alive(id)`，若新值与当前槽位值相等则直接短路返回，不标脏、不清空 `LayoutCache` 或 `MeasureCache`。
    2. `bind_children(parent_id, rx_list : @delta.RxList[@geom.LayoutNodeId], scheduler?)` 若 `parent_id` 无效或 `!rx_list.is_alive()` 则安全返回 `false` 零订阅；初始调用 `set_children` 同步 `rx_list.peek_array()`（不触发追踪），随后订阅 `rx_list.on_change(scheduler?, ...)`：
       - 在 `parent` 子列表与 `rx_list` 保持 1:1 同步的正常路径下，按 5 类 `ListPatch` 直接在侵入式双向链表上做增量更新：
         - `Splice`：仅拆离 `[start, start+delete_count)` 并原地插入 `inserted`（被拆离节点仅断开父子链不从 Arena 销毁）；
         - `SetAt`：若 `old_value == new_value` 短路，否则原地替换 `index` 处节点；
         - `Reorder(info)`：`is_canonical_reposition()` 做 `O(1)` 边界指针切接，`is_canonical_swap()` 做 `O(1)` 双块指针交换，其它排列/显式 moves 仅重连 `affected_range` 区间节点；
         - `Clear`：拆离全部子节点但不销毁节点；
         - `ReplaceAll`：差量/原地重连 `new_items`（存活兄弟节点零重建，保留各自句柄与缓存）。
       - 若因 `rx_list` 含非法/环路/重复句柄或外部并发手动修改导致长度/成员脱节，自动安全回退到 `set_children(parent_id, rx_list.peek_array())` 保证拓扑绝不损坏。
  - **理由**：严格满足 `O(|Δ|)` 增量同步与未受影响兄弟节点零重建，同时在对抗性输入下保持绝对安全。
  - **证据**：`docs/layout-arena-tree/evidence/d0/delta-moonbit-probe.txt`、`docs/layout-arena-tree/evidence/d0/verify_d0_invariants.mjs`（Part 1）。
  - **被否替代方案**：收到任意 `ListPatch` 一律全量 `set_children`（退化为 `O(N)`）；仅接受 `Atom` 参数（违背 `l2-architecture-and-seam-contract.md` 第 3.1 节）。
  - **错误返工后果**：违反 `REQ-03` / `REQ-04`，需重写响应式同步层。

- **`D-04`（`RelayoutBoundary` 判定、自身/后代变脏分离与 `dirty_roots` 祖先支配去重）**：
  - **结论**：
    1. 节点 `u` 当前构成 `RelayoutBoundary` 当且仅当：`u` 存活、`u.has_committed_frame == true`（且保有有效的 `last_layout_input` 与 `last_parent_origin`）、`u.parent != -1`（或为根）、且 `u.style.is_relayout_boundary_candidate_in_parent(parent_align_items)` 为 `true`（其中无父节点时以 `AlignItems::FlexStart` 等非基线项判定，等价于 `is_relayout_boundary_candidate()`）。
    2. 严格区分两种脏路径：
       - **自身样式变脏**（`set_style`、`bind_style` 变更、节点挂载/换父）：标记 `u.self_dirty = true`、清空 `u.layout_cache`，**不**在 `u` 自身截断，向上调用 `propagate_dirty_up(u.parent)`（若无父则入队 `u`）；
       - **后代/子节点拓扑变脏**（子节点增删重排、后代向上传播）及**边界内文本变更**：标记 `u.has_dirty_descendant = true`（文本变更另标记 `u.self_dirty = true`）、清空 `u.layout_cache`；若 `u` 满足 `is_relayout_boundary(u)` 且自身未发生外框样式变更（`!u.style_dirty`），立即在 `u` 截断并去重入队 `dirty_roots`（通过 `u.in_dirty_roots` 布尔位保证 `O(1)` 去重），否则继续向上传播至父节点或根。
    3. `compute_incremental` 排空 `dirty_roots` 前，对每个候选边界 `b` 做一次沿 `parent` 向 `root_id` 的上行路径检查：
       - 若任意严格祖先 `anc` 满足 `anc.in_dirty_roots == true`（祖先支配），跳过下层冗余边界 `b`；
       - 若存在 `Display::None` 严格祖先或无法抵达 `root_id`（游离孤子树），跳过 `b`；
       - 若 `b != root_id` 但 `b` 在入队后丧失 `RelayoutBoundary` 资格，自动向上提升至最近合法边界或 `root_id`。
  - **理由**：彻底杜绝自顶向下 `O(N)` 寻脏扫描与嵌套边界重复求解，确保 1,000+ 节点树在 `RelayoutBoundary` 内部单点变更时 `visited_nodes` 严格受限于局部边界子树。
  - **证据**：`src/style/box_style.mbt`、`docs/layout-arena-tree/evidence/d0/verify_d0_invariants.mjs`（Part 2：1,101 节点树单叶变更仅访问 `11 < 20` 节点且祖先边界准确支配子边界）。
  - **被否替代方案**：自顶向下全树遍历寻脏（`O(N)` 退化，违背技术目标 2）；仅用单一 `dirty` 标志不区分自身样式与后代变脏（导致边界自身宽高变更被错误截断，父容器不同步）。
  - **错误返工后果**：复杂度断言失败或几何错位，需重构整个脏传播状态机。

- **`D-05`（开放递归 `ChildSolver` 分派协议、集中式 `Display::None` 隐藏与节点级多槽位 `LayoutCache`）**：
  - **结论**：
    1. 定义 `RunMode`（`ComputeSize` / `PerformLayout`）、`SizingMode`（`ContentSize` / `InherentSize`）、无 `NaN` 满足 `Eq + Hash` 的 `LayoutInput` 与 `LayoutOutput`、`SolverStats`（`visited_nodes`、`layout_cache_hits`、`text_measure_calls`、`emitted_removes`、`emitted_upserts`）、`ComputeResult`（`patches`、`stats`）、`pub(open) trait ChildSolver`（单核心方法 `compute_container(Self, LayoutContext, @geom.LayoutNodeId, LayoutInput) -> LayoutOutput`）以及 `LayoutContext`（提供只读 `style`、无分配侵入式子节点迭代 `child_count`/`first_child`/`next_sibling`/`for_each_child`/`children`、`is_text_node`、`measure_text`、`compute_child`、`set_child_position`、`set_node_edges`）。
    2. `LayoutContext::compute_child` 在 `tree` 层集中承担四项职责：
       - **`Display::None` 短路与子树隐藏**：若节点为 `Display::None`，不调用 `ChildSolver` 与 `TextMeasurer`，直接返回 `LayoutOutput::zero()`；在 `PerformLayout` 模式下执行 `hide_subtree(id)`；此外，任何容器节点在 `PerformLayout` 完成 `compute_container` 后，`tree` 层自动扫描其直接子节点，对未被求解器访问且先前已提交或处于脏态的 `Display::None` 子节点补执行 `hide_subtree`，确保未来 `flex`/`grid` 求解器跳过 `Display::None` 子项时仍零残留。
       - **多槽位 `LayoutCache`**：每节点维护 `final_layout : (LayoutInput, LayoutOutput)?` 与最多 9 个 `ComputeSize` 探测槽位（LRU/定长覆盖）；干净节点在 `PerformLayout` 命中 `final_layout` 时跳过子树递归并递增 `layout_cache_hits`，`ComputeSize` 亦可命中同参数的 `final_layout` 或探测槽位；节点标脏或执行 `hide_subtree` 时均必须清空其 `LayoutCache`（避免 `Display::None` 恢复或拆离重挂后命中陈旧缓存跳过递归与重测）。
       - **叶节点文本测量与退化清理**：对无子节点的文本叶节点，按 `BoxStyle` 解析 `padding`/`border` 与内可用空间，经 `node.measure_cache.measure(measurer, ...)` 测量（精确按 `cache_misses` 增量累计 `stats.text_measure_calls`）；在 `PerformLayout` 下采纳 `shaped_text_id` 并记录 `padding`/`border`/`content_size`/`first_baseline`/`shaped_text_id`。对于不再是文本叶节点的节点（包括已清除文本的叶节点或追加子节点后转为容器的原文本节点），在 `PerformLayout` 时调用其 `measure_cache.clear_all()` 并汇入待退役队列、清空 `measure_cache` 与 `shaped_text_id`，确保旧采纳 `ShapedTextId` 在新帧提交时确定性释放且绝不提前释放。
       - **容器分派**：其余节点委托 `solver.compute_container(ctx, node_id, input)`，并记录 `last_layout_input` 与无舍入外框。
  - **理由**：与 W3C Flexbox / CSS Grid / Taffy 两趟（探测 + 终排）求解架构天然对齐，彻底消除未来 `src/flex/` 与 `src/grid/` 的循环依赖。
  - **证据**：`docs/layout-arena-tree/evidence/d0/delta-moonbit-probe.txt`（三后端 `&Trait` 特征对象分派验证通过）。
  - **被否替代方案**：把 `Display::None` 清理或 `MeasureCache` 下放给每个具体求解器（导致多副本漂移与漏清理）。
  - **错误返工后果**：影响 Q-05 (`flex`)、Q-06 (`grid`) 与 Q-07 跨包接口（高返工）。

- **`D-06`（保序 `LayoutPatch` 提交、游离/切根隐藏清理、全路径 `scale_factor` 重对齐与延迟退役 `ShapedTextId` 排空）**：
  - **结论**：
    1. **统一 `hide_subtree` 与游离/切根清理**：
       - `hide_subtree(root_sub)` 迭代遍历 `root_sub` 及其全部后代，对每个节点**无条件清空 `layout_cache`**、清除脏标记与 `in_dirty_roots`，对已提交节点推入 `Remove(id, user_tag)` 并清除 `has_committed_frame` / `committed_frame` / `unrounded_frame` / `last_parent_origin` / `last_layout_input`，并对持有 `measure_cache` 的节点调用 `clear_all()` 后将退役 ID 汇入树级待退役账本。
       - **切根清理**：`compute_incremental(root_id, ...)` 若检测到 `last_root_id == Some(old_root)` 且 `old_root != root_id` 且 `old_root` 存活，检查 `old_root` 是否仍位于 `root_id` 下且路径上无 `Display::None` 祖先；若不满足则立即对 `old_root` 执行 `hide_subtree(old_root)`。
       - **游离与重挂至隐藏容器清理**：节点被拆离父节点或更换父节点时，若自身已提交则记入 `detached_committed`；`compute_incremental` 提交前逐项校验：仅当节点存活、能沿 `parent` 链抵达 `root_id`、且自身及路径上**不存在任何 `Display::None` 祖先**时视为仍在可见树内，否则立即执行 `hide_subtree` 发射 `Remove` 并释放采纳塑形句柄。
    2. **同帧瞬态增删抵消与槽位复用 ABA 安全**：仅对 `has_committed_frame == true` 的节点在 `remove_node` / `hide_subtree` 时推入 `pending_removes`；同帧内新建又移除的节点从未提交，自动抵消零输出；同帧内移除旧节点（`gen=1`）后槽位复用给新节点（`gen=2`）时，`pending_removes` 保留 `(id_gen1, tag1)`，`upserts` 携带 `(id_gen2, tag2, frame2)`，最终 `patches` **严格先拼接全部 `Remove`、再拼接全部 `Upsert`**。
    3. **高分屏 `scale_factor` 规范化与全路径重对齐**：
       - 入口将 `scale_factor : Double?` 经 `@geom.try_positive_finite` 规范化为 `norm_scale : Double?`（`None`、`NaN`、`±Inf`、`<= 0.0` 一律归一为 `None`，杜绝 `NaN` 破坏跨帧相等比较）。
       - **跨帧 `scale_factor` 变更**（`last_scale_factor != norm_scale`，涵盖 `None -> Some(sf)`、`Some(s1) -> Some(s2)` 与 `Some(sf) -> None`）：保留干净节点的 `LayoutCache`（零冗余 `ChildSolver` / `TextMeasurer` 调用），提交阶段从 `root_id` 以 `Point::zero()` 执行一次 `force_realign = true` 的可见树提交遍历，刷新全树 `last_parent_origin` 并按新 `norm_scale` 重新计算对齐/未舍入帧，仅对 `aligned_frame != committed_frame` 的节点发射 `Upsert`。
       - **同 `scale_factor` 帧**：仅遍历本帧实际求解的局部子树（从 `root_id` 或各生效 `dirty_roots` 及其保存的 `last_parent_origin` 出发），实时刷新 `last_parent_origin`；当干净缓存命中子节点未重算内部布局但 `last_parent_origin` 发生变化且 `norm_scale` 为 `Some(sf)` 时，仅沿其可见已提交子树执行轻量像素重对齐（零 `ChildSolver` / `TextMeasurer` 调用），确保与全树冷排逐比特一致。
    4. **延迟退役 `ShapedTextId` 排空与独立释放**：
       - 帧内 `ComputeSize` / `PerformLayout` 期间执行 `MeasureCache::measure`、`adopt` 或 `invalidate` 时，**不在缓存淘汰当下调用 `drain_retired_into`**（保留 `MeasureCache` 内部 `pending_set` 的 `retain` 撤销保护，杜绝同帧先淘汰后采纳引发早释），仅将产生待退役项的节点去重登记到 `nodes_with_pending_measure_drain`。
       - 在 `compute_incremental` 全部求解、`adopt()`、隐藏与帧提交完成后，再统一对 `nodes_with_pending_measure_drain` 中存活节点调用 `MeasureCache::drain_retired_into` 汇入去重的树级 `pending_retired_shaped` 账本，并一次性排空回调 `measurer.release(id)`。
       - 节点经 `remove_node`、`hide_subtree` 或 `PerformLayout` 退化为非文本节点调用 `clear_all()` 时（不可能再采纳旧句柄），立即将退役 ID 汇入 `pending_retired_shaped`。
       - 提供 `release_retired_shaped_texts(measurer : &@text.TextMeasurer) -> Int32`（与 `drain_retired_shaped_texts() -> Array[@geom.ShapedTextId]`）同步排空 `nodes_with_pending_measure_drain` 与 `pending_retired_shaped` 供整树销毁后独立归零；`RetainedDiagnostics::active_shaped_texts` 汇总全部存活节点 `live_shaped_count() + pending_retirement_count()` 与树级 `pending_retired_shaped` 计数，未排空前 `is_clean()` 为 `false`、排空后严格归 `0`。
  - **理由**：彻底闭合 `scale_factor` 跨帧切换、`Display::None` 恢复/隐藏重挂/切根缓存残留，以及同帧先淘汰后采纳与文本叶转容器的 `ShapedTextId` 生命周期四类状态机缺陷。
  - **证据**：`src/geom/pixel_grid.mbt`、`src/text/measure_cache.mbt`、`docs/layout-arena-tree/evidence/d0/verify_d0_invariants.mjs`（Part 3）、`docs/layout-arena-tree/evidence/d1/verify_d1_invariants.mjs` 与 `docs/layout-arena-tree/evidence/d1/d1-reverify.txt`。
  - **被否替代方案**：仅在 `origin_changed && Some(sf)` 时重对齐（跨帧切换 `scale_factor` 时在干净树上漏更新 `committed_frame`）；缓存淘汰时立即 `drain_retired_into`（破坏 `MeasureCache::adopt` 撤销保护，在 `tree` 层复现早释）；`hide_subtree` 不清 `LayoutCache`（导致隐藏恢复后丢 `Upsert` 或透传已释句柄）。
  - **错误返工后果**：高分屏切换、隐藏恢复或三重归零生命周期测试失败。

## 4. 风险清单

| 编号 | 状态 | 不确定的量 | 依赖它的决定 | 消除方式与分支 |
|---|---|---|---|---|
| `R-01` | **已退休**（`d0`） | `@delta` 根包导入下 `ListPatch` 5 变体模式匹配、`without_owner`、`with_scope` 对销毁中 `OwnerScope` 的判别及 `&Trait` 三后端零警告编译是否成立 | `D-02`, `D-03`, `D-05` | 立项期义务：`d0` 已在独立临时克隆构造 `src/tree_probe` 并于 `native`/`js`/`wasm-gc` 三后端跑通 `moon check --deny-warn` 与 `moon test`（`Ref(x)` 替代已废弃 `Ref::new`）；证据：`docs/layout-arena-tree/evidence/d0/delta-moonbit-probe.txt`。 |
| `R-02` | **已退休**（`d0`/`d1`） | 侵入式链表 `Reposition`/`Swap` 边界指针切接、1,100 节点 `RelayoutBoundary` 祖先支配过滤、`scale_factor` 全路径切换与位移重对齐、隐藏/切根清理及延迟退役塑形状态机是否存在逻辑漏洞 | `D-01`, `D-03`, `D-04`, `D-05`, `D-06` | 立项期义务：`d0` 以 `verify_d0_invariants.mjs` 验证拓扑/边界/位移不变量，`d1` 补充 `verify_d1_invariants.mjs` 验证 `B-01`/`B-02`/`B-03` 全部 6 组反例切片全绿；证据：`docs/layout-arena-tree/evidence/d0/d0-invariants.txt`、`docs/layout-arena-tree/evidence/d1/d1-reverify.txt`。 |
| `R-03` | **已退休**（`Cycle 2` / `M-01`） | 真实 MoonBit 实现中，嵌套 `OwnerScope` + 提前手动 `remove_node` + 重复绑定 + `RxList` 5 类 `ListPatch`（含环路/重复/过期句柄）高密度交错后是否严格三重归零且零拓扑损坏 | `D-01`, `D-02`, `D-03` | `M-01` 已在 `0434541` 闭合 `DEF-01` 并通过三后端 `bash scripts/ci.sh`（`68/68`）、高密度交错顺序等价压测、`4 类脱节源 × 5 类 ListPatch` 矩阵、白盒双链自洽与三重归零测试及 6 组独立对抗探针；证据：`docs/layout-arena-tree/evidence/cycle-2/acceptor-verify.txt`。 |
| `R-04` | **已退休**（`Cycle 4` / `M-02`） | 真实 `MockStackSolver` 在 1,000+ 节点树、嵌套 `RelayoutBoundary`、文本测量缓存淘汰、`Display::None` 切换与 `1.25x`/`1.5x`/`2.0x` 缩放混合帧下的 `visited_nodes < 20`、冷暖帧一致与 `ShapedTextId` 零残留是否全部成立 | `D-04`, `D-05`, `D-06` | `M-02` 已在 `7f1aec3` 闭合 `DEF-02` 并通过独立干净克隆三后端 `bash scripts/ci.sh`（`84/84`）、1,101 节点单 `Atom` 编辑 `visited_nodes < 20`、冷暖帧逐字段一致、延迟退役 `ShapedTextId` 零早释/零泄漏三重归零以及 8 组独立对抗探针（`38/38` 三后端全绿）；证据：`docs/layout-arena-tree/evidence/cycle-4/acceptor-verify.txt`。 |
| `R-05` | **已退休**（`Cycle 5` / `M-03`） | 并行队列合入后 `origin/main` 合并是否存在意外路径冲突，以及 `origin/main` 干净克隆上三后端全量 CI 是否全绿 | `REQ-09` | `M-03` 已无冲突普通合并 `origin/main`（无 rebase）并经 PR `#4`（`MERGED`，`mergeCommit: 81682cdd67f30470cf544bef50aac2f3c5f5b82c`）合入 `main`；Cycle 5 验收者在 `origin/main` 独立临时干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）实测 `bash scripts/ci.sh` 三后端 `84/84` 零警告全绿、`src/tree/` 零 `extern`、合并提交零越界且 `.deps/delta` 零改动；证据：`docs/layout-arena-tree/evidence/cycle-5/acceptor-verify.txt`。 |

## 5. 验收契约

### 契约 `C-01`（对应核心目标 1：Arena 无环拓扑与 `@delta` 响应式生命周期）
- **类别**：A 类（仓库内确定性测试与三后端门禁）。
- **人口的权威来源**：`src/tree/` 全部源码、公开接口 `src/tree/pkg.generated.mbti` 与黑盒/白盒测试套件（覆盖 `REQ-01`、`REQ-02`、`REQ-03`、`REQ-04`、`REQ-08`）。
- **信任基**：MoonBit 1.0 编译器（`--deny-warn` 三后端）、只读上游 `fluxionlab/delta` 的 `Runtime::diagnostics()`、`src/geom` 的 `NodeIdAllocator` 与 `src/text` 的 `VirtualTextMeasurer::assert_clean()`，以及仓库门禁 `scripts/ci.sh`。
- **未知即失败**：任何测试失败、编译警告、`.mbti` 漂移、诊断非零或非预期异常一律判失败。
- **残余容忍**：`0`（Perceus/`@delta` 生命周期泄漏、`ShapedTextId` 泄漏/早释/重复释放、拓扑环路容忍均为 `0`）。
- **资格化方式**：正向覆盖全操作与 5 类 `ListPatch` 及三重归零，负向对照验证自环/祖先环拒绝、过期代数句柄拒绝、已销毁/销毁中 `OwnerScope` 拒绝零分配、值相等短路不标脏。
- **立项真实切片运行**：`docs/layout-arena-tree/evidence/d0/baseline-ci.txt`（基线三后端 `54/54` 通过、0 失败、0 未知，耗时 `0.36s–2.05s`）与 `docs/layout-arena-tree/evidence/d0/delta-moonbit-probe.txt`（三后端 `1/1` 通过、0 警告，验证 `@delta` 作用域/5 类 `ListPatch`/无环归零）。

### 契约 `C-02`（对应核心目标 2：`RelayoutBoundary` 局部重排、开放 `ChildSolver` 与保序 `LayoutPatch`）
- **类别**：A 类（仓库内确定性复杂度、缓存、顺序与像素对齐测试及三后端门禁）。
- **人口的权威来源**：`src/tree/` 增量引擎与 `MockStackSolver` 全维度测试套件（覆盖 `REQ-05`、`REQ-06`、`REQ-07`）。
- **信任基**：MoonBit 1.0 三后端编译器、`src/geom` 像素对齐函数、`src/text` `MeasureCache`/`VirtualTextMeasurer` 计数器及 `scripts/ci.sh`。
- **未知即失败**：任何测试失败、复杂度超阈（`visited_nodes >= 20` 或静态重跑 `> 0`）、`Remove`/`Upsert` 乱序、冷暖帧偏差或 `ShapedTextId` 残留一律判失败。
- **残余容忍**：`0`（`O(N)` 退化、乱序、对齐裂缝与塑形残留容忍均为 `0`）。
- **资格化方式**：正向验证 1,000+ 节点边界内单点编辑 `visited_nodes < 20`、无变更重跑 `0`、嵌套边界祖先支配不重复求解、`Display::None` 短路与子树隐藏、`LayoutCache`/`MeasureCache` 命中、同帧增删抵消与 `Remove` 全先于 `Upsert`、`1.25x`/`1.5x`/`2.0x` 无裂缝及位移重对齐与冷排一致；负向对照验证无 `RelayoutBoundary` 节点修改正确向上传播至父/根、边界自身样式修改不被截断。
- **立项真实切片运行**：`docs/layout-arena-tree/evidence/d0/d0-invariants.txt`（1,101 节点单点编辑 `visited_nodes = 11 < 20`、嵌套边界支配与 `1.5x` 位移重对齐全通过）与 `docs/layout-arena-tree/evidence/d1/d1-reverify.txt`（`scale_factor` `1.0 -> 1.5 -> None -> NaN` 干净树重对齐、`Display::None` 隐藏恢复、可见节点重挂进隐藏容器、切根清理、同帧先淘汰后采纳与文本叶转容器/清文本 6 组反例切片全通过，耗时 `< 0.1s`）。

### 契约 `C-03`（对应核心目标 3：强隔离、零 `extern` 与 PR 合入 `main` 干净克隆核验）
- **类别**：A 类（静态路径/语法门禁 + `origin/main` 干净克隆 `bash scripts/ci.sh`）。
- **人口的权威来源**：合并提交 `<merge_commit>^1..<merge_commit>` 与 `src/tree/` 全量文件。
- **信任基**：Git diff、`grep`、`gh` 与 `scripts/ci.sh`（在 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta` 的临时干净克隆运行）。
- **未知即失败**：存在任意越界文件改动、任何 `extern` 声明、`.deps/delta` 任何变更、或三后端任一检查/测试失败一律判失败。
- **残余容忍**：`0`。
- **立项真实切片运行**：`docs/layout-arena-tree/evidence/d0/baseline-ci.txt`（当前 `bash scripts/ci.sh` 实测 `0.36s–2.05s`，全绿）。

## 6. 圈计划

### `M-01`：竖切片——Arena 无环拓扑、`@delta` 响应式绑定与诊断底座（状态：`已完成`）
- **可观察结果**：`src/tree/` 子包可独立通过三后端 `--deny-warn` 编译与测试，完整交付 Arena 节点池与侵入式双向链表拓扑、无环/过期句柄校验、`OwnerScope` 自动/显式生命周期、`bind_style`/`bind_text`（闭包读取、相等短路、可选 `scheduler`）、`bind_children`（5 类 `ListPatch` `O(|Δ|)` 增量同步）与 `RetainedDiagnostics`。
- **覆盖要求**：`REQ-01`、`REQ-02`、`REQ-03`、`REQ-04`、`REQ-08`、`REQ-09`（隔离与门禁）。
- **前置里程碑**：无。
- **退休风险**：`R-03`。
- **验收命令**：
  ```bash
  bash scripts/ci.sh
  ! grep -rnE '\bextern\b' src/tree
  git diff --name-only ec7f8eb..HEAD | grep -vE '^(src/tree/|docs/layout-arena-tree/)' && exit 1 || true
  ```
- **进度量**：`remaining-milestones(down)`（初值 `3`，`M-01` 完成后降至 `2`）。
- **量反映不了的完成条件**：(1) 5 类 `ListPatch`（含 `Reposition`/`Swap`/`Sort`/显式 moves）全部覆盖且验证未受影响兄弟节点未被重建/销毁；(2) 嵌套 `OwnerScope` 提前手动 `remove_node` 与 `scope.dispose()` 混合路径下 `tree.diagnostics().is_clean()` 与 `rt.diagnostics().is_clean()` 严格双归零；(3) 传入已销毁与正在销毁 `OwnerScope` 零分配拒绝；(4) `src/tree/moon.pkg` 仅依赖 `delta`/`geom`/`style`/`text`。
- **估算圈数与依据**：预计 `1` 圈（引用同类子包 `Q-02` `layout-text-and-cache` 实测单位成本：工作者 ~4.3 分钟/步，验收者 ~2.7 分钟/圈，`ci.sh` ~2–3s；`M-01` 内聚为单步交付，拆分会增加一次完整干净克隆验收的固定成本）。
- **初始步划分**：
  - **`M-01 Step 1`**：建立 `src/tree/` 子包（`moon.pkg`、Arena 槽位与侵入式双向链表拓扑、`OwnerScope` 自动/显式绑定、`bind_style`/`bind_text`/`bind_children` 与 5 类 `ListPatch` 增量同步、`RetainedDiagnostics`、退役塑形排空接口），补齐黑盒/白盒全维度测试，运行 `bash scripts/update-mbti.sh` 与 `bash scripts/ci.sh` 全绿并提交检查点。

### `M-02`：`RelayoutBoundary` 局部重排、多槽位 `LayoutCache`、开放 `ChildSolver` 与保序 `LayoutPatch` 提交引擎（状态：`已完成`）
- **可观察结果**：在 `src/tree/` 补齐 `RunMode`/`SizingMode`/`LayoutInput`/`LayoutOutput`/`LayoutCache`/`SolverStats`/`ComputeResult`/`ChildSolver`/`LayoutContext` 与 `compute_incremental` 增量提交引擎；使用包内 `MockStackSolver` 通过 1,000+ 节点树 `RelayoutBoundary` `O(|Δ_layout|)` 复杂度、静态重跑零访问、嵌套边界支配、`Display::None` 隐藏、文本测量缓存与采纳、同帧增删抵消与 `Remove`-先于-`Upsert` 保序、高分屏 `scale_factor` 无裂缝与位移重对齐、以及三者（`tree` / `rt` / `VirtualTextMeasurer`）混合销毁归零测试。
- **覆盖要求**：`REQ-05`、`REQ-06`、`REQ-07`、`REQ-08`、`REQ-09`。
- **前置里程碑**：`M-01`。
- **退休风险**：`R-04`。
- **验收命令**：同 `M-01`（`bash scripts/ci.sh` 全量三后端零警告 + 零 `extern` + 路径隔离校验）。
- **进度量**：`remaining-milestones(down)`（`M-02` 完成后降至 `1`）。
- **量反映不了的完成条件**：(1) 1,000+ 节点树在 `RelayoutBoundary` 内修改单个文本/样式 `Atom` 时 `stats.visited_nodes < 20`，静态无变更重跑 `visited_nodes == 0 && patches.length() == 0`；(2) 同帧瞬态增删抵消零 Patch、同帧删除后槽位复用及混合变更严格满足全部 `Remove` 先于全部 `Upsert`；(3) `scale_factor` 跨帧切换（`None <-> Some(sf)`、`Some(1.0) -> Some(1.5)`、`Some(NaN)` 归一）在干净缓存树上正确刷新 `committed_frame` 且相邻兄弟无裂缝、位移后重对齐与冷排一致；(4) `Display::None -> Flex` 恢复、可见已提交节点重挂入已隐藏 `Display::None` 容器、以及切换 `root_id` 均无陈旧缓存命中、无漏 `Remove` 且无 `ShapedTextId` 泄漏；(5) 同帧 `MeasureCache` 探测淘汰后再采纳零早释、文本叶转容器与 `clear_text` 正确释放旧 `ShapedTextId`，且嵌套 `OwnerScope` 提前手动 `remove_node` 与 `scope.dispose()` 混合路径下 `tree.diagnostics().is_clean()`、`rt.diagnostics().is_clean()` 与 `measurer.active_shaped_count() == 0` 三重归零。
- **估算圈数与依据**：预计 `1–2` 圈（引用 `Q-02` `M-02` 实测工作者 ~5 分钟/步、验收者 ~3 分钟/圈，预留 1 圈缺陷返工缓冲）。
- **初始步划分**：
  - **`M-02 Step 1`**：实现 `LayoutCache`、`ChildSolver` / `LayoutContext`、`Display::None` 集中清理、叶节点文本缓存调用与采纳、`RelayoutBoundary` 截断与 `dirty_roots` 祖先支配队列、`compute_incremental` 增量提交与 `scale_factor` 像素对齐及退役塑形排空；编写 `MockStackSolver` 全维度测试，运行 `bash scripts/update-mbti.sh` 与 `bash scripts/ci.sh` 全绿并提交检查点。

### `M-03`：合并最新 `origin/main`、PR 合入 `main` 与干净克隆终验（状态：`已完成`）
- **可观察结果**：分支 `layout-arena-tree` 普通合并最新 `origin/main`（无 rebase）并通过本地 `bash scripts/ci.sh` 全绿，经 GitHub PR 合入 `main`（`MERGED`）；验收者在临时干净克隆的 `origin/main`（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）独立运行 `bash scripts/ci.sh` 三后端零警告全绿且确认合并提交零越界。
- **覆盖要求**：`REQ-09`（核心目标 3 终验）。
- **前置里程碑**：`M-02`。
- **退休风险**：`R-05`。
- **验收命令**：
  ```bash
  # 在 origin/main 临时干净克隆执行（DELTA_DIR=/Users/draco/Work/fluxionlab/delta）
  bash scripts/ci.sh
  ! grep -rnE '\bextern\b' src/tree
  git diff --name-only <merge_commit>^1..<merge_commit> | grep -vE '^(src/tree/|docs/layout-arena-tree/)' && exit 1 || true
  ```
- **进度量**：`remaining-milestones(down)`（`M-03` 完成后归 `0`）。
- **量反映不了的完成条件**：PR 状态为 `MERGED`、无 rebase、合并提交严格零越界、`.deps/delta` 零改动。
- **估算圈数与依据**：预计 `1` 圈（引用 `Q-02` `M-03` 实测工作者 ~3 分钟、验收者 ~2 分钟）。
- **初始步划分**：
  - **`M-03 Step 1`**：合并最新 `origin/main`、运行 `bash scripts/ci.sh`、推送 `origin layout-arena-tree`、创建并合入 PR 至 `main`，留存合入与干净克隆自查证据并交付验收者终验。

## 7. 估算与硬预算

- **估算总圈数 `C = 5`**：
  - 依据：直接引用本仓库前序同构任务 `Q-02`（`docs/layout-text-and-cache/retro.md` 终态总结）实测单位成本——工作者平均 `4.3 分钟/步`、验收者平均 `2.7 分钟/圈`、独立评审平均 `3.0 分钟/次`、运行期复评比 `0.0`、`bash scripts/ci.sh` 实测 `0.36s–2.05s`。
  - 正常路径 `3` 圈（`M-01` 1 圈 + `M-02` 1 圈 + `M-03` 1 圈），为 `M-01`（响应式生命周期）与 `M-02`（`RelayoutBoundary` 与像素对齐）各预留 `1` 圈返工缓冲，合计 `C = 5`；下一次核对点：`M-01` 验收完成（Cycle 1）后按实测调整。
- **用户硬预算（与估算分开，不可上调）**：
  - **付费验证上限**：`0 美元`（来源：Task「价值判断」；当前已用量：`0 美元`）。
  - **外部/平台限制**：仅使用纯本地内存工具链（`moon`、`node`、`git`、`gh`），严禁修改本仓库外任何文件（含只读 `.deps/delta`）。
