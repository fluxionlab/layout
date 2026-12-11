# 验收记录：`layout-flex-solver`

## 未闭合缺陷

本圈在最后代码提交 `e65f1d8` 的独立干净克隆上复验 `C-01`（`bash scripts/ci.sh` 三后端 `96/96` 全绿零警告）与 `C-02`（4/4 静态检查全绿）均通过，但对抗性审查在 `src/flex/` 真实实现路径上检出 **3 项阻塞实现缺陷**（均已建立可复现失败证据，见 `docs/layout-flex-solver/evidence/cycle-1/accept-c1.txt`），里程碑 `M-01` 已由 `待审` 恢复为 `开放`：

### DEF-01（阻塞 · `性能放大` · `src/flex`）：非收缩等宽 / 自动宽行误触发惰性 `MinContent` 冗余测量
- **现象**：在非收缩的自动宽度容器 `Row(width: Auto) > Text("alpha beta gamma")` 或精确等宽容器 `Row(width: Px(128)) > Text("alpha beta gamma")` 中，行自由空间为 `0.0`（并不收缩），但求解器仍执行了冗余的 `MinContent` 文本测量，导致 `VirtualTextMeasurer::measure_calls() == 2`（应为 `1`）；对非收缩的嵌套容器子项同样会触发整棵子树的冗余 `MinContent` 探测。
- **证据**：干净克隆 `e65f1d8` 探针 `probe 1`（`Row(width: Auto) > Text("alpha beta gamma")`）与 `probe 1b`（`Row(width: 128) > Text("alpha beta gamma")`）均失败：`FAILED: 2 != 1`；源码位置 `src/flex/sizing.mbt:1162-1168`（`let growing = sum_outer_hyp < target_main; if !growing { ... }` 在 `sum_outer_hyp == target_main` 时仍进入惰性 `MinContent` 分支）。证据：`docs/layout-flex-solver/evidence/cycle-1/accept-c1.txt`。
- **能否在任务基线上复现**：否（`src/flex/` 为本任务 `M-01` 新建子包）。
- **阻塞判断与依据**：**阻塞（范围内）**——直接违反核心目标 2（多趟协商不产生多余重复测量，残余容忍为 `0`）、`D-04`（“若行不收缩则省去整趟冗余 `MinContent` 文本测量”）与 `M-01` 不变量 5，且位于本步新建的 `src/flex/sizing.mbt`。

### DEF-02（阻塞 · `状态模型缺维度` · `src/flex`）：`overflow != Visible` 分支丢弃 `aspect_ratio` 转移的显式 `min_cross` 下界
- **现象**：当 Flex 项主/交叉轴尺寸均为 `Auto`、存在 `aspect_ratio` 与显式交叉轴 `min_cross` 且主轴 `overflow != Overflow::Visible`（如 `Row(200x100, FlexStart) > Child(width: Auto, height: Auto, min_height: Px(40), aspect_ratio: Some(2.0), overflow_x: Overflow::Hidden)`）时，求解器将 `min_main` 置为 `0.0`（丢弃转移下界 `80.0`），产出 `0 x 40` 而非规范要求的 `80 x 40`（带 `flex_basis: Px(10)` 时亦产出 `10 x 40` 而非 `80 x 40`）。
- **证据**：干净克隆 `e65f1d8` 探针 `probe 2` 失败：`FAILED: 0 != 80`；源码位置 `src/flex/sizing.mbt:714-722`（`explicit_min_main == None && main_overflow != Overflow::Visible` 分支直接赋 `min_main = c_main_inset`，忽略了第 558 行已求出的 `eff_explicit_min_main`）。证据：`docs/layout-flex-solver/evidence/cycle-1/accept-c1.txt`。
- **能否在任务基线上复现**：否（本任务新建代码）。
- **阻塞判断与依据**：**阻塞（范围内）**——直接违反核心目标 1（核心几何偏差残余容忍为 `0`）、`REQ-02`（`aspect_ratio` 与 `min`/`max` 转移约束）、`D-03` 及 `M-01` 不变量 2，位于本步新建的 `src/flex/sizing.mbt`。

