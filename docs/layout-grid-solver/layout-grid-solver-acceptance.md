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

- **本步做了什么（`M-02 Step 1`，代码检查点 `a472718257c2beffe597ddd67d337156434230e6`）**：
  1. **先红复现**：将 Cycle 1 门禁列出的 4 项「当前应红」语义（不定容器 `fr` 反推被容器 `min_width`/`max_width` 夹紧重算、跨多条 `fr` 轨子项最小贡献按 `fr` 比例分摊、`Baseline` 对齐组 `max_ascent + max_descent` 撑高 `Auto` 行轨、双轴 `Auto` + `aspect_ratio` 随行内拉伸宽推导块轴高）写成确定性测试并实跑确认 4/4 失败（同时暴露出 `height: Auto` 在外部 `available_height = Definite(v)` 下被 `stretch_auto_tracks` 误拉伸至视口高度、以及 `MaxContent + max_width` 小内容误膨胀至 `max_width` 两项隐蔽缺陷）。
  2. **完整实现 W3C §11 轨道求解与协同优化（`src/grid/track_sizing.mbt`、`src/grid/solver.mbt`、`src/grid/types.mbt`）**：
     - 补齐 W3C §11.5 Step 2 `min-content` 贡献子步（`overflow != Visible` 子项跨 `min-content` 轨保护），修复 `distribute_extra_space_to_tracks` Phase 2 的 `found` 标志；
     - 完整实现 W3C §11.5 Step 4 `distribute_extra_space_to_flex_tracks`：跨 `Fr` 轨道的多轨子项将最小/`min-content`/`max-content` 贡献按 `fr` 比例分摊至所跨弹性轨道（全 `0fr` 安全均分无 `NaN`）；
     - 修正 `expand_flexible_tracks` 在 `MaxContent` 下跳过 `0fr` 轨避免其 `base_size` 误推相邻 `1fr` 轨道；
     - 修正 `col_initial_available`（`MaxContent` 下不提前把 `max_w` 转为 `Definite(max_w)` 防止小内容虚胀）、`row_initial_available`（`height: Auto` 时行自由空间保持 indefinite `MaxContent`/`MinContent` 不误受外部视口高度拉伸）及 `stretch_auto_tracks` 仅在具有确定 `stretch_target`（容器定高或 `min_height` 夹紧）时拉伸 `Auto` 轨道；
     - 在列/行轴实现不定容器被 `min_*`/`max_*` 夹紧或存在百分比轨道/百分比 `gap` 时的单次有界重解析（覆盖列/行 `fr`、`minmax` 与 `AlignContent::Stretch` `Auto` 行）；
     - 实现按需列测量 `item_axis_measure_needs`（消除定宽 `[1fr]` 列下冗余 `MaxContent` 文本测量）与行轴 `Baseline` shim 聚合（将同行 `Baseline` 项的 `row_max_ascent[r] - ascent_i` 计入行高贡献，支持显式高度文本及嵌套容器首行基线探测）。
  3. **区域对齐、`aspect_ratio` 与绝对定位完善（`src/grid/alignment.mbt`）**：
     - 统一在 `prepare_item_column_targets`、`layout_and_align_in_flow_items`、`layout_absolute_items`、`track_sizing.mbt` 与 `solver.mbt` 中先夹紧显式轴再经 `aspect_ratio` 推导另一轴；
     - 修复双轴 `Auto` + `aspect_ratio` 项随行内拉伸宽推导块轴高且不被 `AlignItems::Stretch` 破坏宽高比（同时支持水平 `margin: auto` 时由块轴拉伸反推宽），以及绝对定位双 `inset` + `aspect_ratio` 推导。
  4. **全维度白盒/黑盒测试矩阵与自查（`src/grid/track_sizing_wbtest.mbt`、`src/grid/grid_m02_test.mbt`）**：
     - 新增 `5` 项白盒测试与 `11` 项黑盒/端到端集成测试（`src/grid` 测试总数 `16 -> 32`，全仓 `100 -> 116`），完整覆盖 `REQ-04`–`REQ-08` 与 `R-03`/`R-04` 全部断言（含 1,101 节点 `LayoutTree` 嵌入式 Grid + `RelayoutBoundary` 局部重排 `visited_nodes < 20` + `1.5x` 高分屏无缝像素对齐 + 三重诊断归零，以及对抗自查新增的 `SpaceBetween extra_gap + 负隐式轨道` 绝对定位、嵌套 Grid 显式高基线向上传播与反向 `aspect_ratio` 复合场景）。
  5. **交付自查与格式化隔离**：运行 `moon fmt ./src/grid`、`bash scripts/update-mbti.sh`（`.mbti` 零漂移）、三后端 `moon test --target {native,js,wasm-gc} ./src/grid`（`32/32` 全绿）、全仓 `bash scripts/ci.sh`（三后端 `116/116` 全绿零警告）及静态 `C-03` 检查（0 `extern`、0 越界文件、仅允许生产依赖、`.deps/delta` 零改动），并将 `M-02` 标为 `待审`。
- **实际投入**：约 `10 分钟`（符合预计 `8–12 分钟`），硬预算消耗 `0 美元`。
- **对照预期的完成情况**：
  1. 预期 1（三后端 `bash scripts/ci.sh` 零警告全绿、`.mbti` 零漂移、零 `extern`、零路径越界、`.deps/delta` 零改动）：已达成，待验收者复验（证据：`docs/layout-grid-solver/evidence/cycle-2/m02-step1-verify.txt`）。
  2. 预期 2（完整覆盖 `REQ-04`–`REQ-08` 全部不变量与 1,101 节点增量/高分屏/三重归零集成断言，支持退休 `R-03` 与 `R-04`）：已达成，32/32 `src/grid` 测试在三后端全部通过，待验收者复验。
  3. 预期 3（完成自查、检查点提交并标 `M-02` 为 `待审`）：已达成（代码检查点 `a472718257c2beffe597ddd67d337156434230e6` 已推送至 `origin layout-grid-solver`，`M-02` 已标 `待审`）。
- **进度量的本步值及来源**：`remaining-milestones(down)` 仍为 `2`（`M-02` 已标 `待审`，待 Cycle 2 独立验收通过后由验收者推进至 `1` 并退休 `R-03`、`R-04`）。
- **下一步提案及理由**：若 Cycle 2 验收通过（`M-02` -> `已完成`，`R-03`/`R-04` -> `已退休`），进入 **`M-03 Step 1`**（普通合并最新 `origin/main` 无 rebase、全量 `bash scripts/ci.sh` 与静态隔离检查、推送分支并创建合并 PR 至 `main`，完成 `origin/main` 独立干净克隆自查并标 `M-03` 为 `待审`），退休最后一项风险 `R-05`。
- **复评或换量提案**：无（进度正常，估算 `C = 5` 与当前进度完全吻合，所有决定 `D-01..D-06` 均被实测印证无需修订）。
- **向主 agent 提过的问题及得到的回答**：无（设计文档、Task 与 Cycle 1 验收记录已清晰界定全部语义，无需额外澄清）。
