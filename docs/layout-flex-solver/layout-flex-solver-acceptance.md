# 验收记录：`layout-flex-solver`

## 未闭合缺陷

当前里程碑 **`M-02`** 存在 **2 项阻塞实现缺陷**（均已在最后代码提交 `447ee32` 的独立干净克隆上跨 `native` / `js` / `wasm-gc` 三后端稳定复现；`M-02` 已恢复为 `开放`，`R-04` 保持 `开放`，本圈结论为 **`不接受`**）：

### `DEF-04`（阻塞 · `状态模型缺维度 · src/flex`）
- **现象**：`Position::Absolute` 文本叶节点在 `width: Auto`、`height: Auto` 且 `min_width` 大于 inset 修正后包含块可用宽度（`cb_w - inset - non_auto_margin`）时，首次探测在窄可用宽度下折行（例如 152px 文本 `"Hello world foo bar"` 在 `cb_w = 100` 下折为 2 行高 `40.0`），宽度被 `min_width = 200` 夹紧抬升后未按最终宽度重算高度，导致提交尺寸为 **`200.0 x 40.0`**（错误双倍行高，正确应为单行 **`200.0 x 20.0`**）且触发 2 次文本测量（`measure_calls() == 2`）。
- **证据**：干净克隆 `447ee32` 上跨 `native` / `js` / `wasm-gc` 三后端复现输出：`DEF-04: abs_txt size=(200, 40) measure_calls=2`（证据：`docs/layout-flex-solver/evidence/cycle-3/accept-c3.txt`）；代码位置：`src/flex/absolute.mbt:8-25`（`abs_imcb_avail` 未纳入 `eff_min_w` 下界）、`src/flex/absolute.mbt:315-318` 与 `src/flex/absolute.mbt:369-398`（`!child_leaf` 将文本叶等同于宽无关空叶，跳过 `kw != probed_w` 时的高度重测）。
- **根因机制与模块**：`状态模型缺维度 · src/flex`（将具有“宽→高折行耦合”的文本叶与宽无关空叶混为同一 `child_leaf` 状态，且初始可用空间 `abs_imcb_avail` 缺少有效最小宽下界维度）。
- **能否在任务基线上复现**：否（任务基线 `522b44a` 尚无 `src/flex/` 包；由本任务 `M-02` 新建 `src/flex/absolute.mbt` 引入）。
- **逃逸证明**：在修复前提交 `447ee32` 上运行工作者声称通过的 `bash scripts/ci.sh`（110/110 全绿）——既有测试 `src/flex/flex_test.mbt:2446-2498` 仅测试短文本 `"Badge"`（40px < `cb_w = 244`）且无 `min_width > imcb_w` 场景，故属于**没有相关测试**。
- **逃逸类别**：**B 用例不足**（门禁与测试机制正常，缺 `Position::Absolute` 文本叶 × `min_width > imcb_w` 折行回弹维度用例）。
- **同类普查**：全量检查 `src/flex/absolute.mbt:310-401`——同类受影响情形包括：（1）`cb_w < min_width` 下的绝对定位 `Auto` 宽/高文本叶；（2）`left` 或 `right` 单边偏移使 `cb_w - inset - non_auto_margin < min_width`（如 `cb_w = 200, left = 120, min_width = 160`）的绝对定位文本叶；（3）`min_width > max_width`（CSS `min` 优先于 `max`）与 `BoxSizing::ContentBox` + `padding`/`border` 下 `eff_min_w > imcb_w` 的绝对定位文本叶；（4）短文本在 `min_width <= imcb_w` 下仍须保持 `MeasureCache` 命中、仅 1 次测量。
- **补救**：在 `src/flex/absolute.mbt` 补齐文本叶宽→高耦合维度（确保 `Auto` 宽被 `min_width` 夹紧后高度与最终宽度 `fw` 严格一致，且在 `eff_min_w` 决定下界时不产生多余测量），并在 `src/flex/flex_test.mbt` 新增覆盖上述全部同类变体的先红后绿回归测试（含精确 `measure_calls()` 断言）。
- **阻塞判断与依据**：**阻塞（范围内）**。依据概念 8：位于本任务 `M-02` 新建产品文件 `src/flex/absolute.mbt` 中，直接违反 `REQ-06`（绝对定位子项 `min`/`max` 夹紧与固有尺寸几何精确性）、`REQ-07`/`D-08`（`MeasureCache` 零冗余测量）与核心目标 1 残余容忍 `0`。