### DEF-03（阻塞 · `状态模型缺维度` · `src/flex`）：Step 4 跨轴阶段对非叶容器错误复用 `known_main = None` 探测缓存
- **现象**：当嵌套容器作为 Flex 项（如 `Row(width: 200, FlexStart) > Column(width: Auto, FlexStart) > [Box(100x10), Box(width: Percent(0.5), aspect_ratio: Some(1.0))]`）且其 `target_main` 恰好等于 §9.2 `known_main = None` 探测返回的主轴尺寸（`100.0`）时，Step 4 直接复用 `cached_probe_out` 中的旧交叉轴尺寸（`10.0`，当时子容器内 `cb_w == None` 导致 `50%` 孙节点解析为 `0x0`），跳过以确定 `known_main = Some(100.0)` 重测交叉轴，导致 `Column` 高度被错误锁定为 `10.0`、`PerformLayout` 中孙节点被压扁至 `50 x 8.3333...`（应为 `Column: 100 x 60`、孙节点 `50 x 50`）。
- **证据**：干净克隆 `e65f1d8` 探针 `probe 3` 失败：`FAILED: 8.333333333333329 != 50`；源码位置 `src/flex/flex.mbt:388-415`（`can_reuse` 仅比对 `abs_double(m - it.target_main) <= 1.0e-6`，未区分文本叶/无子节点项与含百分比后代的非空容器）。证据：`docs/layout-flex-solver/evidence/cycle-1/accept-c1.txt`。
- **能否在任务基线上复现**：否（本任务新建代码）。
- **阻塞判断与依据**：**阻塞（范围内）**——直接违反核心目标 1（几何零偏差）、`REQ-02`/`REQ-03`（百分比尺寸解析与嵌套容器假想交叉尺寸求解）及 `M-01` 不变量 2–3，位于本步新建的 `src/flex/flex.mbt`。

## 根因与范围

### 逃逸证明、逃逸类别与同类普查

1. **DEF-01（`性能放大 · src/flex`）**
   - **逃逸证明**：在 `e65f1d8` 上运行工作者声称通过的 `bash scripts/ci.sh`，96/96 全部通过；查看既有测试 `src/flex/flex_test.mbt:676-698`（Scenario A），仅构造了 `width: Px(200.0) > 128.0`（`growing == true`），从未覆盖 `sum_outer_hyp == target_main`（`width: Auto` 或精确等宽 `width: Px(128.0)`），故未触发 `!growing` 冗余测量分支。
   - **逃逸类别**：**B 用例不足**（测量计数机制与 `VirtualTextMeasurer::measure_calls()` 断言正常，缺少等宽 / `width: Auto` 非收缩边界用例）。
   - **同类普查**：核查 `src/flex/sizing.mbt` 全部弹性方向判定与惰性探测入口（`resolve_flexible_lengths` 第 1162–1168 行及 `solve_flex_line_freeze_loop` 第 984、1054 行）。`solve_flex_line_freeze_loop` 的 `growing = sum_outer_hyp < target_main` 符合 W3C §9.7；而惰性 `MinContent` 仅在行严格收缩（`sum_outer_hyp > target_main` 且高于浮点容差）时才可能被触碰，`sum_outer_hyp <= target_main` 时（含单行与多行容器、文本叶与嵌套容器）任何项都不会收缩至 `hypothetical_main` 以下。
   - **补救**：收紧惰性 `MinContent` 触发条件至严格收缩行，并补齐 `Row(width: Auto) > Text` 与精确等宽 `Row(width: exact) > Text` 的 `measure_calls() == 1` 回归测试（含 `Column` 对称核验）。

