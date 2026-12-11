# 验收记录：layout-geom-and-style

## 未闭合缺陷

无（Cycle 1 独立验收通过，`M-01` 已标为 `已完成`，`R-02` 已退休，无阻塞实现缺陷与验证缺口）。

## 根因与范围

无（Cycle 1 零实现缺陷）。

## 下一步要达成的结果

- **所属里程碑与步**：`M-02 / Step 1`（`src/style/` 盒模型、Flexbox、CSS Grid 样式与 `BoxStyle`，覆盖核心目标 2 / REQ-05..REQ-07，并退休风险 `R-03`）。
- **要成立的不变量与输入范围**：
  1. **子包隔离与纯 MoonBit（D-01 / REQ-08）**：仅新建与修改 `src/style/` 与 `docs/layout-geom-and-style/`（不回退或无故改动已完成的 `src/geom/`，严禁修改根包 `src/` 既有文件、`moon.mod`、`scripts/` 或 `.deps/delta`）；`src/style/moon.pkg` 仅导入 `"fluxionlab/layout/geom"`；源码零 `extern "js"` / `extern "C"`。
  2. **基础尺度、盒模型与双轴 `Overflow`（D-03 / D-06 / REQ-05）**：
     - 完整提供 `AvailableSpace`（`Definite(Double)`、`MinContent`、`MaxContent`）、`Dimension`（`Auto`、`Px(Double)`、`Percent(Double)`）、`LengthPercentage`（`Px(Double)`、`Percent(Double)`）、`DimensionEdges`、`LengthPercentageEdges`、`BoxSizing`（默认 `BorderBox`、`ContentBox`）、`Display`（`Flex`、`Grid`、`Block`、`None`）、`Position`（`Relative`、`Absolute`）、`Overflow`（`Visible`、`Hidden`、`Scroll`、`Clip`）与 `OverflowAxes`（X/Y 双轴，默认双轴 `Visible`）；
     - 所有含 `Double` 载荷的枚举为只读 `pub enum`（外部可模式匹配，不能绕过净化函数构造 `NaN`/`±Inf`/`-0.0`）；
     - 全包 `Percent(Double)` 统一采用 `0.0..1.0` 比例制；`AvailableSpace::definite` 对有限值夹紧 `>= 0.0`、`+Inf` 归 `MaxContent`、`NaN`/`-Inf` 归 `Definite(0.0)`；`Dimension::px`/`percent` 允许负有限值并过滤 `NaN`/`±Inf`/`-0.0`；`LengthPercentage::px`/`percent` 夹紧非负有限值；`Dimension::resolve(basis)` 与 `LengthPercentage::resolve(basis)` 对 `NaN`/`±Inf`/负 `basis` 按 `0.0` 处理且乘法溢出受净化保护。
  3. **Flexbox 完整样式与 CSS Grid 核心样式（D-07 / REQ-06）**：
     - Flexbox 完整 6 枚举：`FlexDirection`（`Row`/`RowReverse`/`Column`/`ColumnReverse`）、`FlexWrap`（`NoWrap`/`Wrap`/`WrapReverse`）、`JustifyContent`（`FlexStart`/`FlexEnd`/`Center`/`SpaceBetween`/`SpaceAround`/`SpaceEvenly`）、`AlignItems`（`Stretch`/`FlexStart`/`FlexEnd`/`Center`/`Baseline`）、`AlignSelf`（`Auto` + 全部对齐项）、`AlignContent`（`Stretch`/`FlexStart`/`FlexEnd`/`Center`/`SpaceBetween`/`SpaceAround`/`SpaceEvenly`），均实现 `Eq`、`Hash`、`Debug`；
     - CSS Grid 核心 6 组类型：`GridMinTrack`（`Auto`/`MinContent`/`MaxContent`/`Px`/`Percent`，非负有限净化）、`GridMaxTrack`（`Auto`/`MinContent`/`MaxContent`/`Px`/`Percent`/`Fr`，非负有限净化）、`GridTrackSize`（单轨道、`MinMax(GridMinTrack, GridMaxTrack)` 与 `Repeat(Int32, Array[GridTrackSize])`）及 `expand_tracks` 扁平展开（含 `count <= 0` 展开为空、嵌套 `Repeat` 与递归深度保护）、`GridAutoFlow`（`Row`/`Column`/`RowDense`/`ColumnDense`）、`GridLine`（只读 `pub enum`：`Auto`/`Index(Int32)`/`Span(Int32)`，`index(0)` 归一为 `Auto`，`span(n)` 夹紧 `>= 1`）、`GridPlacement`（行/列起止线，默认全 `Auto`）。
  4. **统一 `BoxStyle` 与 `RelayoutBoundary` 候选资格纯函数谓词（D-08 / REQ-07）**：
     - `BoxStyle` 私有字段 + `#derive(Eq, Hash, Debug)`，聚合 REQ-07 全部字段，`BoxStyle::default()` 逐字段严格符合 `D-08` 默认值表（含 `display = Display::Flex`、`position = Position::Relative`、`box_sizing = BoxSizing::BorderBox`、`overflow = OverflowAxes::visible()`、6 个尺寸字段全 `Dimension::Auto`、`aspect_ratio = None`、`margin = DimensionEdges::zero()`、`padding`/`border = LengthPercentageEdges::zero()`、`inset = DimensionEdges::auto()`、`row_gap`/`column_gap = LengthPercentage::Px(0.0)`、`order = 0`、`flex_direction = Row`、`flex_wrap = NoWrap`、`justify_content = FlexStart`、`align_items = Stretch`、`align_self = Auto`、`align_content = Stretch`、`flex_grow = 0.0`、`flex_shrink = 1.0`、`flex_basis = Auto`、4 个 Grid 轨道数组为空、`grid_auto_flow = Row`、`grid_placement = GridPlacement::auto()`）；
     - 提供全套 getter 与函数式修改器 `with_*`，`aspect_ratio` 仅接受正有限值（`NaN`/`±Inf`/`<= 0.0` 归一为 `None`），`flex_grow`/`flex_shrink` 经非负有限净化；
     - `is_relayout_boundary_candidate` 当且仅当 `display != Display::None`、`width` 与 `height` 均为非负 `Dimension::Px(_)`、`overflow.x != Visible && overflow.y != Visible` 且 `align_self != AlignSelf::Baseline` 为真；`is_relayout_boundary_candidate_in_parent(parent_align_items)` 额外排除 `align_self == Auto && parent_align_items == Baseline`；
     - 注入 `NaN`（`0.0/0.0`）、`±Inf`、`-0.0`、负宽高/负 `aspect_ratio`/`0.0`/负 `padding`/`Span(0)`/`Index(0)` 后，所有实现 `Eq` 的样式类型与 `BoxStyle` 均满足 `x == x` 严格自反性与 `Hash` 一致性。
  5. **退休风险 `R-03`**：验证含递归枚举数组 `Array[GridTrackSize]` 的 `BoxStyle` 在 `native`/`js`/`wasm-gc` 三后端下 `Eq`/`Hash`/`Debug` 与 `bash scripts/update-mbti.sh` 零警告通过（若自动 `Hash` 派生受限，按 `R-03` 分支为 `GridTrackSize` 手写确定性 `impl Hash`）。
