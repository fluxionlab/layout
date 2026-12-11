# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| B-01 | d0 | blocking | D-04 | 公式 ((ox + rect.x + rect.width) * scale).round() 因浮点左结合 ((ox+x)+w) 与相邻兄弟 (ox+(x+w)) 存在 1 ULP 差异，独立实测在 ox!=0 时于 1.0x/1.25x/1.5x/2.0x/3.0x 产生 353 处 1px 物理裂缝（例：scale=1.0, ox=0.1, x_i=3.7199999999999998, w_i=8.68, x_{i+1}=x_i+w_i 得 right_px=13 != left_px=12），而改为 ox+(rect.x+rect.width) 后裂缝归 0；且固定绝对阈值 1.0e-12 在大坐标 1.0e7（R-02 要求覆盖）下会被 1 ULP 误差（实测 3.725e-9）击穿。后果：违反核心目标 1 / REQ-04 / 价值判断（相邻兄弟边缘裂缝容忍为 0）且 R-01 实验未覆盖 ox!=0 与大坐标路径。同类检查范围：D-04 横纵双轴边缘计算公式、闭合断言口径与 R-01 实验。 | closed | d1: 已修订 D-04 改用右结合 ox+(rect.x+rect.width) 与 oy+(rect.y+rect.height)，改用相对 ULP 闭合阈值 4*DBL_EPSILON*max(\|left_i\|,\|left_{i+1}\|,1.0)，并在 evidence/d1/pixel-grid-r01-reverify.txt 覆盖 ox!=0、负坐标与 1.0e7 共 7,500 组兄弟对验证物理裂缝为 0 与相对 ULP 失败为 0，同步更新 R-01 与 M-01 完成条件 |
| B-02 | d0 | blocking | D-06 | 未定义 Percent(Double) 的统一单位约定（0.0..1.0 比例制 vs 0.0..100.0 百分数制）及 LengthPercentage::resolve(basis) 在 basis 为 NaN/±Inf/负值时的行为。后果：跨里程碑与跨下游包（src/style -> src/flex, src/grid, src/tree）的公开接口语义未定，实现期选错将导致 100 倍尺度偏差并触发跨里程碑接口返工。同类检查范围：D-06 的 Dimension::Percent / LengthPercentage::Percent / resolve 及 D-07 的 GridMinTrack / GridMaxTrack / GridTrackSize 的 Percent。 | closed | d1: 已在 D-06 与 D-07 全包统一 Percent(Double) 为 0.0..1.0 比例制（与 Taffy 对齐且避免 /100.0 舍入误差），并明确 LengthPercentage::resolve 与 Dimension::resolve 对 NaN/±Inf/负 basis 按 0.0 处理与溢出保护，同步更新 M-02 完成条件 |
| B-03 | d0 | blocking | D-08 | BoxStyle::default() 未写明 display（Flex 还是 Block）与 inset（必须为 Auto 而非 Zero）等关键字段的默认值。后果：BoxStyle::default() 是 src/style/ 面向 M-02 测试及下游 src/tree、src/flex、src/grid 的核心公开入口，未写明默认值会导致跨包公开契约歧义与实现期返工。同类检查范围：D-08 中 BoxStyle::default() 的全部字段默认值表。 | closed | d1: 已在 D-08 补充 BoxStyle::default() 全部字段权威默认值表（含 display=Flex, position=Relative, box_sizing=BorderBox, inset=Auto, margin/padding/border=0, flex_shrink=1.0 等） |
| N-01 | d0 | note | D-03/D-05 | try_finite 建议同样将 -0.0 归一为 +0.0 以保障 LayoutFrame::first_baseline 的 Eq/Hash 一致性；Edges::horizontal_sum()/vertical_sum() 建议经 sanitize_finite 防止极大有限边长相加溢出为 ±Inf。 | note | |
| N-02 | d0 | note | D-04 | 建议明确 round_layout_frame_to_pixel_grid 仅对齐 rect 还是同步舍入 padding/border/content_size/first_baseline，避免下游理解偏差。 | note | |
| N-03 | d0 | note | D-08 | MoonBit 的 Array[T] 可变，建议 BoxStyle 的 Array[GridTrackSize] setter/getter 与 GridTrackSize::repeat 做防御性拷贝或暴露只读视图，避免外部原地修改破坏 @delta Atom[BoxStyle] 相等性短路。 | note | |
| N-04 | d0 | note | C-03/M-03 | PR 合入 origin/main 后 git diff --name-only origin/main...HEAD 将为空，建议 M-03 干净克隆终验使用 git diff --name-only <merge_commit>^1 <merge_commit> 或 gh pr view --json files 核对变更路径白名单。 | note | |

## d0 首次立项评审结论：需要修订

