# 验收记录：layout-arena-tree

## 未闭合缺陷

无（首次立项评审 `d1` 刚通过，尚未进入实现圈）。

## 根因与范围

无（尚无实现缺陷或逃逸记录）。

## 下一步要达成的结果

- **所属里程碑与步**：`M-01 Step 1`（竖切片——Arena 无环拓扑、`@delta` 响应式绑定与诊断底座）。
- **要成立的不变量**：
  1. **Arena 代数句柄与无环拓扑（`REQ-01`）**：基于 `@geom.NodeIdAllocator` 管理 `LayoutNodeId`，节点间无对象双向强引用环；提供 `create_node`、`remove_node`（迭代卸载整棵子树）、`append_child`、`insert_child_at`、`remove_child`、`replace_child`、`set_children` 及只读查询与 `user_tag : UInt64` 维护；挂载操作拒绝自环与任意深度祖先环，过期/无效代数句柄安全返回 `false` / `None` 且不损坏拓扑。
  2. **`OwnerScope` 生命周期挂靠（`REQ-02`）**：`create_node` 支持自动挂靠活跃 `current_scope` 或显式传入 `OwnerScope`；传入已销毁或正在销毁的 `OwnerScope` 时安全返回无效句柄，零槽位分配、零清理注册、零泄漏。
  3. **闭包读取式 `bind_style` / `bind_text`（`REQ-03`）**：统一接受可追踪读取闭包（兼容 `Atom`、`Computed` 与内联派生表达式）及可选 `scheduler? : &@delta.Scheduler`；新旧值相等时短路不标脏；重复绑定、提前手动 `remove_node` 与外层 `OwnerScope::dispose()` 三条路径均幂等释放底层 `@delta.EffectHandle`，不泄漏亦不重复扣减计数。
  4. **`bind_children` 与 5 类 `ListPatch` `O(|Δ|)` 同步（`REQ-04`）**：消费 `Splice`、`SetAt`、`Reorder`（覆盖 `Reposition`/`Swap`/`Sort`/显式 moves）、`Clear`、`ReplaceAll` 增量同步子节点拓扑，未受影响兄弟节点不被销毁或重建；非法/环路/重复句柄或外部并发改树脱节时安全回退且不破坏拓扑；三条清理路径均幂等释放 `@delta.PatchSubscription`。
  5. **诊断归零与退役塑形独立排空（`REQ-08`）**：`RetainedDiagnostics` 实时准确反映 `active_nodes`、`active_style_bindings`、`active_text_bindings`、`active_children_bindings`、`cached_measure_entries`、`active_shaped_texts` 与 `is_clean()`；在嵌套 `OwnerScope` 提前手动 `remove_node` 与 `scope.dispose()` 高密度交错路径下，达成 `tree.diagnostics().is_clean()` 与 `rt.diagnostics().is_clean()` 双归零（并为 `M-02` 备好退役 `ShapedTextId` 独立排空入口）。
  6. **强隔离、纯 MoonBit 与接口同步（`REQ-09`）**：全部新增/修改代码严格限定在 `src/tree/`（文档在 `docs/layout-arena-tree/`），`src/tree/moon.pkg` 仅依赖 `delta`/`geom`/`style`/`text`，零 `extern`，`bash scripts/update-mbti.sh` 同步并纳入 Git 跟踪 `src/tree/pkg.generated.mbti`，上游 `.deps/delta` 零改动。
- **输入范围**：`src/tree/` 完整黑盒与白盒确定性测试套件，覆盖正常操作、自环/深层祖先环、过期代数句柄、已销毁/销毁中 `OwnerScope`、相等短路、`QueueScheduler`、5 类 `ListPatch`（含全形态 `Reorder` 与脱节回退）、以及嵌套 `OwnerScope` + 提前手动 `remove_node` + 重复绑定混合压测。
- **判定标准与完成条件**：
  - `M-01` 全部验收命令在 `native` / `js` / `wasm-gc` 三后端零警告全绿通过，且完成自查并留下检查点提交（推送 `origin layout-arena-tree`）与「工作者提案」，可将 `M-01` 标为 `待审` 交由验收者独立复验并退休 `R-03`。