- **完成条件**：
  1. `bash scripts/update-mbti.sh` 已执行且 `src/style/pkg.generated.mbti` 纳入提交；
  2. `bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 三后端编译零警告且测试 100% 通过，输出保存至 `docs/layout-geom-and-style/evidence/cycle-2/`；
  3. 路径白名单、依赖边界（`src/style/moon.pkg` 仅导入 `fluxionlab/layout/geom`）与纯 MoonBit 检查通过；
  4. 提交检查点并推送至 `origin layout-geom-and-style`，将设计文档中 `M-02` 状态标为 `待审`，并在本文件末尾写入「工作者提案」。
- **下一圈（Cycle 2）可二元判定的预期**：
  1. `src/style/` 全部实现、测试与 `src/style/pkg.generated.mbti` 提交并推送至 `origin layout-geom-and-style`，在干净克隆上运行 `bash scripts/ci.sh` 三后端零警告全绿（且 `src/geom/` 与根包既有测试零退化）；
  2. `src/style/pkg.generated.mbti` 与测试证据满足 `M-02` 全部不变量与完成条件（含 `D-08` 全字段默认值、`NaN`/非法输入净化后 `Eq` 自反性、`Repeat` 展开边界、`RelayoutBoundary` 完整真值表及 `R-03` 三后端覆盖），`src/style/moon.pkg` 仅依赖 `fluxionlab/layout/geom`，且 `git diff --name-only origin/main...HEAD` 仅含 `src/geom/`、`src/style/` 与 `docs/layout-geom-and-style/`；
  3. 风险 `R-03` 在三后端实测退休，里程碑 `M-02` 经独立验收达到 `已完成`。
- **预计投入**：工作者 `M-02 / Step 1` 约 4–7 分钟，验收者 Cycle 2 约 1–2 分钟。

## 门禁

- **执行环境前提**：
  ```bash
  export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH"
  export DELTA_DIR="/Users/draco/Work/fluxionlab/delta"
  ```
- **当前应红 / 尚待建立**：`src/style/` 子包、其 `.mbti` 文件与 REQ-05..REQ-07 测试套件尚未创建。
- **完成应绿**：
  1. `bash scripts/ci.sh`（退出码 0，三后端 `native`/`js`/`wasm-gc` 零警告、`.mbti` 零漂移、`.deps/delta` 零改动）
  2. `git diff --name-only origin/main...HEAD` 仅含 `src/geom/`、`src/style/` 与 `docs/layout-geom-and-style/`
  3. `src/style/moon.pkg` 仅导入 `"fluxionlab/layout/geom"`，且 `! grep -rn 'extern "' src/style/`（零平台外部调用）
- **不得退化**：已完成里程碑 `M-01`（`src/geom/` 全部 13 项测试与 `.mbti`）、根包 `src/` 既有测试与 `README.mbt.md` doctest 在三后端持续通过。

## 工作者提案

- **本步做了什么**：
  - 在 `src/style/`（`fluxionlab/layout/style`）建立了仅依赖 `"fluxionlab/layout/geom"` 的完整盒模型、Flexbox 与 CSS Grid 样式层：
    - `src/style/moon.pkg`：仅导入 `"fluxionlab/layout/geom"`；
    - `src/style/dimension.mbt`（REQ-05 / D-03 / D-06）：实现只读 `pub enum` 类型 `AvailableSpace`（`definite` 对 `+Inf` 归 `MaxContent`、`NaN`/`-Inf`/负值归 `Definite(0.0)`，`try_definite`）、`Dimension`（允许负有限值、比例制 `Percent`、`resolve` 保护非有限/负 `basis` 与乘法溢出）与 `LengthPercentage`（非负有限净化、`resolve`），以及 `DimensionEdges`、`LengthPercentageEdges`、`BoxSizing`（默认 `BorderBox`）、`Display`（默认 `Flex`）、`Position`（默认 `Relative`）、`Overflow`（默认 `Visible`）与 `OverflowAxes`（默认双轴 `Visible`）；
    - `src/style/flex.mbt`（REQ-06 / D-07）：实现 Flexbox 全部 6 个枚举（`FlexDirection`、`FlexWrap`、`JustifyContent`、`AlignItems`、`AlignSelf` 含 `resolve`、`AlignContent`）；
    - `src/style/grid.mbt`（REQ-06 / D-07）：实现只读 `GridMinTrack`、`GridMaxTrack`、`GridTrackSize`（单轨道、`MinMax`、`Repeat(Int32, Array[GridTrackSize])` 深拷贝与负次夹紧、带 `MAX_REPEAT_EXPAND_DEPTH = 16` 递归深度保护的 `expand_tracks` 扁平展开）、`GridAutoFlow`、只读 `GridLine`（`index(0) -> Auto`、`span(<1) -> Span(1)`）与 `GridPlacement`；
    - `src/style/box_style.mbt`（REQ-07 / D-08）：实现私有字段统一 `BoxStyle`（`BoxStyle::default()` 严格匹配 D-08 全部 33 个字段默认值、全套 getter 与函数式修改器 `with_*`、Grid 轨道数组深拷贝防外部别名篡改、正有限 `aspect_ratio` 校验、非负 `flex_grow`/`flex_shrink` 净化、以及 `is_relayout_boundary_candidate` / `is_relayout_boundary_candidate_in_parent` 纯函数谓词）；
    - `src/style/style_test.mbt` 与 `src/style/style_wbtest.mbt`：共 11 项测试覆盖全部 REQ-05..REQ-07 不变量、`NaN`/`±Inf`/`-0.0`/非法输入净化后 `Eq` 自反性与 `Hash` 一致性、`Repeat` 嵌套与深度保护、`BoxStyle::default()` 33 字段核对、`RelayoutBoundary` 完整真值表及 `R-03` 三后端验证；
    - 运行 `bash scripts/update-mbti.sh` 生成并提交 `src/style/pkg.generated.mbti`（功能提交 `07ca6269858dfea6d6ccd8c3af335a204e803225`）。
  - **交付前自查**：
    1. 确认只读 `pub enum Dimension` 在外部黑盒测试中拒绝直接构造 `@style.Dimension::Auto` / 绕过净化构造器（编译器 Error 4036）；
    2. 突变验证 1：临时移除 `is_relayout_boundary_candidate_in_parent` 对 `AlignSelf::Auto && parent_align_items == Baseline` 的排除，`moon test` 在真值表测试立即失败（10/11 通过，1 失败），还原后 11/11 通过；
    3. 突变验证 2：临时绕过 `BoxStyle::with_aspect_ratio` 的 `sanitize_aspect_ratio`，`moon test` 在 `NaN`/非正 `aspect_ratio` 测试立即失败（10/11 通过，1 失败），还原后 11/11 通过；
    4. 运行全量 `bash scripts/ci.sh` 与边界检查，确认 `native`/`js`/`wasm-gc` 三后端 25/25 通过（0 警告、`.mbti` 零漂移、`.deps/delta` 零改动）、变更路径仅限 `src/geom/` + `src/style/` + `docs/layout-geom-and-style/`、`src/style/moon.pkg` 仅导入 `fluxionlab/layout/geom`、零 `extern "`。
