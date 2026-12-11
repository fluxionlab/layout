# 验收记录：`layout-flex-solver`

## 未闭合缺陷

无（`M-01` 阶段全部 3 项阻塞实现缺陷 `DEF-01`、`DEF-02`、`DEF-03` 均已在提交 `decd8e3` 中按结构性条件闭合，并在独立干净克隆上经三后端全量门禁与 4 组对抗变体探针复验通过；`M-01` 已标为 `已完成`、`R-03` 已标为 `已退休`，当前进入里程碑 **`M-02`**）。

## 根因与范围

### Cycle 2 缺陷闭环复核（`M-01` 已完成归档）
- **`DEF-01`（`性能放大 · src/flex`）**：已闭合。`src/flex/sizing.mbt:1158-1208` 将惰性 `MinContent` 探测收紧为仅在严格收缩行或等和负初始自由空间行触发；干净克隆 `decd8e3` 复验既有回归测试与对抗探针 1（`Column` 自动高/精确等高、`Wrap` 定高被更高兄弟拉伸的 `D-08` `MeasureCache` 命中、等和负自由空间收敛、`Display::None` 零测量）全部通过。
- **`DEF-02`（`状态模型缺维度 · src/flex`）**：已按结构性条件闭合。`src/flex/sizing.mbt:716-765,1204` 收口为单一权威底线 `base_min_main` 与正交 `max(..., auto_min)` 叠加；干净克隆对抗探针 2（`Column` 轴向 × `Overflow::Scroll/Clip/Hidden` × `ContentBox`/`BorderBox` + `padding` × `max_cross` 转移）全部通过。
- **`DEF-03`（`状态模型缺维度 · src/flex`）**：已按结构性条件闭合。`src/flex/sizing.mbt:597,673-675` 与 `src/flex/flex.mbt:388-401` 统一以 `is_leaf = (ctx.child_count(child_id) == 0)` 门控 `cached_leaf_probe_out` 与 Step 4 复用；干净克隆对抗探针 3（`Column > Row` 百分比高 + `aspect_ratio`、极端 `Int32` `order`、自动宽 + `max_width` + `Wrap`）全部通过。
- **附加边界探针 4**：`Column` 收缩文本在 `Overflow::Visible`（`measure_calls() == 1` 且保护 2 行高度 `40`）vs `Overflow::Hidden`（允许收缩至 `20`），以及冻结循环 `min_width > max_width` 与 `BorderBox` 零内基值收缩均三后端全绿且零 `NaN`（证据：`docs/layout-flex-solver/evidence/cycle-2/accept-c2.txt`）。

