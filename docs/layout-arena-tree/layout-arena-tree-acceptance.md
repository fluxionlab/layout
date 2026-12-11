# 验收记录：layout-arena-tree

## 未闭合缺陷

### `DEF-01`（阻塞 · `M-01` · 实现缺陷）
- **现象**：当 `bind_children(parent_id, rx_list)` 绑定的 `parent_id` 与 `rx_list` 处于非 1:1 脱节状态时（包含四类来源：(1) 初始或前序同步中 `rx_list` 含有无效/过期/环路/重复句柄，经 `sync_children_sanitized` 过滤后 `child_count < rx_list.length`；(2) 子节点经提前手动 `remove_node` 或子 `OwnerScope::dispose()` 被卸载而 `rx_list` 尚未剔除该死句柄；(3) 外部调用 `remove_child` / `replace_child` / `append_child` / `insert_child_at` / `set_children` 修改了 `parent_id` 子链；(4) 另一父节点偷取了 `parent_id` 的子节点），随后对 `rx_list` 执行 `Reorder`（`reposition`、`swap`、`reorder` 显式 moves）或 `Splice(start, delete_count=0, ...)` 时，增量路径未检测到脱节，直接把面向 `rx_list` 原始索引空间的补丁套用到更短或已漂移的 `parent_id` 侵入式双向链表上，静默破坏子节点顺序（插错位置或错误互换存活兄弟节点）且不触发安全回退。
- **证据**：在代码检查点 `495b51ed8a0373c29862bdc8a675cda6ee47a8fc` 的干净克隆上运行 5 组对抗性复现用例全部失败（完整输出见 `docs/layout-arena-tree/evidence/cycle-1/acceptor-verify.txt`）：
  1. `repro 1`：`rx_list = [a, invalid, b]`（`parent = [a, b]`）后 `reposition(0, 1, limit=1)`，期望 `[a, b]`，实际 `[b, a]`；
  2. `repro 2`：`rx_list = [a, invalid, b, c]`（`parent = [a, b, c]`）后 `splice(2, 0, inserted=[d])`，期望 `[a, d, b, c]`，实际 `[a, b, d, c]`；
  3. `repro 3`：`rx_list = [a, b, c, d]` 经合法 `remove_node(a)` 后执行 `reposition(0, 2, limit=1)`，期望 `[b, c, d]`，实际 `[c, d, b]`；
  4. `repro 4`：`rx_list = [a, b, c, d]` 经合法 `remove_node(a)` 后执行 `swap(0, 1, limit=1)` 与 `reorder([(0, 1), (1, 0)])`，期望 `[b, c, d]`，实际 `[c, b, d]`；
  5. `repro 5`：`rx_list = [a, b, c]` 经外部 `remove_child(parent, a)` 后执行 `swap(0, 1, limit=1)`，期望 `[b, a, c]`，实际 `[c, b]`。
- **根因机制与模块**：`状态模型缺维度` · `src/tree`（`src/tree/reactive.mbt`、`src/tree/topology.mbt`）。
- **能否在任务基线上复现**：否（`src/tree/` 为本任务新建子包）。
- **阻塞判断与依据**：**阻塞（范围内）**。位于本任务为 `M-01` 新建的 `src/tree/` 中，直接违反 `REQ-04`、`D-03` 条款 2（非法句柄或外部并发改树脱节时安全回退且不破坏拓扑）及 `R-03`（提前手动 `remove_node` 与 `RxList` 5 类 `ListPatch` 高密度交错零拓扑损坏），`M-01` 恢复为 `开放`、`R-03` 暂不退休。

## 根因与范围

- **逃逸证明（`DEF-01`）**：在修复前提交 `495b51ed8a0373c29862bdc8a675cda6ee47a8fc` 的干净克隆上运行工作者声称通过的全部验收命令（`bash scripts/ci.sh` 三后端 `65/65` 通过、零警告、零 `extern`、路径隔离通过），结果全部通过——逃逸原因为**没有相关测试**：
  - `src/tree/tree_test.mbt` L456 的外部手动脱节用例之后只调用了全量 `replace_data`（`ReplaceAll`），未测试脱节后的增量 `Splice`/`SetAt`/`Reorder`；
  - `src/tree/tree_test.mbt` L563–568 的 `R-03 & REQ-08` 高密度交错压测在提前 `remove_node(target)` 后实际执行了 `all_lists[0].reposition(0, 5, limit=2)`（已静默错排子节点），但该测试未断言 `tree.children(panel)` 与 sanitized `rx_list.peek_array()` 顺序一致。