- **实际投入**：约 5 分钟（与预计投入 4–7 分钟吻合）。
- **对照预期的完成情况**：
  - `M-02 / Step 1` 验收记录「下一步要达成的结果」全部 5 条不变量与 4 条完成条件均已实现并留存证据（`docs/layout-geom-and-style/evidence/cycle-2/ci.txt`、`docs/layout-geom-and-style/evidence/cycle-2/boundary-check.txt`）；
  - `R-03` 已在三后端实测通过自动 `#derive(Eq, Hash, Debug)` 零警告编译并运行递归 `GridTrackSize` 与 `BoxStyle` 的 `Eq`/`Hash`/`Debug` 测试（无需手写 `Hash` 备选分支）；
  - 已在设计文档中将 `M-02` 标为 `待审`，等待独立验收者复验并决定是否标为 `已完成` 与退休 `R-03`。
- **进度量的本步值及来源**：`remaining-milestones(down)` 当前由验收者判定（若 `M-02` 验收通过则将由 `2` 降至 `1`；来源：`docs/layout-geom-and-style/layout-geom-and-style.md` 里程碑表与 `evidence/cycle-2/ci.txt`）。
- **下一步提案及理由**：若 Cycle 2 独立验收通过 `M-02`（退休 `R-03`），提案进入 `M-03 / Step 1`（合并最新 `origin/main`、运行全量 `bash scripts/ci.sh`、推送分支并通过 `gh pr create` / `gh pr merge` 合入 `main`，由验收者在 `origin/main` 干净克隆上完成终验）。理由：`M-01` 与 `M-02` 全部核心功能与风险已闭合，按圈计划直接推进最终合入里程碑 `M-03`。
- **复评或换量提案**：无（设计决定与估算均与实测一致，无需复评或换量）。
- **向主 agent 提过的问题及得到的回答**：无（本步全部需求在 Task 与设计 `D-01..D-08` 中均已明确无歧义）。