### `DEF-05`（阻塞 · `多副本漂移 · src/flex`）
- **现象**：当 Flex 容器宽度为 `Auto`（`geom.node_inner_w == None`）且包含带百分比 `padding` 或 `border` 的在流子项时，sizing/探测阶段传入 `parent_width = None`（百分比解析为 `0.0`），而 Step 8（`PerformLayout` 及 `ComputeSize` 基线回查）改为传入 `parent_width = Some(container_inner_w)`（百分比解析为非零值），造成同一趟布局内跨阶段严重漂移：
  1. **基线错位（`DEF-05a`）**：`Row(width: Auto, AlignItems::Baseline)` 下子容器 `Box(100x60, padding.top=20%) > Text("A")` 与兄弟 `Text("B")` 布局后，`row.first_baseline = 14.0`、`tb_y + tb_bl = 14.0`，但 `box0` 实际提交 `padding.top = 21.6`、`box0_y + box0_bl = 35.6`（基线错位 **`21.6px`**）；
  2. **缓存未命中与文本折行溢出（`DEF-05b`）**：`Row(width: Auto)` 下文本叶 `"Hello world"`（88x20）设 `padding = 20%` 时，探测阶段按 `pad = 0` 得出外框 `88 x 20`，`PerformLayout` 突变为 `pad = 17.6`（`h_inset = 35.2`），导致文本叶命中 `MeasureCache` 失败（`delta_calls == 2 != 1`）、在窄内宽 `52.8` 下被迫折成 2 行（`content_size = (40, 40)`）并严重溢出自身 `20px` 外框，且父容器 `content_size` 计算仍使用旧的 `it.pad = 0`。
- **证据**：干净克隆 `447ee32` 上跨 `native` / `js` / `wasm-gc` 三后端复现输出：
  - `DEF-05a: row_bl=14 box0_y+bl=35.6 tb_y+bl=14 box0_pad_top=21.6`
  - `DEF-05b: txt_pct size=(88, 20) pad_left=17.6 content_size=(40, 40) delta_calls=2`
  （证据：`docs/layout-flex-solver/evidence/cycle-3/accept-c3.txt`）；代码位置：`src/flex/sizing.mbt:416-418, 659-660`、`src/flex/flex.mbt:269-270, 312-313`（均传 `geom.node_inner_w`/`geom.node_inner_h`）vs `src/flex/flex.mbt:612-613, 695-696`（改为传 `Some(container_inner_w)`/`Some(container_inner_h)`）。