- **下一圈（Cycle 1）可二元判定的预期**：
  1. **推进预期 1**：`src/tree/` 完成 `M-01` 全部功能与测试（含 5 类 `ListPatch`、`OwnerScope` 已销毁/销毁中拒绝、嵌套混合销毁双归零），经 `bash scripts/update-mbti.sh` 同步 `src/tree/pkg.generated.mbti` 后，`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部通过且零警告。
  2. **推进预期 2**：`M-01` 验收命令中的静态隔离校验全部通过（`src/tree/` 零 `extern`、`git diff --name-only ec7f8eb..HEAD` 无越界路径、`src/tree/moon.pkg` 仅依赖 `delta`/`geom`/`style`/`text`），`R-03` 具备退休证据。
  3. **预计投入**：工作者约 `4–6 分钟`（参考 `Q-02` `M-01` 实测 `4.3 分钟/步`），随后 Cycle 1 验收者约 `2.5–4 分钟`。

## 门禁

- **当前应红（尚未建立 `src/tree/`）**：无既有失败；新建 `src/tree/` 前 `M-01` 测试不存在。
- **完成应绿（`M-01` 标 `待审` 时须全绿）**：
  ```bash
  bash scripts/ci.sh
  ! grep -rnE '\bextern\b' src/tree
  git diff --name-only ec7f8eb..HEAD | grep -vE '^(src/tree/|docs/layout-arena-tree/)' && exit 1 || true
  ```
- **不得退化**：基线 `src/geom`、`src/style`、`src/text`、`src/wire`、根包 `src/` 与 `README.mbt.md` 原有 `54/54` 测试在三后端保持全绿，`.deps/delta` 零改动。

## 工作者提案

- **检查点提交**：`495b51ed8a0373c29862bdc8a675cda6ee47a8fc`（`feat(tree): implement M-01 Arena topology, @delta reactive bindings, and diagnostics`），已同步 `src/tree/pkg.generated.mbti` 并推送 `origin layout-arena-tree`。
- **本步完成了什么**：
  1. 建立独立子包 `src/tree/`（`src/tree/moon.pkg` 仅依赖 `fluxionlab/delta`、`fluxionlab/layout/geom`、`fluxionlab/layout/style`、`fluxionlab/layout/text`；零 `extern`）：
     - `src/tree/diagnostics.mbt`：`RetainedDiagnostics` 与 `is_clean()`；
     - `src/tree/slot.mbt`：侵入式 `Int32` 双向链表槽位 `NodeSlot`（零对象双向强引用环）；
     - `src/tree/tree.mbt`：`LayoutTree` 生命周期（`create_node`/`create_text_node` 自动挂靠 `current_scope` 或显式 `OwnerScope` 并拦截已销毁与销毁中 scope、显式栈迭代子树 `remove_node`、样式/文本值相等短路、`drain_retired_shaped_texts` / `release_retired_shaped_texts` 与 `diagnostics`）；
     - `src/tree/topology.mbt`：无环校验与侵入式拓扑操作（`append_child`/`insert_child_at`/`remove_child`/`replace_child`/`set_children` 与只读查询），以及 5 类 `ListPatch` 增量同步（`Splice`/`SetAt`/`Reorder` 含 `O(1)` `Reposition`/`Swap` 与局部 `affected_range` 重连/`Clear`/`ReplaceAll`）和脱节/非法输入安全回退；
     - `src/tree/reactive.mbt`：`without_owner` 单所有权 `bind_style`/`bind_text`/`bind_children`（闭包读取、可选 `scheduler`、重复绑定/手动移除/`OwnerScope::dispose` 三路径幂等释放、初始同步自移除安全清理、`N-02` 批次中途回退即刻 `break`）。
  2. 编写 11 组确定性黑盒/白盒测试（`src/tree/tree_test.mbt` 7 组 + `src/tree/tree_wbtest.mbt` 4 组），覆盖 `REQ-01`、`REQ-02`、`REQ-03`、`REQ-04`、`REQ-08` 与 `R-03`（含 1,200 深链迭代移除、过期句柄全接口拒绝、销毁中/已销毁 `OwnerScope` 零分配拒绝、值相等短路不标脏、5 类 `ListPatch` 双向链表指针一致与跨父偷取、衍生 `RxList`、批次中途回退、`remove_node` cleanup 重入、嵌套 3 层 `OwnerScope` 混合提前手动移除双归零及 `MeasureCache` 三重归零）。
  3. 自查通过：补充测试覆盖 `unbind`/`remove_node` 后读者闭包停止执行、跨父偷取双亲链表一致性、`replace_child` 同父兄弟替换、衍生 `filter` `RxList` 及 `TrackContext::on_cleanup` 重入安全；`M-01` 全部验收命令（`bash scripts/ci.sh` 三后端 `65/65` 全绿零警告、`src/tree/` 零 `extern`、路径隔离校验、`.deps/delta` 零改动）均已通过，现将 `M-01` 标为 `待审` 交验收者独立核验。
- **实际投入**：约 `5 分钟`（处于预计 `4–6 分钟` 内）。
- **对照预期的完成情况**：
  - 推进预期 1（完成 `M-01` 全部功能与测试，同步 `.mbti` 后 `bash scripts/ci.sh` 三后端全绿零警告）：已达成（`native`/`js`/`wasm-gc` 均 `65/65` 通过，0 警告；证据：`docs/layout-arena-tree/evidence/cycle-1/ci.txt`）。
  - 推进预期 2（零 `extern`、路径隔离无越界、`moon.pkg` 仅依赖 4 包、`R-03` 具备退休证据）：已达成（证据：`docs/layout-arena-tree/evidence/cycle-1/isolation-check.txt` 与 `R-03 & REQ-08` 高密度交错双归零测试）。
- **进度量的本步值及来源**：待验收者独立复验确认（当前未完里程碑实测基线为 `3`，若验收者通过 `M-01` 将降至 `2` 并退休 `R-03`）。
- **下一步提案及理由**：若 Cycle 1 验收通过 `M-01`，推进至 `M-02 Step 1`（实现 `RelayoutBoundary` 截断与 `dirty_roots` 祖先支配队列、多槽位 `LayoutCache`、`Display::None` 集中隐藏清理、开放 `ChildSolver`/`LayoutContext` 与 `compute_incremental` 高分屏对齐及延迟退役塑形提交引擎）。
- **复评或换量提案**：无（`D-01..D-03` 全部成立，估算与进度量准确）。
- **向主 agent 提过的问题及得到的回答**：无。
