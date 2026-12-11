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

（待 `M-01 Step 1` 工作者完成后填写。）