- **逃逸类别**：**B 用例不足**（验证机制本身正常，但测试维度遗漏“脱节态 × 增量补丁顺序等价性”）。
- **同类普查**：
  - **补丁侧全覆盖**：`apply_children_patches` 消费的 5 类 `ListPatch`——`Splice`（特别包含 `delete_count == 0` 插入）、`SetAt`、`Reorder` 全部 4 种形态（`Reposition`、`Swap`、`Sort` 排列、显式 `moves`，其中前 3 种中 `Reposition`/`Swap`/`Explicit` 的 `is_permutation()` 均为 `false`）、`Clear`、`ReplaceAll`；
  - **脱节源全覆盖**：(1) 初始或批内包含无效/过期/环路/重复句柄触发过滤；(2) 子节点被手动 `remove_node` 或子 `OwnerScope::dispose()` 移除；(3) 外部直接对绑定父节点调用 `append_child`/`insert_child_at`/`remove_child`/`replace_child`/`set_children`（包括长度不变仅内容/顺序变化的修改）；(4) 另一父节点或另一个 `RxList` 偷取当前父节点的子节点；(5) 上述脱节发生在 `QueueScheduler` 延迟 `flush()` 之前。
- **复现判断**：`DEF-01` 为 `M-01` 首张缺陷卡片，尚无同「机制·模块」既有卡片，未构成重复机制；但须在状态维度上一次性覆盖上述全部脱节源与全部 `ListPatch` 形态。
- **阻塞判断依据（概念 8）**：本缺陷直接位于 `M-01` 交付物 `src/tree/` 内，导致 `REQ-04` 与 `R-03` 关键不变量不成立，属于范围内阻塞缺陷。

## 下一步要达成的结果

- **所属里程碑与步**：`M-01 Step 1`（同一步修复 `DEF-01` 并补齐覆盖后重新提交 `M-01` 供 Cycle 2 验收）。
- **要成立的不变量**：
  1. **`bind_children` 脱节安全与顺序等价不变量（闭合 `DEF-01`，覆盖 `REQ-04` / `D-03` / `R-03`）**：对任意处于 `bind_children(parent_id, rx_list, scheduler?)` 绑定关系的存活父节点，每当一次 `on_change` 补丁批次处理完毕（无论同步或经 `QueueScheduler::flush()`），`tree.children(parent_id)` 必须与 `rx_list.peek_array()` 按首次出现顺序过滤掉无效/过期/环路/重复句柄后的序列**逐元素严格一致**，且双向链表前向/后向指针完全自洽；该不变量必须在全部四类脱节源（过滤脱节、提前 `remove_node` 或子 `OwnerScope::dispose()`、外部手动改树含同长度替换/重排、跨父偷取，含 `QueueScheduler` 延迟前发生脱节）与全部 5 类 `ListPatch`（`Splice` 含 `delete_count == 0`、`SetAt`、`Reorder` 含 `Reposition`/`Swap`/`Sort`/显式 moves、`Clear`、`ReplaceAll`）的任意组合下均成立。
  2. **1:1 正常路径保持 `O(|Δ|)` 与兄弟节点不重建**：当 `parent_id` 与 `rx_list` 处于 1:1 精确同步态时（含经安全回退恢复为全合法无过滤后的后续更新，以及 `QueueScheduler` 正常延迟多步重放），`Splice`/`SetAt`/`Reorder`/`Clear` 仍走增量路径，绝不销毁或重建未受影响的兄弟节点，且不破坏其样式/文本绑定。
  3. **既有 `M-01` 不变量不得退化（`REQ-01`、`REQ-02`、`REQ-03`、`REQ-08`、`REQ-09`）**：Arena 代数句柄无环拓扑、`OwnerScope` 自动/显式挂靠与已销毁/销毁中零分配拒绝、`bind_style`/`bind_text` 相等短路与三路径幂等释放、`RetainedDiagnostics` 与 `@delta.Runtime::diagnostics()` 双归零、`MeasureCache` 独立排空三重归零、子包强隔离与零 `extern` 全部保持成立。