### 偏离与预期核对（Cycle 2）
- **工作者偏离核对**：无偏离（仅对 `src/flex` 执行 `moon fmt`，严格遵守 `src/flex/` 与 `docs/layout-flex-solver/` 隔离边界）。
- **上一圈预期核对**：
  - 推进预期 1（`DEF-01..DEF-03` 全部闭合且先红后绿回归测试纳入 `src/flex/flex_test.mbt`，`bash scripts/ci.sh` 三后端零警告 100% 通过，`C-02` 静态检查 4/4 全绿）：**命中**（先红证据 `evidence/cycle-2/red-repro.txt` 确认 3/3 失败；干净克隆 `decd8e3` 上 `bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 三后端全部 `99/99` 通过、0 警告、`.mbti` 零漂移，`C-02` 4/4 全绿，证据：`docs/layout-flex-solver/evidence/cycle-2/accept-c2.txt`）。
  - 质量预期 2（干净克隆独立复验中 `DEF-01..DEF-03` 同类变体探针全部通过、无新阻塞实现缺陷，`M-01` 标为 `已完成` 并退休 `R-03`）：**命中**（4 组对抗变体探针在 `native`/`js`/`wasm-gc` 三后端全部通过且三重诊断归零，无新阻塞缺陷）。
  - 投入预期（续用工作者约 `3–4 分钟`、Cycle 2 验收者约 `3–4 分钟`）：**命中**（工作者实测约 `4 分钟`，验收者实测约 `3.5 分钟`）。

## 下一步要达成的结果

- **目标步**：**`M-02 Step 1`**（覆盖 `REQ-05`、`REQ-06`、`REQ-07`、`REQ-08`，目标退休风险 `R-04`；完成后将 `M-02` 标为 `待审`）。
- **须成立的不变量与输入范围**（对应设计文档 `D-02`、`D-06`、`D-07`、`D-08`、`D-09` 及 `M-02` 交付口径）：
  1. **全维度主轴/交叉轴对齐与 `margin: auto`（`REQ-05`、`D-02`、`D-06`）**：
     - 覆盖 **4 种 `FlexDirection` × 3 种 `FlexWrap` × 6 种 `JustifyContent` × 5 种 `AlignItems`/`AlignSelf` × 7 种 `AlignContent`** 核心几何矩阵；
     - 主轴 `margin: auto` 在正自由空间下优先均分吸收并禁用 `JustifyContent` 额外偏移（双 auto 居中、单 auto 推挤）；负自由空间溢出时严格遵守 CSS Box Alignment §5.3 安全回退（`SpaceBetween` → `FlexStart`，`SpaceAround`/`SpaceEvenly` → `Center`）；
     - 交叉轴 `margin: auto` 优先吸收项级正自由交叉空间（双 auto 居中、单 auto 推至对侧）；`NoWrap` 单行不受 `AlignContent` 影响，`Wrap`/`WrapReverse` 多行容器即便仅 1 行仍按 `AlignContent` 排布（含 `Stretch` 均分正剩余空间与溢出安全回退），`WrapReverse` 正确反转行序与交叉轴起止语义。
  2. **首行基线对齐与多层嵌套向上传播（`REQ-05`、`D-06`）**：
     - `Row`/`RowReverse` 下参与 `AlignItems::Baseline` / `AlignSelf::Baseline`（无交叉轴 auto margin）的项按 `ascent = margin.top + first_baseline`、`descent = (cross - first_baseline) + margin.bottom` 聚合行内最大上/下行距并对齐至同一基线（含文本叶、带 `padding`/`border`/`margin` 的嵌套容器、无基线空盒回退为下边缘）；`Column`/`ColumnReverse` 下 `Baseline` 回退为 `FlexStart`；
     - 多层嵌套 Flex 容器（含固定尺寸容器在 `ComputeSize` 与 `PerformLayout` 两种模式下）按 W3C §8.5 精确向上传播容器自身 `first_baseline`（空容器/无在流项返回 `None`；`Row` 优先取首行基线组共享基线否则首行首项；`Column` 取在流首项），且不破坏文本叶 `MeasureCache` 命中。
  3. **`Position::Absolute` 完整 padding-box 定位（`REQ-06`、`D-07`、`D-09`）**：
     - 在 `src/flex/absolute.mbt` 完整取代 M-01 占位实现：以容器 **padding box** 为包含块，精确处理 `inset`（`left`/`right`/`top`/`bottom`，含百分比）的对边拉伸、单边锚定、缺省双边 `Auto` 静态位置回退（主轴依 `JustifyContent` 含 `Reverse`、交叉轴依 `AlignSelf`/`AlignItems` 含 `WrapReverse` 在容器 content box 内定位）、`aspect_ratio` 单轴推导、`min`/`max` 夹紧与双边 `inset` 下 `margin: auto` 居中/推挤（含溢出负自由空间起点归零）；
     - 绝对定位子项绝不参与 Flex 行分配、不影响容器固有尺寸、不计入 `gap`。
  4. **未裁剪溢出 `content_size` 求解（`REQ-06`、`D-07`）**：
     - 在容器 padding-box 坐标系下精确汇总所有非 `Display::None` 子项（在流子项、可见溢出嵌套子容器、文本叶与绝对定位子项）的未裁剪外延；
     - 非 `Overflow::Visible` 子项按其自身外框截断，可见溢出嵌套容器不重复累加 `border`，在流子项包含正尾随外边距与容器尾随内边距，无可见子项返回 `Size::zero()`；自动尺寸容器满足 `content_size == padding_box.size()`，溢出滚动容器精确给出超出视口的内容跨度。
  5. **`LayoutTree` 增量重排、像素对齐与三重诊断归零（`REQ-07`、`REQ-08`、`D-08`）**：
     - 与 `LayoutTree` 结合验证 `RelayoutBoundary` 局部增量重排：修改边界内叶节点时 `visited_nodes` 严格受限于局部子树、未脏分支零重算、零多余 `VirtualTextMeasurer::measure_calls()` 且仅产出最小增量 `LayoutPatch`；
     - 验证高分屏 `scale_factor`（如 `1.5` / `2.0` / `3.0`）下相邻 Flex 项像素网格对齐无裂缝；
     - 全部新增单测与全矩阵测试均通过 `VirtualTextMeasurer::assert_clean()`、`LayoutTree::diagnostics().is_clean()`、`@delta.Runtime::diagnostics().is_clean()` 三重归零。
- **判定标准与完成条件**：
  - `src/flex/absolute.mbt`、`src/flex/flex.mbt`、`src/flex/flex_test.mbt`（及必要白盒测试）实现并覆盖上述全部 5 项不变量，按需通过 `bash scripts/update-mbti.sh` 保持 `src/flex/pkg.generated.mbti` 零漂移；
  - `C-01`（`bash scripts/ci.sh`）在 `native` / `js` / `wasm-gc` 三后端 100% 通过、零警告、`.mbti` 零漂移；
  - `C-02`（全形态零 `extern`、`src/flex/moon.pkg` 严格导入边界、路径零越界仅含 `src/flex/` 与 `docs/layout-flex-solver/`、`.deps/delta` 零改动）全部退出码 `0`；
  - 将本步全量门禁与静态检查输出写入 `docs/layout-flex-solver/evidence/cycle-3/`，提交检查点代码并将 `M-02` 标为 `待审`。
- **下一圈（Cycle 3）可二元判定的预期**：
  1. **推进预期 1**：`M-02 Step 1` 交付 `src/flex/absolute.mbt` 与全维度对齐/嵌套基线/绝对定位/`content_size`/`RelayoutBoundary`/像素对齐测试，`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端零警告 100% 通过且 `C-02` 静态检查 4/4 全绿。
  2. **质量预期 2**：Cycle 3 干净克隆独立复验对全维度对齐组合、多层嵌套基线（含 `ComputeSize` 与 `PerformLayout` 一致性）、绝对定位全组合（对边拉伸/单边锚定/静态位置反转/`margin: auto`/`aspect_ratio`）、嵌套可见溢出 `content_size` 及 `RelayoutBoundary` 局部访问计数对抗审查无阻塞实现缺陷（或精准暴露局部缺陷进入单圈闭环），通过则将 `M-02` 标为 `已完成` 并退休 `R-04`。
