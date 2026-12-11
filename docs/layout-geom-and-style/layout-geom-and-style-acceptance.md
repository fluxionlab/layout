# 验收记录：layout-geom-and-style

## 未闭合缺陷

无（首次立项刚通过，尚未进入实现圈）。

## 根因与范围

无。

## 下一步要达成的结果

- **所属里程碑与步**：`M-01 / Step 1`（竖切片：`src/geom/`，覆盖核心目标 1 / REQ-01..REQ-04，并退休风险 `R-02`）。
- **要成立的不变量与输入范围**：
  1. **子包隔离与纯 MoonBit（D-01 / REQ-08）**：仅新建与修改 `src/geom/` 与 `docs/layout-geom-and-style/`；`src/geom/moon.pkg` 零内部及外部依赖；源码零 `extern "js"` / `extern "C"`；不修改根包 `src/` 既有文件、`moon.mod`、`scripts/` 或 `.deps/delta`。
  2. **代数安全句柄（D-02 / REQ-01）**：`LayoutNodeId` 为 `#valtype` + `#derive(Eq, Hash, Debug)`，私有字段且在 `src/geom/pkg.generated.mbti` 中无公开裸 `(index, generation)` 伪造构造器；`invalid()`、`is_valid()`、`index()`、`generation()`、`to_u64()`/`from_u64()` 逐比特无损往返（涵盖正常句柄、极值 `Int32`、非法位模式含 `0UL` / 负 `index` / `generation <= 0`）；`NodeIdAllocator` 正确支持槽位分配、回收复用、代数递增防 ABA 及 `live_count`/`slot_count`；`ShapedTextId` 为 `#valtype` + `#derive(Eq, Hash, Debug)`，支持 `none()`、`is_none()`、`from_u64()`/`to_u64()` 满 64 位往返。
  3. **无 `NaN` 污染几何原语与空矩形单位元（D-03 / REQ-02）**：`Point`、`Size`、`Edges`、`Rect` 及净化辅助均阻断 `NaN`/`±Inf`/`-0.0` 逃逸，注入 `0.0/0.0`、`1.0/0.0`、`-1.0/0.0`、`-0.0` 与负宽高后构造所得值均满足 `x == x`；`Rect::is_empty()` 对非正宽高为真；`Rect::union` 以任意空矩形为严格左右单位元（不得拉向 `(0.0, 0.0)`，包括全负坐标区域）；`Rect::contains` 对空矩形恒假，非空按半开区间判定；`Edges` 支持轴求和与 `Rect::inset` 非负夹紧。
  4. **布局帧与增量 Patch 契约（D-05 / REQ-03）**：`LayoutFrame` 完整包含 `rect`、`content_size`、`padding`、`border`、`first_baseline : Double?`（非有限归一为 `None`）、`shaped_text_id` 及 `padding_box()`/`content_box()`；`LayoutPatch` 完整包含 `Remove(node_id~, user_tag~)` 与 `Upsert(node_id~, user_tag~, frame~)`；两者均满足 `Eq`/`Hash`/`Debug` 且零 `NaN` 污染。
  5. **高分屏无裂缝累积边缘像素对齐（D-04 / REQ-04）**：实现 `round_rect_to_pixel_grid`、`round_rect_with_origin`、`round_layout_frame_to_pixel_grid`，严格采用右结合 `ox + (rect.x + rect.width)` 与 `oy + (rect.y + rect.height)`；测试覆盖 `1.0`/`1.25`/`1.5`/`2.0`/`3.0` 缩放因子（含非零 `ox`/`oy`、负坐标、负半值、`1.0e7 + 0.125` 大坐标与多级嵌套），每个非整数/目标缩放下验证不少于 200 组任意分数切分相邻兄弟矩形（横纵双轴）同时满足：(a) 相对与绝对物理边缘 0 像素裂缝；(b) 相对 ULP 逻辑闭合 `((left_i + width_i) - left_{i+1}).abs() <= 4.0 * 2.220446049250313e-16 * max(|left_i|, |left_{i+1}|, 1.0)` 且 `1.0`/`2.0` 下严格 `== 0.0`；(c) 负对照测试证明独立 `round(width * scale) / scale` 在同批测试数据上产生 `>= 1` 物理像素裂缝。
  6. **退休风险 `R-02`**：通过上述覆盖负半值、`-0.0`、`NaN`、`±Inf`、`Int32` 极值与 `1.0e7 + 0.125` 的测试在 `native`/`js`/`wasm-gc` 三后端全部通过，确认三后端行为一致（若任一后端 `Double::round()` 在负半值分歧，按 `R-02` 分支改用 `(x + 0.5).floor()`）。