- **输入范围**：
  - 先建立覆盖 `DEF-01` 全部 5 组复现场景的先红后绿测试，并扩展至脱节源 × 5 类 `ListPatch` 完整矩阵（包含：过滤后 `reposition`/`swap`/`splice`/`explicit reorder`；提前 `remove_node` 与子 `OwnerScope::dispose()` 后 `reposition`/`swap`/`splice`/`explicit reorder`；外部 `remove_child`/`replace_child`（同长度脱节）/`append_child`（跨父偷取）后 `swap`/`splice`；`QueueScheduler` 延迟队列期间脱节后 `flush()`；以及脱节恢复 1:1 同步后的后续增量操作）；
  - 在 `R-03 & REQ-08` 高密度交错压测中增加 `tree.children(panel)` 与 sanitized `rx_list.peek_array()` 的顺序等价断言与双链一致性检查。
- **判定标准与完成条件**：
  - 新增与既有测试在 `native` / `js` / `wasm-gc` 三后端经 `bash scripts/ci.sh` 100% 通过、零警告、`.mbti` 零漂移；
  - 静态隔离门禁（零 `extern`、仅改动 `src/tree/` 与 `docs/layout-arena-tree/`、`.deps/delta` 零改动）全部通过；
  - 提交并推送检查点至 `origin layout-arena-tree`，更新「工作者提案」并将 `M-01` 重新标为 `待审`。
- **下一圈（Cycle 2）可二元判定的预期**：
  1. **推进预期 1**：`DEF-01` 彻底闭合——干净克隆上全部 5 组原复现场景及扩展脱节矩阵测试（含 `R-03` 高密度压测顺序断言）全部通过，且 1:1 正常路径继续保持 `O(|Δ|)` 增量与兄弟节点零重建。
  2. **推进预期 2**：`M-01` 全部门禁命令（`bash scripts/ci.sh` 三后端全绿零警告、零 `extern`、路径隔离与 `.deps/delta` 零改动）通过，无新阻塞缺陷，`M-01` 标为 `已完成` 并退休 `R-03`（`remaining-milestones` 降至 `2`）。
  3. **预计投入**：工作者续用修复与补测约 `2–4 分钟`，Cycle 2 验收者干净克隆复验约 `2–3 分钟`。

## 门禁

- **当前应红（修前必红，修后必绿）**：`DEF-01` 的 5 组脱节增量同步复现场景（`docs/layout-arena-tree/evidence/cycle-1/acceptor-verify.txt`）。
- **完成应绿（`M-01` 重新标 `待审` 时须全绿）**：
  ```bash
  bash scripts/ci.sh
  ! grep -rnE '\bextern\b' src/tree
  git diff --name-only ec7f8eb..HEAD | grep -vE '^(src/tree/|docs/layout-arena-tree/)' && exit 1 || true
  ```
- **不得退化**：基线 `54/54` 测试与 `M-01` 既有 `11/11` 测试在 `native` / `js` / `wasm-gc` 三后端全部通过，`.deps/delta` 零改动。

## 工作者提案