- **根因机制与模块**：`多副本漂移 · src/flex`（同一容器对在流子项传递的包含块宽度 `parent_width`/`parent_height` 存在两套不一致口径：sizing 与 Step 4 探测使用 `geom.node_inner_w`/`geom.node_inner_h`，Step 8 `PerformLayout`/`ComputeSize` 却切换为 `Some(container_inner_w)`/`Some(container_inner_h)`）。
- **能否在任务基线上复现**：否（任务基线 `522b44a` 尚无 `src/flex/` 包；由本任务 `src/flex/flex.mbt` 引入）。
- **逃逸证明**：在修复前提交 `447ee32` 上运行 `bash scripts/ci.sh`（110/110 全绿）——既有基线与百分比内边距测试均仅在确定宽度容器或 `Px` 内边距下验证，缺少“不定宽/高容器 + 百分比 `padding`/`border` 子项（含 `Baseline` 对齐与文本叶）”测试，属于**没有相关测试**。
- **逃逸类别**：**B 用例不足**（门禁与测试机制正常，缺不定尺寸容器下子项百分比 `padding`/`border` 的跨阶段一致性用例）。
- **同类普查**：全量检查 `src/flex/sizing.mbt` 与 `src/flex/flex.mbt` 全部 `ctx.compute_child` / `probe_child_size` 调用点——共 5 处：`sizing.mbt:652`、`sizing.mbt:743`、`sizing.mbt:1182`、`flex.mbt:262,305`（传 `geom.node_inner_w/h`）与 `flex.mbt:605,688`（传 `Some(container_inner_w/h)`）。此外 `Column(width: Auto)` 下带百分比 `padding`/`border` 的容器/文本叶及 `content_size` 聚合（使用 `it.pad`/`it.brd`）均受同一漂移影响。
- **补救**：将在流子项在整趟容器求解（`collect_and_size_items`、Step 4 探测、Step 8 `ComputeSize` 与 `PerformLayout`、以及 `content_size` 聚合）中使用的包含块尺寸收口为单一权威口径（与 `D-03` 严格一致：`geom.node_inner_w` / `geom.node_inner_h`，子项已获确切 `known_width`/`known_height` 后其自身后代仍按子项确定内框解析），并补充覆盖 `Row(width: Auto, Baseline)`、`Row(width: Auto) > Text(pad: %)`、`Column(width: Auto) > Box/Text(pad/brd: %)` 及确定宽容器 `%` padding 保持正常的先红后绿回归测试。
- **阻塞判断与依据**：**阻塞（范围内）**。依据概念 8：位于本任务 `src/flex/flex.mbt` 中，直接违反 `REQ-05`（首行基线对齐与向上传播精确性）、`REQ-06`（`content_size` 一致性）、`REQ-07`/`D-08`（`MeasureCache` 零冗余测量）、`D-03`（盒模型百分比包含块单一语义）与 `D-06`（`ComputeSize` 与 `PerformLayout` 基线一致性）。

## 根因与范围