- **完成条件**：
  1. `bash scripts/update-mbti.sh` 已执行且 `src/geom/pkg.generated.mbti` 纳入提交；
  2. `bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 三后端编译零警告且测试 100% 通过，输出保存至 `docs/layout-geom-and-style/evidence/cycle-1/`；
  3. 路径白名单与纯 MoonBit 检查通过；
  4. 提交检查点并推送至 `origin layout-geom-and-style`，将设计文档中 `M-01` 状态标为 `待审`，并在本文件末尾写入「工作者提案」。
- **下一圈（Cycle 1）可二元判定的预期**：
  1. `src/geom/` 全部实现、测试与 `src/geom/pkg.generated.mbti` 提交并推送至 `origin layout-geom-and-style`，在干净克隆上运行 `bash scripts/ci.sh` 三后端零警告全绿；
  2. `src/geom/pkg.generated.mbti` 与测试证据满足 `M-01` 全部不变量与完成条件（含 >= 200 组多缩放零裂缝断言、独立 `round(width)` 负对照及 `R-02` 覆盖），且 `git diff --name-only origin/main...HEAD` 仅包含 `src/geom/` 与 `docs/layout-geom-and-style/`；
  3. 风险 `R-02` 在三后端实测退休，里程碑 `M-01` 经独立验收达到 `已完成`。
- **预计投入**：工作者 `M-01 / Step 1` 约 3–6 分钟，验收者 Cycle 1 约 1–2 分钟。

## 门禁

- **执行环境前提**：
  ```bash
  export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH"
  export DELTA_DIR="/Users/draco/Work/fluxionlab/delta"
  ```
- **当前应红 / 尚待建立**：`src/geom/` 子包、其 `.mbti` 文件与 REQ-01..REQ-04 测试套件尚未创建。
- **完成应绿**：
  1. `bash scripts/ci.sh`（退出码 0，三后端 `native`/`js`/`wasm-gc` 零警告、`.mbti` 零漂移、`.deps/delta` 零改动）
  2. `git diff --name-only origin/main...HEAD` 仅含 `src/geom/` 与 `docs/layout-geom-and-style/`
  3. `! grep -rn 'extern "' src/geom/`（零平台外部调用）
- **不得退化**：根包 `src/` 既有测试与 `README.mbt.md` doctest 在三后端持续通过。

## 工作者提案

- **本步完成内容（`M-01 / Step 1`，提交 `5d5a2a412a9039cba3009d4b6e8cc5b848899a5a`）**：
  - 建立零依赖纯 MoonBit 子包 `src/geom/`（`fluxionlab/layout/geom`），包含 `moon.pkg`（空依赖）、`sanitize.mbt`、`ids.mbt`、`primitives.mbt`、`frame.mbt`、`pixel_grid.mbt`、`pkg.generated.mbti`（经 `bash scripts/update-mbti.sh` 生成）、黑盒测试 `geom_test.mbt` 与白盒测试 `ids_wbtest.mbt`。
  - **REQ-01 / D-02**：实现 `#valtype` + `#derive(Eq, Hash, Debug)` 私有字段 `LayoutNodeId`（无公开裸 `(index, generation)` 伪造构造器，`invalid()`/`is_valid()`/`index()`/`generation()`/`to_u64()`/`from_u64()`）、`O(1)` 存活判定的受控 `NodeIdAllocator`（含 `Int32` 代数回绕保护白盒测试）及 `ShapedTextId`。
  - **REQ-02 / D-03**：实现 `sanitize_finite`/`sanitize_non_negative`/`try_finite`/`try_positive_finite`（统一将 `-0.0` 归一为 `+0.0`）及零 `NaN` 污染的 `Point`/`Size`/`Edges`/`Rect`（`Rect::union` 空矩形严格左右单位元、`Rect::contains` 半开判定与空矩形恒假、`Edges` 防溢出轴求和与 `Rect::inset` 非负夹紧）。
  - **REQ-03 / D-05**：实现 `LayoutFrame`（含 `first_baseline` 非有限净化与 `-0.0` 归一、`padding_box()`/`content_box()`、`with_*` 修改器）与 `LayoutPatch`（`Remove`/`Upsert` 携带 64 位 `user_tag`）。
  - **REQ-04 / D-04 / D-10 / R-02**：实现右结合 `ox + (rect.x + rect.width)` / `oy + (rect.y + rect.height)` 的 `round_rect_to_pixel_grid`、`round_rect_with_origin` 与按 `D-10` 仅对齐 `frame.rect` 的 `round_layout_frame_to_pixel_grid`；覆盖 `1.0`/`1.25`/`1.5`/`2.0`/`3.0` 缩放因子（每档 250 组、总计 >= 1,000 对相邻兄弟双轴检验，含 `ox != 0`、负坐标、负半值、`1.0e7 + 0.125` 大坐标、亚像素宽度与 `B-01` 回归用例）、独立 `round(width)` 负对照以及突变自查（将右结合临时改为左结合 `(ox + rx) + rw` 后单测即刻报 `13 != 12` 失败，还原后全绿）。
  - **风险 `R-02` 实测**：在 `native`/`js`/`wasm-gc` 三后端验证 `Double::round()` 在正负半值（`±0.5`/`±1.5`/`±2.5`/`1.0e7 + 0.5`/`-1.0e7 - 0.5`）上行为 100% 一致（round-half-up 趋向 `+Infinity`，且 `-0.0` 经 `snap_px` 归一为 `+0.0`），`#valtype` + `#derive(Eq, Hash, Debug)` 与 `Int32`/`UInt64` 位重解释在三后端均通过。