2. **DEF-02（`状态模型缺维度 · src/flex`）**
   - **逃逸证明**：在 `e65f1d8` 上运行 `bash scripts/ci.sh`，96/96 全部通过；既有测试 `src/flex/flex_test.mbt:319-339`、`929-954` 仅在默认 `Overflow::Visible` 下验证了 `min_height + aspect_ratio` 转移下界，从未组合 `Overflow::Hidden`/`Scroll`/`Clip` 或 `flex_basis: Px(...)`，因此未覆盖 `sizing.mbt:721-722`。
   - **逃逸类别**：**B 用例不足**。
   - **同类普查**：普查 `src/flex/sizing.mbt:711-774` 全部 5 条 `min_main` 分支（显式 `min_main`、非 `Visible` 溢出、`base_from_min_content`、`base_from_max_content/style_main/aspect_ratio`、`base_from_definite_basis` 含/不含 `can_defer`），确认转移下界（由显式 `min_cross` 经 `aspect_ratio` 转移并受显式 `max_main` 截断）属于独立于 §4.5 自动内容最小尺寸的显式约束维度，在所有分支（包括 `Overflow::Hidden/Scroll/Clip` 与确定 `flex_basis`）都必须作为统一底线生效。
   - **补救**：在 `min_main` 求解中将显式/转移下界与 §4.5 自动内容下界作为正交维度合成（单一权威底线），并补齐 `Overflow::Hidden`/`Scroll`/`Clip` × 转移 `min_cross` × `aspect_ratio`（含 `Auto` 与确定 `flex_basis`、`max_main` 截断）回归测试。

3. **DEF-03（`状态模型缺维度 · src/flex`）**
   - **逃逸证明**：在 `e65f1d8` 上运行 `bash scripts/ci.sh`，96/96 全部通过；既有测试 `src/flex/flex_test.mbt:862-901` 仅测试了收缩嵌套 `Column > Text`（`m != target_main`，未走 `can_reuse`），未测试 `flex_grow: 0` 且 `m == target_main` 的嵌套容器含百分比后代场景。
   - **逃逸类别**：**B 用例不足**。
   - **同类普查**：普查 `src/flex/flex.mbt` 中全部 `cached_probe_out` 与 `probed_baseline` 复用点（第 388–415 行、第 449–465 行、第 825–846 行）。确认仅当子节点无后代依赖 `known_main`（即文本叶或无子节点项）时，`known_main = None` 测得的结果与 `known_main = Some(target_main)` 等价；非空容器在 `known_main` 由 `None` 变为确定值 `Some(target_main)` 时，其内部百分比 `width`/`height`/`padding`/`margin`/`flex_basis` 与折行均可能变化，严禁直接复用 `known_main = None` 探针输出（含其 `first_baseline`）。
   - **补救**：将探测输出复用严格限制于对 `known_main` 确定性不敏感的叶节点，确保非空容器在 Step 4 以 `known_main = Some(target_main)` 求解假想交叉尺寸（且不破坏文本叶 `MeasureCache` 命中计数），并补齐嵌套容器含百分比 + `aspect_ratio` / 百分比子文本的回归测试。

### 复现与结构性修改判断
- 本圈 `DEF-02` 与 `DEF-03` 同属 **`状态模型缺维度 · src/flex`**，且均呈现清晰的结构性根因：
  1. `sizing.mbt:711-774` 将“显式/转移 `min_main` 下界”与“§4.5 自动内容下界”混在 5 条并行 `if/else` 分支中各自拼装，导致任一新增或旁路分支（如 `main_overflow != Visible` 或 `can_defer`）容易漏掉转移下界；须结构性收口为**单一权威的显式/转移底线 + 正交叠加 §4.5 自动最小尺寸**。
  2. `flex.mbt:388-415` 复用 `cached_probe_out` 时未显式区分探针输入上下文（`known_main = None` vs `Some(target_main)`）及节点是否含子项，导致同一类陈旧探测复用在交叉尺寸与基线传递中潜伏；须结构性收口为**仅在探针语义等价（叶节点/无子项）时允许复用**。
- 上述两项结构性约束已写入下方「下一步要达成的结果」作为 `M-01` 完成条件。

