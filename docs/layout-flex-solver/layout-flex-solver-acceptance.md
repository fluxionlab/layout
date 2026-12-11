# 验收记录：`layout-flex-solver`

## 未闭合缺陷

无（首次立项评审 `d1` 通过，进入 `M-01 Step 1` 实现前基线干净）。

## 根因与范围

无（尚无实现期缺陷卡片；立项评审 `d0` 检出的 `B-01..B-03` 均已在 `d1` 闭合，`N-01..N-04` 为非阻塞注意事项，供实现与对抗审查参考）。

## 下一步要达成的结果

- **目标步**：`M-01 Step 1`（竖切片：子包底座、核心 W3C Flexbox 弹性求解、多行折行与文本缓存验证，对应 `REQ-01..REQ-04`、`REQ-08` 及 `REQ-07` 核心弹性与文本缓存子集，目标退休风险 `R-03`）。
- **须成立的不变量与输入范围**：
  1. **独立子包与开放分派入口（`REQ-01`、`D-01`）**：新建 `src/flex/`（`fluxionlab/layout/flex`），`src/flex/moon.pkg` 产品导入严格限定为 `fluxionlab/layout/geom`、`fluxionlab/layout/style`、`fluxionlab/layout/text`、`fluxionlab/layout/tree`，仅在 `test`/`wbtest` 允许额外导入 `fluxionlab/delta`；公开 `FlexSolver`（实现 `@tree.ChildSolver`）与 `compute_flex_layout`；通过 `bash scripts/update-mbti.sh` 生成并提交 `src/flex/pkg.generated.mbti` 零漂移；全包 100% 纯 MoonBit 零 `extern`。
  2. **轴向抽象与盒模型基础（`REQ-02`、`D-02`、`D-03`）**：覆盖 `Row`/`RowReverse`/`Column`/`ColumnReverse` 四方向、`BoxSizing`（`BorderBox`/`ContentBox`）、`padding`/`border`/`margin` 百分比解析（`padding`/`border` 相对包含块宽度解析并在 `PerformLayout` 同步 `ctx.set_node_edges`，保留合法负 `margin`）、`min`/`max` 夹紧（`min` 优先于 `max` 且不低于 `padding + border`）、`aspect_ratio` 跨轴推导（区分 `BoxSizing` 与转移上下界）、稳定 `order` 排序（同 `order` 严格保持原兄弟顺序）、`Display::None` 跳过与 `Position::Absolute` 脱离在流分离（不占行空间、不计入 `gap`）。
  3. **W3C §9.2–9.4 假想主轴尺寸、§4.5 自动最小尺寸与多行折行（`REQ-03`、`D-04`）**：覆盖确定 `flex_basis`（`Px`/`Percent`）与 `Auto` 回退、`avail_inner_*` 按容器自身 `max_inner_*` 截断、W3C §4.5 自动最小尺寸（`Overflow::Visible` 与非 `Visible` 分支及未收缩场景惰性 `MinContent` 不引入多余测量）、`NoWrap`/`Wrap`/`WrapReverse` 多行分拆（含 `column_gap`/`row_gap`）以及不定主轴单行/多行容器的统一 §9.7 目标主轴尺寸。
  4. **W3C §9.7 弹性伸缩冻结循环（`REQ-04`、`D-05`）**：覆盖 `flex_grow` 正自由空间比例分配、加权 `flex_shrink`（按 `flex_shrink * inner_flex_base`）负自由空间收缩、多轮连环触碰 `min`/`max` 冻结重分配、总因子 `< 1.0` 未满比例语义、零内基值防除零、无死循环、无 `NaN` 或负尺寸，以及基础主轴/交叉轴子项定位。
  5. **多趟协商文本缓存零冗余与隔离边界（`REQ-07` 子集、`REQ-08`、`D-08`）**：包含端到端 `LayoutTree::compute_incremental` 集成测试，验证嵌套文本在 Flex 收缩下自动折行撑高交叉轴且命中 `@text.MeasureCache`（断言精确 `VirtualTextMeasurer::measure_calls()` 无多余重复测量，含定高 `Row` 溢出/兄弟拉伸不触发冗余重测），且 `VirtualTextMeasurer::assert_clean()`、`LayoutTree::diagnostics().is_clean()`、`@delta.Runtime::diagnostics().is_clean()` 全部归零；全任务仅触碰 `src/flex/` 与 `docs/layout-flex-solver/`，`.deps/delta` 零改动。
- **判定标准与完成条件**：
  - `M-01` 全部实现与白盒/黑盒测试完成并留下检查点提交，验收证据写入 `docs/layout-flex-solver/evidence/cycle-1/`；
  - `C-01`（`bash scripts/ci.sh`）在 `native` / `js` / `wasm-gc` 三后端 100% 通过、零警告、`.mbti` 零漂移；
  - `C-02` 全部静态检查（全形态零 `extern`、`src/flex/moon.pkg` 严格导入边界、路径零越界、`.deps/delta` 零改动）退出码 `0`；
  - 工作者自查通过后可标 `M-01` 为 `待审`（由验收者独立复验并决定是否退休 `R-03` 及标 `已完成`）。
- **下一圈可二元判定的预期**：
  1. **推进预期 1**：`src/flex/` 全部 M-01 模块与 `src/flex/pkg.generated.mbti` 创建完成，`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端零警告 100% 通过且 `src/flex` 新增单测全部执行通过。
  2. **推进预期 2**：`C-02` 全套静态检查（零 `extern`、`moon.pkg` 严格导入、路径零越界、`.deps/delta` 零改动）全部退出码 `0`，且嵌套文本在 Flex 收缩折行场景下通过精确 `VirtualTextMeasurer::measure_calls()` 断言与三重诊断归零。
  3. **质量预期 3**：干净克隆独立验收对 W3C §9.2–9.4 / §4.5 / §9.7、`BoxSizing` × `aspect_ratio` 与文本缓存计数对抗审查零阻塞实现缺陷（或精准暴露局部缺陷进入单圈闭环）。
- **预计投入**：工作者 `M-01 Step 1` 约 `6–9 分钟`；验收者 Cycle 1 约 `3–4 分钟`。

## 门禁

- **当前应红（完成 `M-01 Step 1` 前）**：
  - `src/flex/` 尚不存在，`C-02` 的 `src/flex/*.mbt` 与 `src/flex/moon.pkg` 检查在未创建包前失败。
- **完成应绿（`M-01 Step 1` 提交后）**：
  - `C-01`：`bash scripts/ci.sh`（`native` / `js` / `wasm-gc` 三后端零警告全绿、`.mbti` 零漂移、`.deps/delta` 零改动）
  - `C-02`：`src/flex/` 全形态零 `extern` 扫描、`src/flex/moon.pkg` 严格导入边界检查、路径零越界检查（`522b44a0bee83ea800ae0266f67ab135487987c7..HEAD` 仅含 `src/flex/` 与 `docs/layout-flex-solver/`）、`git -C .deps/delta diff --exit-code`
- **不得退化**：
  - 既有 6 个子包 `84/84` 测试在三后端 100% 通过、零警告；
  - `src/geom/`、`src/style/`、`src/text/`、`src/tree/`、`src/wire/`、根包 `src/`、`moon.mod`、`scripts/`、`.deps/delta` 均零改动。

## 工作者提案

（待 `M-01 Step 1` 工作者填写）
