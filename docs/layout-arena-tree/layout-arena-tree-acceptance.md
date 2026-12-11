# 验收记录：layout-arena-tree

## 未闭合缺陷

### `DEF-02`（阻塞 · 范围内）：祖先重算（`need_full_root_solve` 或外层 `RelayoutBoundary` 支配）在经过干净缓存中间容器时静默丢弃下层脏 `RelayoutBoundary`

- **现象**：当已入队 `dirty_roots` 的脏 `RelayoutBoundary` 节点 `b` 与本帧重算的祖先（`root_id` 或外层 `RelayoutBoundary` `outer_b`）之间存在至少一层干净且命中 `LayoutCache` 的中间容器 `mid` 时，`compute_incremental` 会静默跳过并永久丢失 `b` 子树的重排、文本测量与 `LayoutPatch::Upsert`（且因 `dirty_roots` 已被清空，`b` 残留在脏态却不再于后续帧求解）。5 组独立对抗复现全部失败（`5/5`）：
  1. `root` 侧兄弟样式变更（`need_full_root_solve`）与 `mid` 下 `RelayoutBoundary` 文本变更同帧并发；
  2. 嵌套 `RelayoutBoundary`（`outer_b -> mid -> inner_b -> leaf`）同时标脏（Phase B 祖先支配误跳过 `inner_b`）；
  3. 根视口尺寸变更（`root_input_changed` 触发 `need_full_root_solve`）且干净 `mid` 接收相同 `LayoutInput` 命中缓存；
  4. `1.5x` 高分屏下同帧平移干净 `mid` 并修改 `mid` 内 `RelayoutBoundary` 文本；
  5. 切根放大（`sub_root -> outer`，`root_changed` 触发 `need_full_root_solve` 且 `sub_root` 命中缓存）同时 `sub_root` 内 `RelayoutBoundary` 标脏。
- **阻塞判断与依据**：**阻塞（范围内）**。依据（概念 8）：直接违反核心目标 2、`REQ-05`（`RelayoutBoundary` 截断与 `dirty_roots` 祖先支配队列正确性）、`REQ-07`（增量结果与冷排几何一致及退役 `ShapedTextId` 释放）以及 `M-02` 完成条件与 `R-04` 退休条件，且由本任务 `M-02` 新建产品代码 `src/tree/engine.mbt` 引入。
- **当前失败证据**：
  - 独立干净克隆（提交 `6847c979d3621472dda0f50088a795539535d0eb`）5/5 失败输出：`docs/layout-arena-tree/evidence/cycle-3/acceptor-verify.txt`（第 6 节：`repro 1` `0 != 1`、`repro 2` `1 != 2`、`repro 3` `0 != 1`、`repro 4` `0 != 1`、`repro 5` `0 != 1`）；
  - 源码位置：`src/tree/engine.mbt#L422-L430`（`need_full_root_solve` 直接清空 `dirty_roots`）与 `src/tree/engine.mbt#L470-L489`（Phase B 仅凭祖先在 `dirty_roots` 无条件支配跳过下层边界）。

## 根因与范围