- **核验范围**：全部 4 项评审条件、`D-01..D-09`、`R-01..R-03`、`C-01..C-03`、`M-01..M-03` 及估算/硬预算；亲自复跑基线 `bash scripts/ci.sh`（三后端全绿）、核查 `.deps/delta` 与 MoonBit 1.0 core 标准库签名（`Int32`/`UInt64`/`Double::round`/`Array` trait/`pub enum` 只读可见性），并独立复现像素对齐实验（证据：`docs/layout-geom-and-style/evidence/d0/review-d0-verify.txt`）。
- **四项评审条件核对**：
  - 条件 1（无未反驳阻塞问题）：**不通过**——存在 3 项阻塞问题（`B-01` 攻击 `D-04`，`B-02` 攻击 `D-06`，`B-03` 攻击 `D-08`）。
  - 条件 2（验收契约字段齐全、残余容忍与 Task 一致、全称编号要求写明确立方式）：**基本满足**（`C-01..C-03` 均覆盖对应核心目标与 `0` 残余容忍；其中 `C-01` / `D-04` 对 `REQ-04` 在非 2 的幂次缩放下采纳“物理像素 0 裂缝 + 逻辑 1 ULP 闭合”的口径有 IEEE-754 数学反例支撑，但须先修复 `B-01` 消除左结合物理裂缝并改用相对 ULP 阈值）。
  - 条件 3（真实切片运行、单位成本、估算假设与硬预算分离）：**满足**（`baseline-ci.txt` 经复跑核实通过，`C = 5` 假设已标明，硬预算 `0 美元` 已单独列出）。
  - 条件 4（风险消除方式、立项期义务已退休、M-01 为竖切片）：**部分满足**（`M-01` 为合格竖切片，`R-02`/`R-03` 均不影响跨里程碑接口可留待所在里程碑退休；`R-01` 须随 `B-01` 修复以 `ox != 0` 与大坐标重跑实验复核退休）。
- **结论**：`需要修订`（`design-round` 由 `0/3` 推进至 `1/3`）。请主 agent 存 `design-d1` 快照后逐项处置 `B-01`、`B-02`、`B-03`（`N-01..N-04` 为注意事项，不阻塞通过，不强求写入设计）。

## d1 首次立项评审结论：通过

- **复核范围**：先运行 `node prompt/skill/cycle.mjs docs/layout-geom-and-style diff design-d1` 逐项核验 `d0` 全部 3 项阻塞问题（`B-01`、`B-02`、`B-03`）的处置及同类检查范围，确认 `N-01..N-04` 未违规写入设计；独立运行 16,500 组兄弟对（覆盖 `ox != 0`、负坐标、大原点 + 小相对坐标、`1.0e7` 大坐标，分别在 `Math.round` 与 `roundHalfAwayFromZero` 下）复验 `D-04` 右结合公式与相对 ULP 闭合口径（证据：`docs/layout-geom-and-style/evidence/d1/review-d1-verify.txt`）。
- **上一轮阻塞项逐项核验**：
  - `B-01`（`D-04` / `R-01`）：**确认闭合**。`D-04` 已改用右结合 `ox + (rect.x + rect.width)` 与 `oy + (rect.y + rect.height)` 及相对 ULP 阈值 `4.0 * 2.220446049250313e-16 * max(|left_i|, |left_{i+1}|, 1.0)`，独立 16,500 组复验得 `physGaps = 0`、`absPhysGaps = 0`、`relUlpFails = 0`、`pow2Fails = 0`、`maxRelRatio = 0.857 ULP`，`R-01` 退休证据充分且已同步更新 `M-01` 完成条件。
  - `B-02`（`D-06` / `D-07`）：**确认闭合**。全包统一 `Percent(Double)` 为 `0.0..1.0` 比例制（覆盖 `Dimension`、`LengthPercentage` 与全部 Grid 轨道 `Percent`），并明确 `Dimension::resolve` 与 `LengthPercentage::resolve` 在 `basis` 为 `NaN`/`±Inf`/负值及乘法溢出时的净化语义，已同步更新 `M-02` 完成条件。
  - `B-03`（`D-08`）：**确认闭合**。已补全 `BoxStyle::default()` 逐字段权威默认值表（覆盖 `display = Flex`、`position = Relative`、`box_sizing = BorderBox`、`inset = Auto`、`margin/padding/border = 0`、`flex_shrink = 1.0` 及全部 Flex/Grid 字段），无歧义。
- **四项评审条件核对**：
  - 条件 1（无未反驳阻塞问题）：**通过**（`open` 阻塞项为 0，无新阻塞问题）。
  - 条件 2（每条核心目标有验收契约、字段齐全、残余容忍与 Task 一致、全称编号要求写明确立方式）：**通过**（`C-01..C-03` 字段齐全、残余容忍均为 `0`，`REQ-01..REQ-08` 确立方式明确）。
  - 条件 3（真实切片运行、单位成本、估算假设与硬预算分离）：**通过**（基线 `bash scripts/ci.sh` 已实测，`C = 5` 假设已标明，硬预算 `0 美元` 独立列出）。
  - 条件 4（风险消除方式齐全、立项期义务已退休、M-01 为竖切片）：**通过**（`R-01` 已退休，`R-02`/`R-03` 排入 `M-01`/`M-02` 并写明分支，`M-01` 为 `src/geom/` 完整竖切片）。
- **结论**：`通过`。已将状态头更新为 `status: 实现中`、`next-step: M-01 / Step 1`，并在 `docs/layout-geom-and-style/layout-geom-and-style-acceptance.md` 初始化「下一步要达成的结果」与门禁。
