# 验收记录：layout-grid-solver

## 未闭合缺陷

无（立项 `d1` 独立评审已通过，尚未进入实现圈）。

## 根因与范围

- 立项阶段基线 `da149df7a5618ac304430034c2a29e53a9bed623` 门禁 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 `84/84` 全绿、零警告、`.mbti` 零漂移、`.deps/delta` 零改动。
- 风险 `R-01` 已退休；待退休风险：`R-02`（`M-01`）、`R-03`/`R-04`（`M-02`）、`R-05`（`M-03`）。
- 严格路径范围：仅允许新建与修改 `src/grid/` 与 `docs/layout-grid-solver/`；`src/grid/moon.pkg` 生产依赖仅限 `fluxionlab/layout/geom`、`fluxionlab/layout/style`、`fluxionlab/layout/text`、`fluxionlab/layout/tree`（测试可按需 `for "test"` 导入 `fluxionlab/delta`），全部代码 100% 纯 MoonBit 零 `extern`。

## 下一步要达成的结果

- **所属里程碑与步**：`M-01 Step 1`（竖切片——`src/grid/` 包骨架、显隐式拓扑、W3C §8 放置与基础端到端 Grid 求解）。
- **要成立的不变量与输入范围**：
  1. **包与接口契约（`REQ-01`）**：在 `src/grid/` 建立包 `fluxionlab/layout/grid`，公开 `compute_grid_layout(ctx : @tree.LayoutContext, node_id : @geom.LayoutNodeId, input : @tree.LayoutInput) -> @tree.LayoutOutput` 与实现 `@tree.ChildSolver` 的 `GridSolver`（对 `Display::Grid` 调用 `compute_grid_layout`，对 `Display::None` 返回零输出，对非 `Grid` 节点按 `D-01` 兼容标准盒模型与 `SizingMode` 语义）；`src/grid/moon.pkg` 生产依赖严格限于 4 个允许包；全部代码零 `extern`；`src/grid/pkg.generated.mbti` 经 `bash scripts/update-mbti.sh` 生成且零漂移。
  2. **显隐式轨道拓扑与原点归一化（`REQ-02`、`D-02`）**：显式与隐式模板均经 `@style.GridTrackSize::expand_tracks` 展开（无残余 `Repeat`，空自动模板回退 `[Auto]`）；Origin-Zero 正负 1-based `GridLine::Index`、`Span(n>=1)`、`Auto` 解析符合 W3C §8.3；正负越界隐式轨道扩展后统一 `+neg_count` 归一化至 `0..total_tracks-1`，负侧与正侧隐式轨道按欧几里得余数循环取自动轨道模板。
  3. **W3C §8.5 四步自动放置与占用矩阵（`REQ-03`、`D-03`、`R-02`）**：过滤 `Display::None`、分离 `Position::Absolute`、流内项按 `(order, dom_index)` 稳定排序；在 `Row`、`Column`、`RowDense`、`ColumnDense` 全部 4 种模式下严格执行 W3C §8.5 四步放置（含步骤 3 纳入全部未放置次轴确定项、步骤 3/4 负隐式网格边界 `[min_s, max_s)` 与游标 `(min_p, min_s)`）；极端越界场景（负索引 `-5`、空显式模板、`span > explicit_cols`、跨行/跨列多洞稠密回填）零越界、零重叠、零错位。
  4. **端到端竖切求解（`REQ-04`/`REQ-05`/`REQ-06` 基础切片）**：通过 `LayoutTree::compute_incremental` 与 `GridSolver` 端到端跑通定长 `Px`、百分比 `Percent`、基础 `Auto`、`Fr` 与定长 `gap` 的网格容器布局并输出精确 `LayoutFrame`（含 `ComputeSize` 不污染提交状态）。