- **Cycle 3 常规门禁复验结果**：在提交 `6847c979d3621472dda0f50088a795539535d0eb` 的独立干净克隆上，`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 `80/80` 通过、零警告、`.mbti` 零漂移；`src/tree/` 零 `extern`；`git diff --name-only ec7f8eb..6847c979d3621472dda0f50088a795539535d0eb` 严格限于 `src/tree/` 与 `docs/layout-arena-tree/`；`src/tree/moon.pkg` 仅依赖 `fluxionlab/delta` / `geom` / `style` / `text`；`.deps/delta` 零改动；额外非回归探针（等值短路、1,000+ 节点 `RxList` 边界内 `swap`/`splice`、隐藏节点无重复 `Remove`、`None` 平移后切 `1.5x`、放大切根、`text -> clear_text -> set_text`）全部通过。完整输出见 `docs/layout-arena-tree/evidence/cycle-3/acceptor-verify.txt`。
- **`DEF-02` 根因机制与模块**：`状态模型缺维度` · `src/tree`。
  - 根因：`engine.mbt` 把「祖先节点进入本帧求解」等同于「祖先的求解一定会穿透访问并重算下层已标脏的 `RelayoutBoundary` `b`」。但 `RelayoutBoundary` 截断脏传播的设计本意正是让 `b` 与祖先之间的中间容器 `mid` 保持干净并保留 `LayoutCache`；当祖先求解在 `mid` 处合法命中 `LayoutCache` 短路时，递归不会触达 `b`，而 `clear_dirty_roots_queue()` 或 Phase B 祖先支配过滤已提前丢弃了 `b`。
- **能否在任务基线上复现**：否（基线 `ec7f8eb` 不存在 `src/tree/`）。
- **逃逸证明**：在修复前提交 `6847c979d3621472dda0f50088a795539535d0eb` 的干净克隆上执行工作者声称通过的 `bash scripts/ci.sh`（80/80 全绿），未暴露任何失败；原因是现有 `src/tree/engine_test.mbt` 中嵌套边界测试将 `inner_b` 直接挂在 `outer_b` 下（无干净中间容器 `mid`），且缺少「`need_full_root_solve`（兄弟变更 / 视口变更 / 放大切根）× 干净缓存中间容器 × 下层脏 `RelayoutBoundary`」与「高分屏下同帧外层平移干净 `mid` + 内层 `RelayoutBoundary` 变脏」的用例（**没有相关测试**）。
- **逃逸类别与补救**：**B 用例不足**。补救：先建立覆盖全部 5 组原复现场景、三层嵌套边界隔干净中间容器（`b1 -> mid1 -> b2 -> mid2 -> b3`）、直接子边界不重复求解（`node_calls == 1`）、同帧隐藏干净 `mid` 不求解已隐藏下层边界、以及高分屏 `1.5x` 外层平移干净 `mid` + 内层边界变更与冷排逐字段一致性的先红测试并留存先红证据，再在 `src/tree/` 闭合根因。
- **同类普查**：核查 `src/tree/engine.mbt` 中全部消费、过滤或丢弃 `dirty_roots` 与提交多根结果的路径：
  1. `need_full_root_solve` 分支（`root_changed` / `root_input_changed` / 根自身或后代标脏）：清空或接管 `dirty_roots` 时均不得丢失被干净缓存中间容器隔开的可见下层脏边界；
  2. `dirty_roots` 祖先支配过滤（Phase A 提升 + Phase B 支配跳过）：不得仅因某严格祖先在队列中就提前跳过被干净中间容器隔开的下层边界；同时当祖先求解确实穿透并求解了下层边界（如直接子边界或 `mid` 未命中缓存）时，下层边界仍须保证整帧只求解一次；
  3. 提交与累积原点刷新阶段（`commit_subtree_idx` 及 `solved_roots` 提交）：当祖先同帧平移了干净中间容器且下层 `RelayoutBoundary` 同帧被求解时，下层边界及其后代须基于平移后的最新累积父原点计算 `scale_factor` 对齐帧（与冷排逐字段一致），且不得重复发射 `Upsert`；
  4. 同帧隐藏交互：若中间容器在同帧变为 `Display::None` 或脱离当前 `root_id`，已被隐藏的下层边界不得继续被求解或提交。
- **复现判断**：`DEF-02` 为当前里程碑 `M-02` 首张缺陷卡片（前序 `DEF-01` 属已完成里程碑 `M-01` 的 `bind_children` 脱节路径），不构成 `M-02` 内同一「机制·模块」复现。

## 下一步要达成的结果

- **所属里程碑与步**：`M-02 Step 1`（续做同一步：闭合 `DEF-02` 并补全同类场景测试；`M-02` 当前恢复为 `开放`，`R-04` 保持 `开放`）。
- **要成立的不变量**：
  1. **不丢弃任何可见脏 `RelayoutBoundary`**：无论本帧是 `need_full_root_solve`（兄弟样式/拓扑变更、视口 `root_input` 变更、放大切根 `root_changed` 等）还是外层 `RelayoutBoundary` 触发局部重排，也无论祖先与下层脏 `RelayoutBoundary` 之间隔着 `0`、`1` 还是多层干净且命中 `LayoutCache` 的中间容器，所有处于当前可见树内的脏 `RelayoutBoundary` 都必须在本帧完成求解、文本重测、旧 `ShapedTextId` 退役释放与 `LayoutPatch::Upsert` 提交，且帧末不再残留未清脏态。
  2. **不重复求解、不重复发射 `Upsert`、保持局部复杂度**：
     - 当祖先求解已经穿透并求解了某下层 `RelayoutBoundary`（例如直接子边界或中间容器未命中缓存），该下层边界本帧 `ChildSolver` / `compute_node` 求解次数必须严格为 `1`（不得重复求解）；
     - 1,000+ 节点树单边界编辑 `stats.visited_nodes < 20`、静态重跑 `visited_nodes == 0 && patches.length() == 0`、干净缓存中间容器命中 `LayoutCache` 零冗余重算等既有 `REQ-05` / `REQ-06` 不变量必须继续严格成立；
     - 任意同帧组合下，输出仍严格满足全部 `Remove` 先于全部 `Upsert`，且单个节点一帧至多发射一次 `Upsert`。
  3. **高分屏平移 + 内部边界变更冷暖逐字段一致**：在 `scale_factor`（含 `1.5x` / `1.25x` / `None`）下，当外层祖先同帧平移了干净中间容器且该容器内部存在同帧标脏的 `RelayoutBoundary`（含多层嵌套 `b1 -> mid1 -> b2 -> mid2 -> b3`）时，全部节点的最终 `committed_frame` 必须与全新冷排结果逐字段一致。
  4. **同帧隐藏与失格安全**：当中间容器在同帧转为 `Display::None` 或脱离 `root_id` 时，原本入队的下层 `RelayoutBoundary` 必须被正确隐藏清理且不得被求解或重新提交；当 `RelayoutBoundary` 入队后丧失边界资格时，向上提升与同类支配关系仍保持一致。
  5. **强隔离与零泄漏不得退化**：全部修改限于 `src/tree/` 与 `docs/layout-arena-tree/`，零 `extern`，`.mbti` 零漂移，`.deps/delta` 零改动，全部测试达成 `tree.diagnostics().is_clean()`、`rt.diagnostics().is_clean()` 与 `VirtualTextMeasurer::assert_clean()` 三重归零。
- **输入范围**：
  - 覆盖全部 5 组 `DEF-02` 复现场景（`need_full_root_solve` 兄弟变更、`outer_b -> mid -> inner_b` 嵌套支配、视口 `root_input` 变更、`1.5x` 外层平移干净 `mid` + 内层边界变更、放大切根 `sub_root -> outer`）以及三层嵌套隔干净中间容器（`b1 -> mid1 -> b2 -> mid2 -> b3`）、直接子边界（0 层中间容器，断言 `node_calls == 1`）、同帧将干净 `mid` 切为 `Display::None` 场景。
- **判定标准与完成条件**：
  - 按先红后绿流程：先建立上述复现测试在修前代码上确认失败并留存先红证据至 `docs/layout-arena-tree/evidence/cycle-4/def02-red.txt`；
  - 修复后 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 100% 通过、零警告、`.mbti` 零漂移；
  - 静态隔离门禁（零 `extern`、路径隔离、4 包依赖边界、`.deps/delta` 零改动）全部通过；
  - 提交并推送修复检查点至 `origin layout-arena-tree`，更新「工作者提案」并将 `M-02` 重新标为 `待审`。
- **下一圈（Cycle 4）可二元判定的预期**：
  1. **推进预期 1**：`DEF-02` 彻底闭合——留存先红证据，干净克隆上 5 组原复现场景、三层隔干净中间容器嵌套边界、直接子边界 `node_calls == 1`、`1.5x` 同帧外层平移 + 内层边界变更冷暖逐字段一致及同帧隐藏交互测试全部通过，且无新增阻塞实现缺陷。
  2. **推进预期 2**：`M-02` 全部门禁（`bash scripts/ci.sh` 三后端零警告全绿、`.mbti` 零漂移、零 `extern`、路径隔离、`.deps/delta` 零改动）通过，`M-02` 标为 `已完成` 并退休 `R-04`（`remaining-milestones` 降至 `1`）。
  3. **预计投入**：工作者续用修复与补测约 `3–5 分钟`，Cycle 4 验收者干净克隆复验约 `2.5–4 分钟`。

## 门禁

- **当前应红（修复后必绿）**：`DEF-02` 5 组复现场景（祖先重算经干净缓存中间容器跳过下层脏 `RelayoutBoundary`）及三层嵌套 / `1.5x` 外层平移并发冷暖一致测试。
- **完成应绿（`M-02` 重标 `待审` 时须全绿）**：
  ```bash
  bash scripts/ci.sh
  ! grep -rnE '\bextern\b' src/tree
  git diff --name-only ec7f8eb..HEAD | grep -vE '^(src/tree/|docs/layout-arena-tree/)' && exit 1 || true
  ```
- **不得退化**：既有 `80/80` 测试（基线 `54` + `M-01` `14` + `M-02` 已有 `12`）在 `native` / `js` / `wasm-gc` 三后端全部通过，`.deps/delta` 零改动。

## 工作者提案

- **本步做了什么（续做 `M-02 Step 1` 闭合 `DEF-02`，修复检查点提交 `7f1aec3d39037d5c8473e6e2a8d65182ed154e25`）**：
  1. **先红复现（`docs/layout-arena-tree/evidence/cycle-4/def02-red.txt`）**：在修前代码上于 `src/tree/engine_test.mbt` 新增 4 组完整复现与同类扩展测试，覆盖全部 5 组原 `DEF-02` 复现场景（`need_full_root_solve` 兄弟样式变更、`outer_b -> mid -> inner_b` 嵌套支配、视口 `root_input` 变更、`1.5x`/`1.25x`/`None` 外层平移干净中间容器 + 内层边界变更、放大切根 `sub_root -> outer`）、三层隔干净中间容器嵌套（`b1 -> mid1 -> b2 -> mid2 -> b3`）、直接子边界严格 `node_calls == 1`、单帧无重复 `Upsert` 断言以及同帧隐藏干净中间容器交互，确认全部 4 组新测试在修前均以 `0 != 1` 失败（先红）。
  2. **根因结构性修复（`src/tree/slot.mbt`、`src/tree/engine.mbt`）**：
     - 统一合并 `need_full_root_solve` 与 `dirty_roots` 为单一的**由浅入深（top-down by depth under `root_id`）**求解与提交管线：不再在 `need_full_root_solve` 提前清空 `dirty_roots`，也不再在求解前仅凭严格祖先在队列中盲目跳过下层边界；
     - Phase A 校验全部候选（含 `root_idx` 与 `dirty_roots`）的可见性与深度（`depth_under_root_idx`），失格边界仍沿父链向上提升并清空提升路径 `LayoutCache`（`N-04`）；
     - Phase B/C 按深度升序（祖先先于后代）求解：若祖先求解穿透并实际求解了下层边界（0 层直接子边界或中间容器未命中缓存），下层边界 `last_solved_frame == self.frame_seq` 自动跳过（严格 1 次求解）；若中间容器合法命中 `LayoutCache` 短路，下层可见脏边界依然处于脏态且未被本帧求解，按其保存的 `last_layout_input` 精确求解并释放旧 `ShapedTextId`；若中间容器同帧被隐藏或脱离 `root_id`，`depth_under_root_idx` 返回 `None` 跳过不求解；
     - 提交阶段在 `NodeSlot` 新增 `last_committed_frame : Int32` 去重守卫与自顶向下累加的 `compute_parent_origin_idx`（与冷排 IEEE-754 加法顺序逐比特一致）：按浅到深顺序提交 `solved_roots`，若外层平移已穿透提交了内层边界，内层边界因 `last_committed_frame == self.frame_seq` 自动跳过（保证单帧每节点至多 1 条 `Upsert` 且全部 `Remove` 严格先于 `Upsert`）；否则以精确最新累计父原点提交，实现 `1.5x` / `1.25x` / `None` 下冷暖逐字段一致。
- **实际投入**：约 `3.5 分钟`（纯本地内存执行，付费验证用量 `0 美元`）。
- **对照预期的完成情况**：
  - 先红证据已留存（`docs/layout-arena-tree/evidence/cycle-4/def02-red.txt`，修前 4/4 新测试失败）；
  - 修复后 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 `84/84` 通过、零警告、`.mbti` 零漂移（证据：`docs/layout-arena-tree/evidence/cycle-4/ci.txt`）；
  - 静态隔离门禁全通过：`src/tree/` 零 `extern`、`git diff --name-only ec7f8eb..HEAD` 严格限于 `src/tree/` 与 `docs/layout-arena-tree/`、`src/tree/moon.pkg` 仅依赖 `delta`/`geom`/`style`/`text`、`.deps/delta` 零改动（证据：`docs/layout-arena-tree/evidence/cycle-4/isolation-check.txt`）；
  - 已将 `M-02` 重新标为 `待审`，待 Cycle 4 验收者在干净克隆上独立复验。
- **进度量的本步值及来源**：`remaining-milestones(down)` 当前由验收者维持 `2`（`M-02` 已重标 `待审`，若 Cycle 4 验收闭合 `DEF-02` 并退休 `R-04`，将由验收者更新为 `1`）；来源：`docs/layout-arena-tree/layout-arena-tree.md` 状态头及 `evidence/cycle-4/ci.txt`。
- **下一步提案及理由**：建议 Cycle 4 验收者在修复提交 `7f1aec3d39037d5c8473e6e2a8d65182ed154e25` 的独立干净克隆上复验 `DEF-02` 闭合、`M-02` 全部验收命令、契约 `C-02` 与 `R-04` 退休条件；通过后将 `M-02` 标为 `已完成`、退休 `R-04` 并推进 `next-step` 至 `M-03 Step 1`（合并最新 `origin/main`、PR 合入 `main` 与干净克隆终验）。
- **复评或换量提案**：无（`DEF-02` 已从状态机根因闭合，未触及任何公开接口或设计决定变更，估算 `C = 5` 仍匹配）。
- **向主 agent 提过的问题及得到的回答**：无。