- **预计投入**：工作者 `M-02 Step 1` 约 `6–9 分钟`；Cycle 3 验收者约 `3–5 分钟`（付费验证已用量 `0 美元`）。

## 门禁

- **当前应红（`M-02 Step 1` 实现前）**：
  - `Position::Absolute` 的 `inset` 对边拉伸、单边锚定、`margin: auto` 居中、`aspect_ratio` 推导与静态位置对齐回退用例（当前 `flex.mbt` 仅为 `M-01` 占位定位在 `(border.left + pad.left, border.top + pad.top)`）；
  - `M-02` 全维度对齐矩阵、多层嵌套首行基线传播、`content_size` 嵌套溢出与 `RelayoutBoundary` 局部访问计数测试（尚未合入 `src/flex/flex_test.mbt`）。
- **完成应绿（`M-02 Step 1` 标 `待审` 时）**：
  - `C-01`：`bash scripts/ci.sh`（`native` / `js` / `wasm-gc` 三后端 100% 通过、零警告、`.mbti` 零漂移、`.deps/delta` 零改动）；
  - `C-02`：全形态零 `extern`、`src/flex/moon.pkg` 严格导入边界、路径隔离（`522b44a0bee83ea800ae0266f67ab135487987c7..HEAD` 仅含 `src/flex/` 与 `docs/layout-flex-solver/`）、`git -C .deps/delta diff --exit-code`；
  - 全部 `M-02` 几何、基线、绝对定位、`content_size`、`RelayoutBoundary` 与三重诊断归零断言三后端全绿。
- **不得退化**：
  - 既有 6 个基础子包 `84/84` 测试与已完成 `M-01` 的 `15/15` 测试（含 `DEF-01..DEF-03` 回归测试与精确文本缓存计数）三后端 100% 通过、零警告；
  - `src/flex/` 外部所有产品与脚本文件及 `.deps/delta` 零改动。

## 工作者提案

（待 `M-02 Step 1` 工作者填写）