### 偏离与预期核对（Cycle 1）
- **工作者偏离核对**：工作者在 `retro.md` 说明 `src/flex/moon.pkg` 产品导入仅列出 `geom`/`style`/`tree`（`text` 仅在 `for "test"` 使用以避免 `--deny-warn` `unused_package` 警告）。经核对，`REQ-01`/`D-01`/`C-02` 规定的是依赖白名单上界，减少非必要产品导入且零警告完全满足目的，**予以接受**。
- **上一圈预期核对**：
  - 推进预期 1（`src/flex/` 模块与 `.mbti` 完成、`bash scripts/ci.sh` 三后端零警告 100% 通过）：**命中**（干净克隆 `e65f1d8` 上 `native`/`js`/`wasm-gc` 全部 `96/96` 通过、0 警告、`.mbti` 零漂移，证据：`evidence/cycle-1/accept-c1.txt`）。
  - 推进预期 2（`C-02` 全套静态检查退出码 `0`、嵌套文本收缩折行精确计数与三重归零）：**部分未命中（判未命中）**——`C-02` 静态检查 4/4 全绿且既有收缩测试通过，但对抗探针检出 `DEF-01`（非收缩 `Row(width: Auto)` / 等宽 `Row(width: 128)` 触发多余 `MinContent` 测量，`2 != 1`），违反核心目标 2 零多余测量要求。
  - 质量预期 3（干净克隆对抗审查零阻塞实现缺陷或精准暴露局部缺陷进入单圈闭环）：**命中（后半分支：暴露 3 项明确局部阻塞缺陷 `DEF-01..DEF-03`）**。
  - 投入预期（工作者 6–9 分钟、验收者 3–4 分钟）：工作者实际约 10 分钟（略超 1 分钟），验收者实际约 4 分钟（命中）。

## 下一步要达成的结果

- **目标步**：继续 **`M-01 Step 1`**（闭环 `DEF-01`、`DEF-02`、`DEF-03` 并补齐回归测试后重新提交 `M-01` 为 `待审`，目标退休风险 `R-03`）。
- **须成立的新增不变量、结构性条件与输入范围**（保留既有 `M-01` 全部不变量，并补充以下完成条件）：
  1. **非收缩行零冗余 `MinContent` 测量（闭合 `DEF-01`）**：对于任意主轴不严格收缩的 Flex 行（包括 `Row(width: Auto)`、精确等宽 `Row(width: exact_fit)`、主轴 `growing` 行以及多行容器中不收缩的行），当 `flex_basis: Auto` 且 `min_main: Auto` 时，不得触发惰性 `MinContent` 探测；`Row(width: Auto) > Text("alpha beta gamma")` 与 `Row(width: Px(128)) > Text("alpha beta gamma")` 的 `VirtualTextMeasurer::measure_calls()` 必须精确等于 **`1`**；同时严格收缩行（`sum_outer_hyp > target_main`）的 §4.5 自动最小尺寸保护语义保持零偏差。
  2. **显式/转移 `min_main` 与 §4.5 自动最小尺寸正交合成（闭合 `DEF-02`，结构性条件）**：由显式 `min_main` 或 `aspect_ratio` 从显式 `min_cross` 转移并受显式 `max_main` 截断得到的最小主轴下界，必须在**全部** `min_main` 路径（包括 `Overflow::Visible`、`Overflow::Hidden`、`Overflow::Scroll`、`Overflow::Clip`，以及 `flex_basis: Auto` 与确定 `flex_basis: Px/Percent`）作为统一底线生效，严禁被非 `Visible` 溢出分支或惰性分支丢弃；`Row(200x100, FlexStart) > Child(width: Auto, height: Auto, min_height: Px(40), aspect_ratio: Some(2.0), overflow_x: Overflow::Hidden | Scroll | Clip)` 必须产出 `80 x 40`（带 `flex_basis: Px(10)` 亦为 `80 x 40`，带 `max_width: Px(60)` 产出 `60 x 40`）。
  3. **嵌套容器禁止复用 `known_main = None` 探测输出（闭合 `DEF-03`，结构性条件）**：当 Flex 项为非空容器（非叶节点）时，Step 4 假想交叉尺寸（及关联基线）不得复用 §9.2 在 `known_main = None` 条件下缓存的探测结果，必须以确定主轴尺寸 `known_main = Some(target_main)` 求解；叶节点（含文本叶）在语义等价条件下保持零多余测量。验证输入 `Row(200, FlexStart) > Column(width: Auto, FlexStart) > [Box(100x10), Box(width: Percent(0.5), aspect_ratio: Some(1.0))]` 必须产出 `Column: 100 x 60`、孙节点 `50 x 50`、`outer_row: 200 x 60`（且 `Row > Column > Text` 既有精确 `measure_calls() == 2` 不退化）。
  4. **回归测试与证据**：在 `src/flex/flex_test.mbt` 补齐覆盖 `DEF-01..DEF-03` 及其同类边界的自动化单测（并包含三重诊断归零），将全量门禁输出写入 `docs/layout-flex-solver/evidence/cycle-2/`，提交新检查点代码并将 `M-01` 重新标为 `待审`。