- **检查点提交**：`04345415addc4a4fef6e68b8ee0011d10d4f846e`（`fix(tree): track children_synced state on NodeSlot to prevent desynced ListPatch corruption (DEF-01)`），已推送 `origin layout-arena-tree`。
- **本步完成了什么（先红后绿修复 `DEF-01`）**：
  1. **先红复现**：在未改产品代码前先向 `src/tree/tree_test.mbt` 加入覆盖 `DEF-01` 全部 5 组复现场景的测试、`4 类脱节源（含 QueueScheduler 延迟前脱节）× 5 类 ListPatch` 完整矩阵测试，以及 `R-03 & REQ-08` 高密度压测中 `tree.children(panel)` 与 sanitized `rx_list.peek_array()` 的顺序等价断言；运行 `moon test --target native ./src/tree` 确认 3 个测试全部如期失败（证据：`docs/layout-arena-tree/evidence/cycle-2/def01-red.txt`）。
  2. **结构性状态模型修复（补齐 `children_synced : Bool` 维度）**：
     - 在 `src/tree/slot.mbt` 为 `NodeSlot` 引入 `mut children_synced : Bool`（表示绑定父节点当前侵入式双链与 `rx_list` 是否严格 1:1 同步）；
     - 在 `src/tree/topology.mbt` 的全部底层拓扑写原语（`detach_from_parent_idx`、`link_before_idx`、`replace_in_place_idx`、`apply_validated_children_idx`）统一将受影响父节点的 `children_synced` 置为 `false`（以单点不变量自动覆盖全部外部改树含同长度替换/重排、提前 `remove_node` / 子 `OwnerScope::dispose()` 及跨父偷取）；令 `sync_children_sanitized` 返回 `Bool`（仅当零过滤即 `filtered.length() == items.length()` 时为 `true`），并新增 `apply_replace_all_patch`；
     - 在 `src/tree/reactive.mbt` 的 `bind_children`、`unbind_children` 与 `apply_children_patches` 确立唯一置 `true` 权限：进入 `apply_children_patches` 时若 `!children_synced` 直接经 `sync_children_sanitized(parent_id, rx_list.peek_array())` 同步并更新 `children_synced` 后返回；处于 1:1 同步态时走 `O(|Δ|)` 增量路径，批内任一补丁失败则立即回退 `sync_children_sanitized` 并更新 `children_synced` 后返回；恢复全合法无过滤后 `children_synced` 自动恢复为 `true`，无缝回到 `O(|Δ|)` 增量路径。
  3. **白盒状态与链表一致性补测**：在 `src/tree/tree_wbtest.mbt` 新增白盒测试，验证 1:1 正常路径下 `children_synced` 始终保持 `true`、四类脱节源全部即时置 `false`、恢复后重回 `true` 且每一步双向链表前/后指针完全自洽。
  4. **全量自查与门禁**：`bash scripts/update-mbti.sh`（公开 `.mbti` 零变动）、`bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 三后端全部 `68/68` 通过零警告、`src/tree/` 零 `extern`、路径隔离校验通过、`.deps/delta` 零改动；现将 `M-01` 重新标为 `待审`。
- **实际投入**：约 `3 分钟`（处于预计 `2–4 分钟` 内）。
- **对照预期的完成情况**：
  - 推进预期 1（闭合 `DEF-01`，5 组原复现、扩展脱节矩阵、`R-03` 压测顺序断言及 1:1 `O(|Δ|)` 增量路径全部通过）：已达成（证据：`docs/layout-arena-tree/evidence/cycle-2/def01-red.txt`、`docs/layout-arena-tree/evidence/cycle-2/ci.txt`）。
  - 推进预期 2（`M-01` 全部门禁命令三后端零警告全绿、零 `extern`、路径隔离与 `.deps/delta` 零改动）：已达成（证据：`docs/layout-arena-tree/evidence/cycle-2/ci.txt`、`docs/layout-arena-tree/evidence/cycle-2/isolation-check.txt`）。
- **进度量的本步值及来源**：待 Cycle 2 验收者独立复验确认（若通过 `M-01` 并退休 `R-03`，`remaining-milestones` 将由 `3` 降至 `2`）。
- **下一步提案及理由**：若 Cycle 2 验收通过 `M-01`，推进至 `M-02 Step 1`（实现 `RelayoutBoundary` 截断与 `dirty_roots` 祖先支配队列、多槽位 `LayoutCache`、`Display::None` 集中隐藏清理、开放 `ChildSolver`/`LayoutContext` 与 `compute_incremental` 高分屏对齐及延迟退役塑形提交引擎）。
- **复评或换量提案**：无。
- **向主 agent 提过的问题及得到的回答**：无。