- **判定标准与完成条件**：
  - 白盒与黑盒测试覆盖上述全部拓扑、四模式放置、极端越界场景与基础端到端 `LayoutTree` 求解；
  - `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 100% 通过、零警告、`.mbti` 零漂移；
  - 静态隔离门禁全绿（改动路径严格限于 `src/grid/` 与 `docs/layout-grid-solver/`、零 `extern`、4 个允许生产依赖、`.deps/delta` 零改动）；
  - 产出本步检查点提交与「工作者提案」，满足条件时将 `M-01` 标为 `待审`（退休 `R-02` 证据就绪）。
- **下一圈（Cycle 1）可二元判定预期**：
  1. `src/grid/` 建包并经 `bash scripts/update-mbti.sh` 生成 `src/grid/pkg.generated.mbti`，`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部通过、零警告、零路径越界、零 `extern`。
  2. `src/grid/` 白盒与黑盒测试矩阵覆盖正负索引（含 `-5` 负越界）、空显式模板、`span > explicit_cols`、`order` 稳定排序、`Display::None` 过滤与全部 4 种 `GridAutoFlow` 模式（含未放置次轴确定项撑开隐式列与多洞稠密回填），且端到端接入 `LayoutTree::compute_incremental` 输出精确网格坐标，无越界与错位，支持退休 `R-02`。
  3. 工作者在提交检查点前完成自查并标 `M-01` 为 `待审`。
- **预计投入**：工作者约 `5–8 分钟`（1 步），验收者约 `3–4 分钟`（1 圈），硬预算消耗 `0 美元`。

## 门禁

- **当前应红（尚未建包与实现 `src/grid/`）**：
  ```bash
  test -f src/grid/moon.pkg && test -f src/grid/pkg.generated.mbti
  moon test --target native ./src/grid
  ```
- **完成应绿**：
  ```bash
  bash scripts/ci.sh
  moon test --target native ./src/grid
  moon test --target js ./src/grid
  moon test --target wasm-gc ./src/grid
  ! grep -rnE '\bextern\b' src/grid
  ! git diff --name-only origin/main..HEAD | grep -vE '^(src/grid/|docs/layout-grid-solver/)'
  git -C .deps/delta diff --exit-code
  ```
- **不得退化**：既有 `src/geom`、`src/style`、`src/text`、`src/tree`、`src/wire` 全量 `84/84` 测试在 `native` / `js` / `wasm-gc` 三后端全部通过、零警告、`.mbti` 零漂移、`.deps/delta` 零改动。

## 工作者提案

- **检查点提交**：`da542ded63a1536de7918f9c00b77be004713401`（`feat(grid): implement M-01 topology, W3C §8 auto-placement, and end-to-end GridSolver`，随后的文档提交同步落盘 `M-01` `待审` 标记、证据与记录）。
- **本步完成了什么**：
  1. **包与接口契约（`REQ-01`、`D-01`）**：新建 `src/grid/moon.pkg`（生产依赖严格限于 `fluxionlab/layout/geom`、`fluxionlab/layout/style`、`fluxionlab/layout/tree`，均在 4 个允许生产依赖包集合内；测试专用 `for "test"` 导入 `fluxionlab/delta` 与 `fluxionlab/layout/text` 以避免 `--deny-warn` 未使用包告警）；实现 5 个单一职责模块 `types.mbt`、`placement.mbt`、`track_sizing.mbt`、`alignment.mbt`、`solver.mbt`；公开 `compute_grid_layout` 与 `GridSolver`（`GridSolver::new()`、`GridSolver::compute_container` 与 `pub impl @tree.ChildSolver for GridSolver`，支持 `Display::Grid`、`Display::None` 零输出及非 `Grid` 节点标准盒模型/块级回退）；经 `bash scripts/update-mbti.sh` 自动生成 `src/grid/pkg.generated.mbti` 且零漂移；全部代码 100% 纯 MoonBit 零 `extern`。
  2. **显隐式拓扑与原点归一化（`REQ-02`、`D-02`）**：实现 `@style.GridTrackSize::expand_tracks` 展平嵌套 `Repeat`、空自动轨道模板回退 `[Auto]`、Origin-Zero 正负 1-based `GridLine::Index` / `Span` / `Auto` 全 9 组合解析、正负越界扩展 `+neg_count` 归一化及正负双侧欧几里得余数循环隐式轨道模板匹配。
  3. **W3C §8.5 四步自动放置与有符号二维占用矩阵（`REQ-03`、`D-03`、`R-02`）**：实现支持任意正负坐标动态扩容的 `OccupancyGrid`、`Display::None` 过滤、`Position::Absolute` 脱离流分离、按 `(order, dom_index)` 稳定排序，以及 `Row`/`Column`/`RowDense`/`ColumnDense` 全部 4 种模式的 W3C §8.5 四步放置（含步骤 2 同主轴游标/稠密回填、步骤 3 吸收全部未放置次轴确定项与 `max_auto_s_span` 扩宽、步骤 4 负隐式网格游标 `(min_p, min_s)` 与稀疏/稠密扫描）。
  4. **端到端竖切与基础 W3C §11 / §9.1 骨架（`REQ-04`–`REQ-07` 竖切）**：接入 `LayoutTree::compute_incremental`，实现 `Px`/`Percent`/`Auto`/`Fr`/`MinMax`/`Repeat` 与 `gap` 的两阶段（列->行）轨道求解（含固定轨跳过冗余子项探测以保护 `MeasureCache`）、`JustifyContent`/`AlignContent` 分布、区域内对齐/基线与 `Position::Absolute` 网格线锚定骨架，严格保证 `ComputeSize` 不污染提交状态。
  5. **白盒与黑盒测试矩阵**：编写 `src/grid/placement_wbtest.mbt`（9 个白盒测试，含成对不重叠断言 `assert_no_overlaps`、极端负索引 `-5`、空模板、`span > explicit_cols`、Step 2/3/4 稀疏/稠密多洞回填与 `Column` 负行扩宽）与 `src/grid/grid_test.mbt`（7 个端到端黑盒集成测试，覆盖定长/百分比/`Fr`/`Repeat`/`Auto`/`gap`/负越界移位/`RowDense`/`ColumnDense`/`Display::None` 动态切换/`ComputeSize` 无污染探针/嵌套 Grid/非 Grid 盒模型及 `LayoutTree`/`Runtime`/`VirtualTextMeasurer` 三重诊断归零）。
