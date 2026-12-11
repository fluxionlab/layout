# 验收记录：layout-arena-tree

## 未闭合缺陷

无（`M-01` 已于 Cycle 2 验收通过并标记为 `已完成`，`DEF-01` 已在提交 `04345415addc4a4fef6e68b8ee0011d10d4f846e` 闭合且 `R-03` 已退休；当前进入 `M-02`，无未闭合阻塞缺陷）。

## 根因与范围

- **Cycle 2 复验结论（`M-01` `接受`）**：
  - 在最后代码提交 `04345415addc4a4fef6e68b8ee0011d10d4f846e` 的独立干净克隆上，一次性运行 `M-01` 全部门禁：`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 `68/68` 通过、零警告、`.mbti` 零漂移；`src/tree/` 零 `extern`；`git diff --name-only ec7f8eb..04345415addc4a4fef6e68b8ee0011d10d4f846e` 严格限于 `src/tree/` 与 `docs/layout-arena-tree/`；`src/tree/moon.pkg` 仅依赖 `fluxionlab/delta` / `geom` / `style` / `text`；`.deps/delta` 零改动。
  - 核实先红证据 `docs/layout-arena-tree/evidence/cycle-2/def01-red.txt`（修前 3 组 `DEF-01` 测试均失败）与修后三后端全绿；额外在临时干净克隆上运行 6 组独立对抗探针（`RxList` 内 ABA 槽位复用、`QueueScheduler` 延迟前卸载未挂载节点、外部同长度 `append_child` 重排、`QueueScheduler` 并发跨父偷取、`RxList` 提前 `dispose` 与重入 ABA `bind_style`），在 `native` / `js` / `wasm-gc` 全部 `15/15` 通过。
  - 完整核验证据见 `docs/layout-arena-tree/evidence/cycle-2/acceptor-verify.txt`；`DEF-01` 闭合、`R-03` 退休、`M-01` 标为 `已完成`，无新阻塞缺陷。

## 下一步要达成的结果

- **所属里程碑与步**：`M-02 Step 1`（`RelayoutBoundary` 局部重排、多槽位 `LayoutCache`、开放 `ChildSolver` 分派与保序 `LayoutPatch` 提交引擎；退休 `R-04`）。
- **要成立的不变量**：
  1. **`RelayoutBoundary` 截断、自身/后代变脏分离与 `dirty_roots` 祖先支配去重（`REQ-05`、`D-04`）**：
     - 严格区分自身样式变脏与后代/文本变脏：边界自身样式变化不得在自身截断，必须向父容器传播；非 `RelayoutBoundary` 节点变化必须继续向上传播至最近合法边界或根节点；
     - 1,000+ 节点树中位于 `RelayoutBoundary` 内部的单个文本或样式 `Atom` 变更，增量重排仅访问局部边界子树，满足 `stats.visited_nodes < 20`；
     - 静态无变更帧重跑满足 `stats.visited_nodes == 0` 且 `patches.length() == 0`；
     - 嵌套 `RelayoutBoundary` 同时标脏时，外层祖先边界支配并跳过下层冗余边界，避免对同一子树重复求解；候选项若在入队后丧失边界资格（或处于 `Display::None` 祖先 / 游离孤子树下），须安全提升或跳过，不残留陈旧缓存。
  2. **多槽位 `LayoutCache`、集中式 `Display::None` 清理、叶节点文本缓存与开放 `ChildSolver` 分派（`REQ-06`、`D-05`）**：
     - 公开 `RunMode` / `SizingMode` / `LayoutInput` / `LayoutOutput`（无 `NaN`、满足 `Eq + Hash`）/ `SolverStats` / `ComputeResult` / `pub(open) trait ChildSolver` / `LayoutContext`，不引入对 `flex`/`grid` 的任何依赖；
     - `ComputeSize` 探测与 `PerformLayout` 终排命中节点级多槽位 `LayoutCache` 并正确累加 `stats.layout_cache_hits`，且 `ComputeSize` 不污染已提交外框与 `RelayoutBoundary` 基准输入；
     - `Display::None` 节点零尺寸短路（不调用 `ChildSolver` 与 `TextMeasurer`）；即使容器求解器跳过 `Display::None` 直接子节点，原已提交子树也必须被集中隐藏清理（发射 `Remove`、释放采纳 `ShapedTextId` 并清空其 `LayoutCache`）；`Display::None -> Flex` 恢复后不得命中陈旧缓存，必须重算并重新发射 `Upsert` 与有效 `ShapedTextId`；
     - 文本叶节点经 `@text.MeasureCache` 测量（`stats.text_measure_calls` 精确反映真实未命中测量次数）并在 `PerformLayout` 采纳 `ShapedTextId`；文本叶转为容器（追加子节点）或 `clear_text` 后的 `PerformLayout` 必须释放旧采纳 `ShapedTextId`，且同帧探测淘汰后被终排采纳的 `ShapedTextId` 不得早释。
  3. **保序增量 `LayoutPatch` 提交、隐藏/切根清理、高分屏 `scale_factor` 对齐与退役塑形排空（`REQ-07`、`REQ-08`、`D-06`）**：
     - 游离已提交节点、将可见已提交节点重挂入已隐藏 `Display::None` 容器、以及切换 `root_id` 导致旧根子树不可见时，均须发射对应 `Remove`、清空 `LayoutCache` 并释放采纳 `ShapedTextId`（ABA 槽位复用安全，不得误隐藏新节点）；
     - 同帧内瞬态创建并移除的节点自动抵消、零 Patch 输出；同帧删除旧节点后复用槽位创建新节点及任意混合变更帧，输出必须严格满足全部 `LayoutPatch::Remove` 排在全部 `LayoutPatch::Upsert` 之前；仅对最终（对齐后）`LayoutFrame` 相对上一提交帧发生实质变化的节点发射 `Upsert`；
     - 可选 `scale_factor : Double?` 经正有限规范化（`None`/`NaN`/`±Inf`/`<= 0.0` 一律归一为 `None`）；`1.25x` / `1.5x` / `2.0x` 下相邻兄弟累积边缘像素对齐无裂缝；跨帧切换 `scale_factor`（`None <-> Some(sf)`、`Some(1.0) -> Some(1.5)`、`Some(NaN)`）与同 `scale_factor` 下干净缓存子节点发生位置平移时，均须刷新 `committed_frame` 且与全树冷排逐字段一致，同时保持零冗余 `ChildSolver`/`TextMeasurer` 调用；
     - `compute_incremental` 末尾自动排空并回调 `measurer.release(id)` 释放全部退役 `ShapedTextId`；嵌套 `OwnerScope` 提前手动 `remove_node` 与 `scope.dispose()` 混合路径下（配合独立排空）严格达成 `tree.diagnostics().is_clean()`、`rt.diagnostics().is_clean()` 与 `measurer.active_shaped_count() == 0` 三重归零。
  4. **强隔离、零 `extern` 与既有 `M-01` 不变量不得退化（`REQ-09`）**：
     - 所有新增与修改严格限定在 `src/tree/` 与 `docs/layout-arena-tree/`；`src/tree/moon.pkg` 仅依赖 `fluxionlab/delta` / `geom` / `style` / `text`；`src/tree/` 零 `extern`；经 `bash scripts/update-mbti.sh` 同步 `src/tree/pkg.generated.mbti`；`M-01` 既有全部测试零退化。
- **输入范围**：
  - 使用包内测试桩 `MockStackSolver` 与 `@text.VirtualTextMeasurer` 覆盖：`M-02` 全部完成条件（1,000+ 节点树单点 `Atom` 修改 `visited_nodes < 20`、静态重跑 `0`、嵌套边界支配、非边界与边界自身样式变更传播、两趟 `ComputeSize`/`PerformLayout` `LayoutCache` 命中、`Display::None` 隐藏与恢复、已提交节点重挂入隐藏容器、切根清理、同帧瞬态增删抵消、同帧删后复用 ABA、`Remove` 先于 `Upsert`、`1.25x`/`1.5x`/`2.0x` 跨帧切换与位移重对齐同冷排逐字段比对、同帧探测淘汰后采纳零早释、文本叶转容器/`clear_text` 释放、以及嵌套 `OwnerScope` 混合销毁三重归零压测）。
- **判定标准与完成条件**：
  - 上述全维度测试在 `native` / `js` / `wasm-gc` 三后端经 `bash scripts/ci.sh` 100% 通过、零警告、`.mbti` 零漂移；
  - 静态隔离门禁（零 `extern`、仅改动 `src/tree/` 与 `docs/layout-arena-tree/`、`.deps/delta` 零改动）全部通过；
  - 提交并推送检查点至 `origin layout-arena-tree`，更新「工作者提案」并将 `M-02` 标为 `待审`。
- **下一圈（Cycle 3）可二元判定的预期**：
  1. **推进预期 1**：`src/tree/` 完整交付 `M-02` 增量布局引擎与 `MockStackSolver` 全维度测试（1,000+ 节点边界内编辑 `visited_nodes < 20`、静态重跑 `0`、缓存命中、`Display::None`/隐藏重挂/切根清理、保序 `Remove`-先于-`Upsert`、`scale_factor` 全路径冷暖一致与三重归零），在干净克隆上 `bash scripts/ci.sh` 三后端全绿零警告、`.mbti` 零漂移。
  2. **推进预期 2**：静态隔离门禁（零 `extern`、路径隔离、4 包依赖边界、`.deps/delta` 零改动）全部通过，对抗性审查无阻塞实现缺陷，`M-02` 标为 `已完成` 并退休 `R-04`（`remaining-milestones` 降至 `1`）。
  3. **预计投入**：工作者实现与测试约 `5–8 分钟`，Cycle 3 验收者干净克隆复验约 `3–5 分钟`。

## 门禁

- **当前应红（尚未实现，完成后必绿）**：`M-02` `RelayoutBoundary` 1,000+ 节点复杂度、多槽位 `LayoutCache`、开放 `ChildSolver`、`Display::None` 清理、高分屏 `scale_factor` 重对齐与保序 `LayoutPatch` 提交测试套件。
- **完成应绿（`M-02` 标 `待审` 时须全绿）**：
  ```bash
  bash scripts/ci.sh
  ! grep -rnE '\bextern\b' src/tree
  git diff --name-only ec7f8eb..HEAD | grep -vE '^(src/tree/|docs/layout-arena-tree/)' && exit 1 || true
  ```
- **不得退化**：基线 `54/54` 测试与 `M-01` 既有 `14/14` 测试（共 `68/68`）在 `native` / `js` / `wasm-gc` 三后端全部通过，`.deps/delta` 零改动。

## 工作者提案

- **本步做了什么（`M-02 Step 1`，代码检查点提交 `6847c979d3621472dda0f50088a795539535d0eb`）**：
  1. **节点级多槽位 `LayoutCache` 与 NaN-free 约束协议（`src/tree/layout_cache.mbt`）**：实现 `RunMode`（`ComputeSize`/`PerformLayout`）、`SizingMode`（`ContentSize`/`InherentSize`）、经非负/有限规范化保证无 `NaN` 且满足 `Eq + Hash` 的 `LayoutInput` 与 `LayoutOutput`，以及每节点 `1` 个 `PerformLayout` 终排槽 + 最多 `9` 个 LRU `ComputeSize` 探测槽的 `LayoutCache`（`ComputeSize` 可复用同参数 `final_entry`，`PerformLayout` 永不误命中 `ComputeSize` 探测槽）。
  2. **开放递归 `ChildSolver` 分派、集中 `Display::None` 与叶节点 `MeasureCache` 测量（`src/tree/solver.mbt`）**：公开 `SolverStats`、`ComputeResult`、`pub(open) trait ChildSolver` 与栈期零循环引用的 `LayoutContext`（`style`/侵入式子迭代/`measure_text`/`compute_child`/`set_child_position`/`set_node_edges`）；`ComputeSize` 模式下自动守卫 `set_child_position`/`set_node_edges` 与提交态字段防污染（`N-01`）；在 `tree` 层集中处理 `Display::None` 零尺寸短路与容器后扫描子树隐藏清理（即使容器求解器跳过 `Display::None` 子项亦零残留）、叶节点盒模型 `padding`/`border`/可用空间解析与 `@text.MeasureCache` 测量/采纳（按 `cache_misses` 精确累加 `stats.text_measure_calls`），并在文本叶转容器或 `clear_text` 后的 `PerformLayout` 调用 `clear_all()` 释放旧采纳 `ShapedTextId`（`B-03(2)`）。
  3. **`RelayoutBoundary` 局部重排、`dirty_roots` 祖先支配队列与保序高分屏 `compute_incremental` 引擎（`src/tree/engine.mbt`、`src/tree/slot.mbt`、`src/tree/tree.mbt`、`src/tree/topology.mbt`）**：
     - 严格分离自身样式变脏（不截断）与后代/文本变脏（在 `RelayoutBoundary` 截断并去重入队 `dirty_roots`），并引入 `dirty_propagated_epoch` 防止自定义求解器跳过子树后跨帧漏传播；`dirty_roots` 消费前完成可达性/可见性校验、失格边界向上提升并清理提升路径 `LayoutCache`（`N-04`）及祖先支配过滤；
     - `hide_subtree_except_idx` 迭代清空隐藏子树全部 `LayoutCache`、脏位、提交框与 `MeasureCache`（`B-02(1)`），支持切根清理（对子孙切根跳过新根分支避免冗余 `Remove+Upsert`，`B-02(3)`/`N-06`）与带代数 `detached_committed` 可见性含 `Display::None` 祖先检查（`B-02(2)`/`N-03`）；
     - `scale_factor` 经 `@geom.try_positive_finite` 规范化，跨帧切换在干净缓存树上强制全树重对齐（零冗余 `ChildSolver`/`TextMeasurer` 调用，`B-01`），同 `scale_factor` 帧按子节点 `last_parent_origin != child_origin` 局部轻量重对齐平移的干净子树（`N-06`）；
     - 同帧瞬态增删自动抵消、同帧删后槽位复用 ABA 安全、严格保证全部 `Remove` 排在全部 `Upsert` 之前，并在 `compute_incremental` 末尾延迟排空 `MeasureCache` 待退役账本回调 `measurer.release(id)`（保留同帧先淘汰后采纳的 `retain` 撤销保护，`B-03(1)`）。
  4. **全维度黑盒/白盒测试与 `.mbti` 同步（`src/tree/engine_test.mbt`、`src/tree/engine_wbtest.mbt`、`src/tree/pkg.generated.mbti`）**：使用包内轻量 `MockStackSolver`、自定义 `ReusingProbeMeasurer` / `EvictingProbeSolver` 与 `@text.VirtualTextMeasurer` 新增 12 组测试（`src/tree` 共 `26` 组、全仓共 `80` 组），覆盖 1,101 节点单 `Atom` 编辑 `visited_nodes < 20`、静态重跑 `0`、嵌套边界支配与 `AlignItems::Baseline` 排除、两趟 `LayoutCache` 命中、`Display::None` 隐藏/恢复/隐藏容器重挂/切根、同帧增删抵消与槽位复用 ABA 保序、`1.25x`/`1.5x`/`2.0x` 跨帧切换与平移冷暖逐字段一致、探测淘汰后采纳零早释与文本叶转容器/`clear_text` 释放、嵌套 `OwnerScope` 混合销毁三重归零压测、以及白盒 `LayoutCache` LRU / `N-01` / `N-03` / `N-04` / 跨帧跳过子树重传播测试。
- **实际投入**：约 `8 分钟`（纯本地内存执行，付费验证用量 `0 美元`）。
- **对照预期的完成情况**：
  - 全部 `M-02` 完成条件与门禁已自检通过：`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 `80/80` 通过、零警告、`.mbti` 零漂移（证据：`docs/layout-arena-tree/evidence/cycle-3/ci.txt`）；
  - 静态隔离门禁全通过：`src/tree/` 零 `extern`、`git diff --name-only ec7f8eb..HEAD` 严格限于 `src/tree/` 与 `docs/layout-arena-tree/`、`src/tree/moon.pkg` 仅依赖 `delta`/`geom`/`style`/`text`、`.deps/delta` 零改动（证据：`docs/layout-arena-tree/evidence/cycle-3/isolation-check.txt`）；
  - 已将 `M-02` 标为 `待审`，待 Cycle 3 验收者在干净克隆上独立复验并裁定。
- **进度量的本步值及来源**：`remaining-milestones(down)` 当前由验收者维持 `2`（`M-02` 已标 `待审`，若 Cycle 3 验收通过并退休 `R-04`，将由验收者更新为 `1`）；来源：`docs/layout-arena-tree/layout-arena-tree.md` 状态头及 `evidence/cycle-3/ci.txt`。
- **下一步提案及理由**：建议 Cycle 3 验收者在提交 `6847c979d3621472dda0f50088a795539535d0eb` 的独立干净克隆上复验 `M-02` 全部验收命令、契约 `C-02` 与 `R-04` 退休条件；通过后将 `M-02` 标为 `已完成`、退休 `R-04` 并推进 `next-step` 至 `M-03 Step 1`（合并最新 `origin/main`、PR 合入 `main` 与干净克隆终验）。
- **复评或换量提案**：无（当前设计决定 `D-01..D-06` 均一次落地无证伪，进度量与估算 `C = 5` 保持准确）。
- **向主 agent 提过的问题及得到的回答**：无（Task、设计与 `B-01..B-03`/`N-01..N-06` 规范完备，无未决歧义）。