### Cycle 3 复现判断与结构性评估
- **复现判断**：当前里程碑 `M-02` 首次检出缺陷，两张卡片的「机制 · 模块」互不相同（`DEF-04` 为 `状态模型缺维度 · src/flex`，`DEF-05` 为 `多副本漂移 · src/flex`），在 `M-02` 内尚无同「机制 · 模块」复现。两项缺陷均已定位至单一根因并具备清晰的结构收口不变量（见下方完成条件）。
- **已验证通过的 `M-02` 交付面（干净克隆 `447ee32` 独立复验）**：
  - `C-01`：`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 **`110/110`** 通过、0 警告、`.mbti` 零漂移；
  - `C-02`：4/4 静态检查全绿（0 `extern`、`src/flex/moon.pkg` 严格在白名单内、`522b44a..447ee32` 与 `522b44a..HEAD` 路径零越界、`.deps/delta` 零改动）；
  - 5 组独立对抗探针在 `447ee32` 上全部通过：`Position::Absolute` `ContentBox` + `aspect_ratio` + `min_height` + 静态位置含 `margin` 跨 `RowReverse`/`WrapReverse`/`Column`/`SpaceAround`；深层嵌套 `Column(flex_grow)` / 第 2 项 `AlignSelf::Baseline` / `WrapReverse` + 负 `margin_top` 基线；负外边距/负绝对定位/嵌套可见绝对容器与文本溢出 `content_size`；`NoWrap` `min_height` 拉伸 + 4 路 `margin: auto` 均分 + `Column` 高分屏 `1.5`/`2.0`/`3.0` 像素对齐；`RelayoutBoundary` 内含 `Absolute` 子项局部剪枝（`visited_nodes <= 3`、0 额外文本测量、三重诊断归零）。

### 偏离与预期核对（Cycle 3）
- **工作者偏离核对**：无偏离（严格遵守 `src/flex/` 与 `docs/layout-flex-solver/` 隔离边界，仅对 `src/flex` 执行 `moon fmt` 并核验 `.mbti` 零漂移）。
- **上一圈（Cycle 2）预期核对**：
  - 推进预期 1（`M-02 Step 1` 交付 `src/flex/absolute.mbt` 及全维度对齐/基线/绝对定位/`content_size`/`RelayoutBoundary`/像素对齐测试，`bash scripts/ci.sh` 三后端零警告 100% 通过且 `C-02` 4/4 全绿）：**命中**（干净克隆 `447ee32` 三后端 `110/110` 通过、0 警告、`.mbti` 零漂移，`C-02` 4/4 全绿，证据：`docs/layout-flex-solver/evidence/cycle-3/accept-c3.txt`）。
  - 质量预期 2（Cycle 3 干净克隆独立对抗审查无阻塞实现缺陷，或精准暴露局部缺陷进入单圈闭环）：**命中（后半分支）**——对抗审查暴露 `DEF-04` 与 `DEF-05` 两项局部阻塞实现缺陷并给出三后端一致复现证据，按既定预留圈进入单圈续用闭环（证据：`docs/layout-flex-solver/evidence/cycle-3/accept-c3.txt`）。
  - 投入预期（工作者 `M-02 Step 1` 约 `6–9 分钟`；Cycle 3 验收者约 `3–5 分钟`）：**命中**（工作者实测约 `6 分钟`，验收者实测约 `4 分钟`）。

## 下一步要达成的结果

- **目标步**：继续 **`M-02 Step 1`**（同一步续用原工作者闭环 `DEF-04` 与 `DEF-05`；完成后将 `M-02` 重新标为 `待审`）。
- **须成立的不变量与输入范围**：
  1. **`DEF-04` 不变量（`Position::Absolute` 宽→高耦合与文本缓存无冗余）**：
     - 任意 `Position::Absolute` 子项（包含直接文本叶与嵌套容器）在 `width: Auto`、`height: Auto` 且存在 `min_width`（含 `min_width > cb_w - inset - non_auto_margin`、`min_width > max_width` 以及 `BoxSizing::ContentBox` + `padding`/`border`）时，其最终提交高度 `fh` 必须严格等于在最终夹紧宽度 `fw` 下的固有高度（例如 `cb_w = 100`、`min_width = 200` 下的 152px 文本必须为 `200.0 x 20.0` 而非 `200.0 x 40.0`）；
     - 上述 `min_width > imcb_w` 及 `min_width <= imcb_w` 的绝对定位文本叶单帧布局均须命中 `@text.MeasureCache`（`VirtualTextMeasurer::measure_calls()` 为精确最小次数 `1`）且满足三重诊断归零。
  2. **`DEF-05` 不变量（容器全阶段包含块尺寸单一权威，杜绝跨阶段漂移）**：
     - 同一 Flex 容器在整趟求解（`collect_and_size_items`、Step 4 交叉轴与基线探测、Step 8 `ComputeSize` 与 `PerformLayout` 调用以及 `content_size` 聚合）中对在流子项使用的包含块尺寸口径（`parent_width` / `parent_height`）必须完全一致，严格遵守 `D-03`（容器对应内轴确定时按确定内尺寸解析，不定时按 `None` / `0.0` 解析，不出现 sizing 为 `None` 而 `PerformLayout` 突变为 `Some(container_inner_*)` 的漂移）；
     - `Row(width: Auto, AlignItems::Baseline)` 含百分比 `padding`/`border` 子容器时，子容器提交的 `padding`/`border`、`y + first_baseline` 必须与父容器 `first_baseline` 及其他基线兄弟严格相等（偏差 `0`）；
     - `Row(width: Auto)` / `Column(width: Auto)` 含百分比 `padding`/`border` 文本叶时，外框尺寸、已提交 `padding`/`border`、`content_size` 与文本内容严格自洽，且命中 `@text.MeasureCache`（单帧 `measure_calls() == 1`）；
     - 确定宽/高容器（`width: Px(...)`）内子项百分比 `padding`/`border`/`width`/`height` 与绝对定位子项相对容器 padding box 的百分比解析均不得退化。
  3. **先红后绿回归验证与门禁要求**：
     - 先在修复前代码上添加覆盖 `DEF-04` 与 `DEF-05`（含全部同类普查变体）的回归测试，运行并留存先红证据至 `docs/layout-flex-solver/evidence/cycle-4/red-repro.txt`；
     - 修复后通过全量 `C-01`（`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 100% 通过、0 警告、`.mbti` 零漂移）与 `C-02`（全形态零 `extern`、`src/flex/moon.pkg` 白名单、路径零越界、`.deps/delta` 零改动），输出证据写入 `docs/layout-flex-solver/evidence/cycle-4/`；
     - 提交新检查点代码并更新「工作者提案」，将 `M-02` 重新标为 `待审`。