- **实际投入**：工作者约 `7 分钟`（1 步），硬预算消耗 `0 美元`。
- **对照预期的完成情况**：
  - 预期 1（建包、生成 `.mbti`、三后端 CI 全绿零警告零越界零 `extern`）：已达成——`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 `100/100` 通过（原 `84` + 新增 `16`），`0` 警告、`.mbti` 零漂移、`0` `extern`、`0` 越界路径、`.deps/delta` 零改动（证据：`docs/layout-grid-solver/evidence/cycle-1/m01-step1-verify.txt`）。
  - 预期 2（白盒与黑盒矩阵覆盖 `-5` 负越界、空显式模板、`span > explicit_cols`、`order`、`Display::None`、全部 4 种 `GridAutoFlow` 及端到端 `LayoutTree` 坐标）：已达成，支持退休 `R-02`。
  - 预期 3（自查并提交检查点、标 `M-01` 为 `待审`）：已达成——已在 `docs/layout-grid-solver/layout-grid-solver.md` 将 `M-01` 标为 `待审`。
- **进度量的本步值及来源**：待验收者独立复验确认（若 `M-01` 验收通过，`remaining-milestones(down)` 由 `3 -> 2`，`R-02` 退休；当前 `src/grid` 新增 16/16 测试、全仓 100/100 三后端全绿，来源：`docs/layout-grid-solver/evidence/cycle-1/m01-step1-verify.txt`）。
- **下一步提案及理由**：建议 `M-01` 验收通过后进入 **`M-02 Step 1`**——对照 W3C CSS Grid Level 1 §11 / §9.1 逐项深化与打磨轨道尺寸求解（含多轨 `span=2..4` 复杂分摊、有限 `growth_limit` 截断、跨 `fr` 轨分摊、未定容器百分比轨道/`gap` 单次重解析、`Fr` 迭代冻结与 `sum(fr)<1`、微小 `fr` 固有尺寸反推、行基线组合成高撑高行高、区域内 5 种对齐/`margin: auto`/`aspect_ratio`/`min`/`max`/`BoxSizing`、绝对定位带 `gap` 起止边区分与 `inset` 求解、嵌套多行文本折行 `MeasureCache` 精确计数断言，以及 1,000+ 节点 `LayoutTree` `RelayoutBoundary` / `1.5x` 像素对齐 / 三重诊断归零集成测试），以退休 `R-03` 与 `R-04`。
- **复评或换量提案**：无（进度量 `remaining-milestones(down)` 与估算 `C = 5` 当前准确有效）。
- **向主 agent 提过的问题及得到的回答**：无（Task、设计与项目规则无歧义）。