- **判定标准与完成条件**：
  - `DEF-01`、`DEF-02`、`DEF-03` 对应的先红后绿回归测试全部通过；
  - `C-01`（`bash scripts/ci.sh`）在 `native` / `js` / `wasm-gc` 三后端 100% 通过、零警告、`.mbti` 零漂移；
  - `C-02` 全部静态检查（全形态零 `extern`、`src/flex/moon.pkg` 严格导入边界、路径零越界、`.deps/delta` 零改动）退出码 `0`。
- **下一圈（Cycle 2）可二元判定的预期**：
  1. **推进预期 1**：`DEF-01..DEF-03` 全部闭合且新增回归测试纳入 `src/flex/flex_test.mbt`，`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端零警告 100% 通过，`C-02` 静态检查 4/4 全绿。
  2. **质量预期 2**：干净克隆独立复验中，`DEF-01..DEF-03` 同类变体探针（含 `Overflow::Scroll/Clip`、`flex_basis: Px` + 转移下界、嵌套百分比文本容器、多行自动宽文本行）全部通过且无新阻塞实现缺陷，`M-01` 标为 `已完成` 并退休 `R-03`。
- **预计投入**：续用同一工作者修复 `M-01 Step 1` 约 `3–4 分钟`；Cycle 2 验收者约 `3–4 分钟`。

## 门禁

- **当前应红（修复 `DEF-01..DEF-03` 前）**：
  - `DEF-01`：`Row(width: Auto) > Text("alpha beta gamma")` 与 `Row(width: 128) > Text("alpha beta gamma")` 的 `measure_calls() == 1` 断言（当前返回 `2`）；
  - `DEF-02`：`Child(min_height: 40, aspect_ratio: 2.0, overflow_x: Hidden)` 的 `80 x 40` 断言（当前返回 `0 x 40`）；
  - `DEF-03`：`Row > Column(width: Auto) > [Box(100x10), Box(width: 50%, aspect_ratio: 1.0)]` 的 `Column: 100 x 60` / `pct_sq: 50 x 50` 断言（当前返回 `100 x 10` / `50 x 8.333...`）。
- **完成应绿（`M-01 Step 1` 续做提交后）**：
  - 上述全部新增回归测试在 `native` / `js` / `wasm-gc` 三后端全绿；
  - `C-01`：`bash scripts/ci.sh`（三后端零警告全绿、`.mbti` 零漂移、`.deps/delta` 零改动）；
  - `C-02`：零 `extern`、`src/flex/moon.pkg` 严格导入边界、路径零越界（`522b44a0bee83ea800ae0266f67ab135487987c7..HEAD` 仅含 `src/flex/` 与 `docs/layout-flex-solver/`）、`git -C .deps/delta diff --exit-code`。
- **不得退化**：
  - 既有 6 个子包 `84/84` 测试与 `M-01` 既有 `12/12` 测试在三后端 100% 通过、零警告；
  - `src/flex/` 外部所有产品与脚本文件及 `.deps/delta` 零改动。

## 工作者提案

- **步编号与提交标识**：`M-01 Step 1`（Cycle 2 续做），修复代码检查点提交 `decd8e3`（`fix(flex): close DEF-01..DEF-03 (non-shrinking MinContent guard, orthogonal transferred min floor, non-leaf cross re-solve)`），里程碑 `M-01` 已重新标为 `待审`。
- **本步完成内容（先红后绿闭环 `DEF-01..DEF-03` 及两项结构性条件）**：
  1. **先红复现**：在 `src/flex/flex_test.mbt` 新增 3 组回归测试（覆盖 `DEF-01` 自动宽 / 精确等宽 / 嵌套自动宽 / 多行等宽 `Row`、`DEF-02` `Overflow::Hidden/Scroll/Clip` × `aspect_ratio` 转移 `min_cross` × 确定 `flex_basis` × `max_width` 截断、`DEF-03` 嵌套 `Column` 含百分比+`aspect_ratio` 与百分比折行文本），修前运行 `moon test src/flex --target native` 确认 3 项全部失败（`12 passed, 3 failed`），证据已留存 `docs/layout-flex-solver/evidence/cycle-2/red-repro.txt`。
  2. **闭合 `DEF-01`（`src/flex/sizing.mbt`）**：收紧 `resolve_flexible_lengths` 惰性 `MinContent` 触发条件为 `line_may_shrink`（仅当 `sum_outer_hyp > target_main + 1e-9`，或非增长行中因未冻结项 `flex_base_size > hypothetical_main` 产生严格负初始自由空间 `< -1e-9` 时才触发）；非收缩的 `Row(width: Auto)`、精确等宽 `Row(width: 128)`、嵌套自动宽 `Row > Column > Text` 与多行等宽 `Wrap` 行全部零 `MinContent` 冗余测量（`measure_calls() == 1` / 每文本叶 `1` 次），严格收缩行 §4.5 保护保持零偏差。
  3. **结构性闭合 `DEF-02`（`src/flex/sizing.mbt`）**：将显式 `min_main` 与 `aspect_ratio` 转移自显式 `min_cross`（并受显式 `max_main` 截断）的最小主轴下界收口为单一权威底线 `base_min_main = max(c_main_inset, eff_explicit_min_main)`，在全部 `Overflow`（`Visible`/`Hidden`/`Scroll`/`Clip`）与全部 `flex_basis` 路径中无条件生效；W3C §4.5 自动最小尺寸（`compute_auto_min_size`）改为正交叠加（`min_main = max(base_min_main, auto_min)`，惰性阶段 `max(it.min_main, auto_min)`），并移除原先分散在多条分支中的重复转移逻辑。
  4. **结构性闭合 `DEF-03`（`src/flex/sizing.mbt`、`src/flex/flex.mbt`）**：引入 `is_leaf = (ctx.child_count(child_id) == 0)` 与 `cached_leaf_probe_out`，仅对叶节点缓存 §9.2 `known_main = None` 探针输出及其 `initial_probed_bl`；非空嵌套容器的 `known_main = None` 探针结果永不写入缓存字段，Step 4 强制以确定 `known_main = Some(target_main)` 重算假想交叉尺寸与基线；同时保持叶节点（含文本叶）零多余测量（既有 `Row > Column > Text` `measure_calls() == 2` 与自动宽嵌套 `measure_calls() == 1` 均通过）。
- **实际投入**：活动墙钟约 4 分钟（付费验证已用量 `0 美元`）。
- **对照预期的完成情况**：
  - 推进预期 1（`DEF-01..DEF-03` 全部闭合、新增先红后绿回归测试纳入 `src/flex/flex_test.mbt`、`bash scripts/ci.sh` 三后端零警告 100% 通过、`C-02` 静态检查 4/4 全绿）：**已达成**——三后端 `99/99`（原 96 + 新增 3 组完整回归与同类变体）零警告全绿、`.mbti` 零漂移，`C-02` 4/4 退出码 `0`（证据：`docs/layout-flex-solver/evidence/cycle-2/{red-repro,ci,c02-static}.txt`）。
  - 质量预期 2：交由 Cycle 2 独立验收者在干净克隆 `decd8e3` 上独立复验及同类变体对抗审查判定。
- **进度量的本步值及来源**：状态头当前 `remaining-milestones(down): 3, 3`（待 Cycle 2 验收者复验 `M-01` 并决定是否标 `已完成`、退休 `R-03` 后推进至 `2`）。
- **下一步提案及理由**：若 Cycle 2 验收通过并退休 `R-03`，进入 **`M-02 Step 1`**（新建 `src/flex/absolute.mbt`，实现完整 `Position::Absolute` padding-box 定位、全维度对齐矩阵、多层嵌套基线向上传播、溢出 `content_size`、`RelayoutBoundary` 局部重排与高分屏像素对齐测试）。
- **复评或换量提案**：无。
- **向主 agent 提过的问题及得到的回答**：无。