- **下一圈（Cycle 4）可二元判定的预期**：
  1. **推进预期 1**：`DEF-04` 与 `DEF-05` 全部按先红后绿闭合，回归测试覆盖同类变体并纳入 `src/flex/flex_test.mbt`，`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端零警告 100% 通过且 `C-02` 静态检查 4/4 全绿。
  2. **质量预期 2**：Cycle 4 干净克隆独立复验中 `DEF-04`/`DEF-05` 及其同类变体（绝对定位文本叶偏移/ContentBox/`min>max`、不定宽/高 `Row`/`Column` 百分比 `padding`/`border` 嵌套与文本叶、确定宽容器不退化）三后端全部通过、无新阻塞实现缺陷，`M-02` 标为 `已完成` 并退休 `R-04`，进入最终里程碑 `M-03 Step 1`。
- **预计投入**：续用工作者修复约 `3–4 分钟`；Cycle 4 验收者约 `3–4 分钟`（付费验证已用量 `0 美元`）。

## 门禁

- **当前应红（修复 `DEF-04`、`DEF-05` 前）**：
  - `DEF-04` 回归测试：`Position::Absolute` 文本叶在 `min_width > cb_w - inset` 下的高度与 `measure_calls() == 1` 断言（当前提交 `447ee32` 返回 `height = 40.0 != 20.0`、`measure_calls = 2`）；
  - `DEF-05` 回归测试：`Row(width: Auto, AlignItems::Baseline)` 含百分比 `padding` 子容器基线对齐（当前 `35.6 != 14.0`）与 `Row(width: Auto)` 含百分比 `padding` 文本叶（当前 `pad_left = 17.6`、折行溢出且 `delta_calls = 2 != 1`）。
- **完成应绿（`M-02 Step 1` 重新标 `待审` 时）**：
  - `C-01`：`bash scripts/ci.sh`（`native` / `js` / `wasm-gc` 三后端 100% 通过、0 警告、`.mbti` 零漂移、`.deps/delta` 零改动）；
  - `C-02`：全形态零 `extern`、`src/flex/moon.pkg` 严格白名单、`522b44a0bee83ea800ae0266f67ab135487987c7..HEAD` 仅含 `src/flex/` 与 `docs/layout-flex-solver/`、`git -C .deps/delta diff --exit-code`；
  - `DEF-04` 与 `DEF-05` 回归测试及全部三重诊断归零断言在三后端全绿。
- **不得退化**：
  - 既有 6 个基础子包 `84/84` 测试、已完成 `M-01` 的 `15/15` 测试（含 `DEF-01..DEF-03` 回归测试）与 `M-02` 已通过的 `11/11` 全维度矩阵测试三后端 100% 通过、零警告；
  - 确定宽/高容器内子项百分比 `padding`/`border`/`width`/`height` 与 `Position::Absolute` padding-box 百分比解析保持全绿；
  - `src/flex/` 外部所有产品与脚本文件及 `.deps/delta` 零改动。

## 工作者提案

- **本步做了什么**（Cycle 4 续做，代码检查点提交：`d5b8fa5`）：
  1. **先红复现**：在修前代码 `447ee32` 上先向 `src/flex/flex_test.mbt` 新增 2 组覆盖 `DEF-04`（`cb_w < min_width`、单边 `left` 偏移使 `imcb_w < min_width`、`min_width > max_width` + `BoxSizing::ContentBox` + `padding`、短文本 `min_width <= imcb_w` `MeasureCache` 命中、嵌套 `Wrap` 容器 `min_width > cb_w`）与 `DEF-05`（`Row(width: Auto, Baseline)` 百分比 `padding` 子容器基线、`Row(width: Auto)` 百分比 `padding` 文本叶 `MeasureCache` 与 `content_size`、`Column(width: Auto)` 百分比 `padding`+`border` 文本叶、确定宽 `Row(width: 200, Baseline)` 百分比 `padding` 非退化）的完整回归测试，运行确认 2/2 稳定红灯复现（`Total tests: 28, passed: 26, failed: 2`，证据：`docs/layout-flex-solver/evidence/cycle-4/red-repro.txt`）。
  2. **修复 `DEF-04`（`src/flex/absolute.mbt`）**：升级 `abs_imcb_avail` 纳入 `min_limit`、`max_limit`（CSS `min` 优先于 `max`）与 `inset_floor`（复用单一原语 `clamp_border_box(max(0, raw), min_limit, max_limit, inset_floor)`），使首次探测在 `min_width > imcb_w` 时直接按有效下界探测（一次到位命中 `@text.MeasureCache`、`measure_calls() == 1`）；同时将 Step 4 高度重测保护扩展至文本叶（当 `cw > aw || cw < probed_w` 时同样按 `known_width = Some(cw)` + `available_height = MaxContent` 重测），彻底消除文本叶与宽无关空叶的状态混淆。
  3. **修复 `DEF-05`（`src/flex/flex.mbt`）**：将 Step 8 `PerformLayout`（`flex.mbt:612-613`）与 `ComputeSize` 基线回查（`flex.mbt:695-696`）传入的 `parent_width`/`parent_height` 统一收口为 `geom.node_inner_w`/`geom.node_inner_h`，使同一 Flex 容器在 `collect_and_size_items`、Step 4 探测、Step 8 `ComputeSize`/`PerformLayout` 与 `content_size` 聚合全阶段对在流子项保持单一包含块权威口径（确定宽容器与 `Position::Absolute` padding-box 百分比解析均不受影响）。
  4. 经 `moon fmt src/flex` 与 `bash scripts/update-mbti.sh` 核实格式零漂移、`.mbti` 零漂移。
- **实际投入**：活动墙钟约 `3 分钟`（预计 `3–4 分钟`）；付费验证费用 `0 美元`。
- **对照预期的完成情况**：
  - 推进预期 1（`DEF-04` 与 `DEF-05` 先红后绿闭合、同类变体回归测试纳入 `src/flex/flex_test.mbt`、`bash scripts/ci.sh` 三后端零警告 100% 通过且 `C-02` 4/4 全绿）：本地复验全部通过——先红证据 `docs/layout-flex-solver/evidence/cycle-4/red-repro.txt` 确认 2/2 失败；修后 `C-01`（`bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 三后端全部 `112/112` 通过、0 警告、`.mbti` 零漂移，证据：`docs/layout-flex-solver/evidence/cycle-4/ci.txt`）与 `C-02`（4/4 全绿，0 `extern`、`moon.pkg` 白名单、`522b44a..HEAD` 零越界、`.deps/delta` 零改动，证据：`docs/layout-flex-solver/evidence/cycle-4/c02-static.txt`）全部通过。已将 `M-02` 重新标为 `待审`，交由 Cycle 4 独立验收者复验裁定。
- **进度量的本步值及来源**：`remaining-milestones(down)` 当前记录值为 `2`（待 Cycle 4 独立验收通过后将 `M-02` 标为 `已完成`、退休 `R-04` 并推进为 `1`）。
- **下一步提案及理由**：由 Cycle 4 独立验收者在代码提交 `d5b8fa5` 的干净克隆上独立复验 `DEF-04`/`DEF-05` 及其同类变体；若通过则标 `M-02` 为 `已完成`、退休 `R-04` 并进入最终里程碑 `M-03 Step 1`（普通合并 `origin/main`、PR 合入 `main` 与干净克隆终验）。
- **复评或换量提案**：无（两项缺陷均已单圈精准闭环，无结构性阻塞）。
- **向主 agent 提过的问题及得到的回答**：无。
