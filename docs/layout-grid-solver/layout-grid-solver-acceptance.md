# 验收记录：layout-grid-solver

## 未闭合缺陷

无（Cycle 1 独立验收已于代码提交 `da542ded63a1536de7918f9c00b77be004713401` 干净克隆上复验通过，`M-01` 标为 `已完成`，风险 `R-02` 标为 `已退休`，无 `M-01` 阻塞实现缺陷或验证缺口）。

## 根因与范围

- **Cycle 1 核验结论**：`接受`（`M-01` -> `已完成`，`milestones: 1/3`，`risks: 2/5`，`progress: remaining-milestones(down): 3, 2`）。
- **干净克隆复验与对抗审查证据**（`docs/layout-grid-solver/evidence/cycle-1/c1-acceptance-verify.txt`）：
  - 在最后代码提交 `da542de` 独立干净克隆上运行 `bash scripts/ci.sh`：`native` / `js` / `wasm-gc` 三后端 `100/100` 全绿（原 `84` + `src/grid` `16`）、零警告、`.mbti` 零漂移、`.deps/delta` 零改动；
  - 静态隔离核验：`0` `extern`、`0` 越界路径、`src/grid/moon.pkg` 生产依赖仅 `{geom, style, tree}`（严格属于允许 4 包子集，工作者将 `text` 移入 `for "test"` 的偏离完全满足 `REQ-01` 与 `--deny-warn` 目的）；
  - 独立对抗探针（`B-02` 原反例、倒序/相等负线、跨零 `Span`、`Repeat(0)`、四模式 2D 多跨度混合、`0fr`、空显式纯负线网格）在干净克隆三后端 `20/20` 全部通过。
- **当前剩余范围与风险**：
  - 待退休风险：`R-03`、`R-04`（`M-02`），`R-05`（`M-03`）；
  - 严格路径隔离：仅允许新建与修改 `src/grid/` 与 `docs/layout-grid-solver/`，严禁触碰其它子包、根包 `src/`、脚本或 `.deps/delta`，保持 100% 纯 MoonBit 零 `extern`。

## 下一步要达成的结果

- **所属里程碑与步**：`M-02 Step 1`（完整 W3C §11 轨道求解、区域对齐/基线、绝对定位与全维度三后端测试矩阵，退休 `R-03` 与 `R-04`）。
- **要成立的不变量与输入范围**：
  1. **W3C §11.4–11.5 轨道初始化与固有尺寸求解（`REQ-04`、`D-04`、`R-03`）**：
     - 完整覆盖定长 `Px`、百分比 `Percent`、`Fr`、`MinMax`、`Auto`、`MinContent`、`MaxContent`、`Repeat` 混合轨道；
     - 容器宽/高未定时百分比轨道回退 `Auto`、百分比 `gap` 先按 `0.0` 估算，得出容器最终内尺寸后执行至多一次有界重解析且不振荡；
     - `span == 1` 与按 `span = 2, 3, 4, ...` 升序分批的跨多轨固有尺寸公平分摊，严格不突破既有有限 `growth_limit`，且对同 `span` 批次内子项枚举顺序无关；
     - 跨 `Fr` 弹性轨道的多轨子项（`span >= 2`）满足 W3C §11.5 步骤 3：在最小内容或受限容器下，其最小贡献按 `fr` 比例分摊至所跨弹性轨道（不得将所跨 `fr` 轨留在 `0`）；
     - 遵循 CSS Grid §6.6 `overflow == Visible` 与 `overflow != Visible`（`Hidden`/`Scroll`/`Clip`）的自动最小尺寸区分，同时保留 `MinContent` 最小轨对内容最小尺寸的保护；
     - 列->行两阶段协商中，嵌套多行折行文本按已解列宽折行撑高行高，并在 `ComputeSize` -> `PerformLayout` 过程中精确命中 `@text.MeasureCache`（由 `VirtualTextMeasurer::measure_calls()` 精确断言无冗余跨界测量，且销毁后 `active_shaped_count() == 0`）。
  2. **W3C §11.6–11.8 Maximize、`Fr` 冻结/反推、轨道分布与 `gap`（`REQ-05`、`D-04`、`D-05`、`R-03`）**：
     - Maximize Tracks 在确定正自由空间下均分增宽至有限 `growth_limit`；
     - `Fr` 迭代冻结精确处理高基础尺寸轨道触发冻结（`unit_fr * f < base_size`）、`sum(fr) < 1.0` 留白、以及 `0fr` 零除零 `NaN`；
     - 不定容器（`MaxContent`）下 `fr` 固有尺寸反推同时覆盖常规 `fr`、跨 `fr` 轨子项与微小 `fr`（如 `0.001fr`）零无限膨胀；当容器存在 `min_width`/`max_width`（或 `min_height`/`max_height`）导致最终容器尺寸被夹紧偏离反推值时，弹性轨道按夹紧后的确定容器内尺寸重新求解（不得残留未夹紧前的轨道宽/高）；
     - 完整验证 `JustifyContent`（全部 6 变体）与 `AlignContent`（全部 7 变体，含 `Stretch` 对行 `Auto` 轨拉伸及单轨/负自由空间边界），以及定长与百分比 `column_gap`/`row_gap`。
  3. **合并网格区域内子项尺寸、5 种对齐、行基线聚合与 `content_size`（`REQ-06`、`D-05`、`R-04`）**：
     - 合并网格区域内精确应用 `BoxSizing`（`BorderBox`/`ContentBox`）、百分比 `padding`/`border`/`margin`、`min`/`max` 夹紧、`margin: auto`（双 `auto` 居中、单侧 `auto` 推挤且优先于对齐）与 `aspect_ratio`（含双轴 `Auto` + `aspect_ratio` 项随行内拉伸宽推导块轴高，不被 `AlignItems::Stretch` 破坏宽高比）；
     - 验证块轴 5 种对齐（`Stretch`/`FlexStart`/`FlexEnd`/`Center`/`Baseline`）；
     - `Baseline` 对齐满足 `D-05` 第 3 项不变量：行轨尺寸阶段将同行 `Baseline` 参与项的 `row_max_ascent + row_max_descent` 纳入行高需求防止溢出，定位阶段全部参与项基线精确对齐至 `area_y + row_max_ascent[r]`（不重复计入上外边距），容器向上导出的 `first_baseline` 与首含基线行或按 `(row_start, col_start)` 的首个流内项一致；
     - 精确计算未裁剪可见流内与绝对定位子内容撑开的 `content_size`；`ComputeSize` 阶段严格无提交位置/边副作用。
  4. **`Position::Absolute` 网格区域绝对定位（`REQ-07`、`D-06`、`R-04`）**：
     - 绝对定位子项不占用流内单元、不触发隐式轨道扩展；
     - 依据 `GridPlacement` 在显式/隐式网格线上精确解析包含块（负线相对显式轨道数映射再平移 `+neg_implicit`），准确区分起始边与结束边以排除相邻外部 `gap` 与 `extra_gap`；`Auto` 线与越界线回退至容器 padding box 边界；
     - 包含块内完整支持 `inset`（双边拉伸、单边锚定、双 `Auto` 静态对齐）、`width`/`height`、`min`/`max`、`aspect_ratio`、`margin: auto` 并计入容器 `content_size`。
  5. **全维度矩阵与 `LayoutTree` 增量/高分屏/零泄漏集成验证（`REQ-08`、`R-03`、`R-04`）**：
     - 覆盖 `LayoutTree` 下 1,000+ 节点中内嵌 Grid + `RelayoutBoundary` 局部变更（断言 `SolverStats` 访问节点数与增量变更数仅为局部子树 `O(|Δ_layout|)` 而非全树 `O(N)`）；
     - 覆盖 `1.5x` 高分屏像素对齐无缝与 `tree.diagnostics().is_clean()`、`rt.diagnostics().is_clean()`、`measurer.assert_clean()` 三重严格归零。