- **实际投入**：活动墙钟约 4 分钟；用量：无（执行环境未暴露 token/费用）。
- **对照预期的完成情况**：
  - `bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 三后端均 `14/14` 测试通过、0 警告、`.mbti` 零漂移、`.deps/delta` 零改动（证据：`docs/layout-geom-and-style/evidence/cycle-1/ci.txt`）。
  - 路径隔离与纯 MoonBit 检查通过：仅新建/修改 `src/geom/` 与 `docs/layout-geom-and-style/`，`src/geom/moon.pkg` 为空，零 `extern "`（证据：`docs/layout-geom-and-style/evidence/cycle-1/boundary-check.txt`）。
  - 已将设计文档中 `M-01` 状态标为 `待审`，并推送至 `origin layout-geom-and-style`。
- **进度量的本步值及来源**：当前里程碑 `M-01` 标为 `待审`，待验收者独立复验后更新 `remaining-milestones(down)`（预期由 `3` 降至 `2`，并退休 `R-02`）。
- **下一步提案及理由**：若 `M-01` 经独立验收通过，建议推进至 **`M-02 / Step 1`**（创建 `src/style/` 全部盒模型/Flexbox/CSS Grid 样式类型、`BoxStyle` 与 `RelayoutBoundary` 候选谓词及测试，退休风险 `R-03`，通过 `bash scripts/update-mbti.sh` 与 `bash scripts/ci.sh` 后标 `M-02` 为 `待审`）。
- **复评或换量提案**：无（当前进度量与估算假设均符合实测）。
- **向主 agent 提过的问题及得到的回答**：
  - 问：`round_layout_frame_to_pixel_grid` 应 (A) 仅对齐 `frame.rect` 还是 (B) 同步独立舍入 `content_size`/`padding`/`border`/`first_baseline`？
  - 答：采纳方案 (A)，已由主 agent 登记为 `D-10` 并记录在 `retro.md`，已按 `D-10` 实现并覆盖测试。