- **判定标准与完成条件**：
  - 上述 5 组不变量均有确定性白盒/黑盒单元测试与端到端集成测试覆盖，几何误差 `<= 1e-6`，轨道失真、无限膨胀、`NaN` 污染、冗余测量与句柄泄漏残余均为 `0`；
  - `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 100% 通过、零警告、`.mbti` 零漂移；
  - 静态隔离门禁全绿（仅改动 `src/grid/` 与 `docs/layout-grid-solver/`、零 `extern`、仅允许生产依赖、`.deps/delta` 零改动）；
  - 产出检查点提交与「工作者提案」，满足条件时将 `M-02` 标为 `待审`（退休 `R-03`、`R-04` 证据就绪）。
- **下一圈（Cycle 2）可二元判定预期**：
  1. `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部通过、零警告、`.mbti` 零漂移、零 `extern`、零路径越界、`.deps/delta` 零改动。
  2. `src/grid/` 测试矩阵完整覆盖 `REQ-04`–`REQ-08` 全部核心场景（含跨 2~4 轨分摊不破 `growth_limit`、跨 `fr` 轨最小贡献、`Fr` 冻结/`sum(fr)<1`/微小 `fr` 反推与 `min`/`max` 重算、不定容器百分比轨道/`gap` 单次重解析、多行文本折行 `MeasureCache` 计数断言、5 种对齐/`Baseline` 行高聚合与首行基线传播/`margin: auto`/双轴 `Auto` `aspect_ratio`、绝对定位带 `gap` 起止边区分与 padding box 回退、溢出 `content_size`、以及 1,000+ 节点 `LayoutTree` `RelayoutBoundary` 局部重排 + `1.5x` 像素对齐 + 三重诊断归零），全部断言通过，支持退休 `R-03` 与 `R-04`。
  3. 工作者在提交检查点前完成自查并标 `M-02` 为 `待审`。
- **预计投入**：工作者约 `8–12 分钟`（1 步），验收者约 `4–5 分钟`（1 圈），硬预算消耗 `0 美元`。

## 门禁

- **当前应红（`M-02` 尚未补齐上述未覆盖语义与测试矩阵）**：
  - 不定容器 `fr` 反推被容器 `min_width`/`max_width` 夹紧后弹性轨道重算断言；
  - 跨多条 `fr` 轨子项最小贡献按 `fr` 比例分配至弹性轨道断言；
  - `Baseline` 对齐组 `max_ascent + max_descent` 撑高 `Auto` 行轨断言；
  - 双轴 `Auto` + `aspect_ratio` 项随拉伸宽推导块轴高断言；
  - `M-02` 全维度 W3C/Taffy 与 1,000+ 节点增量/文本折行 `MeasureCache` 矩阵。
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
- **不得退化**：`M-01` 全部显隐式拓扑与 W3C §8 四模式放置测试及既有 `src/geom`、`src/style`、`src/text`、`src/tree`、`src/wire` 全量 `84` 项测试在三后端全部通过、零警告、`.mbti` 零漂移、`.deps/delta` 零改动。

## 工作者提案

（待 `M-02 Step 1` 工作者填写）
