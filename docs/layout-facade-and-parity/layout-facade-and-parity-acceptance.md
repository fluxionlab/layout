# 验收记录：layout-facade-and-parity

## 未闭合缺陷

无（首次立项评审 `d0` 已通过，尚未进入实现圈）。

## 根因与范围

- **当前状态**：`d0` 独立评审结论为 `通过`，状态头已推进为 `status: 实现中`、`current-milestone: M-01`、`milestones: 0/3`、`risks: 2/5`（`R-01`、`R-02` 已退休；`R-03..R-05` 开放）。
- **立项独立复核摘要**：基线代码提交 `60ad0db`（文档提交 `32a55dc`）在 `native` / `js` / `wasm-gc` 三后端 debug（`bash scripts/ci.sh`）与 `--release` 下均 `144/144` 全绿、零警告、`.mbti` 零漂移；全仓 `55` 个 `.mbt` 文件 `0` 处 `extern`；`.deps/delta` 零改动；账本 0 项阻塞问题，4 项非阻塞注意事项 `N-01..N-04` 记于 `docs/layout-facade-and-parity/layout-facade-and-parity-review.md`。

## 下一步要达成的结果

- **归属**：`M-01 Step 1`（首个竖切片，覆盖 `REQ-01`、`REQ-02`、`REQ-03`、`REQ-04`、`REQ-05`，目标退休风险 `R-03`）。
- **要成立的不变量与完成条件**：
  1. **统一 `@tree.ChildSolver` 分派器与 `Display::Block` 求解（`REQ-01`、`D-02`）**：在 `src/` 实现无状态 `UnifiedSolver` 与 `compute_block_layout`，正确路由 `Display::Flex` / `Display::Grid` / `Display::Block` / `Display::None`，`Display::Block` 完备支持 `padding`/`border`/`margin`、`BoxSizing`、`SizingMode`（含 `ContentSize` 探测）、`width`/`height`/`min_*`/`max_*`、`aspect_ratio`、水平拉伸与 `margin: auto`（居中/右对齐）、垂直堆叠与 `row_gap`、`Position::Absolute`（相对 padding box 解析 `inset`/`margin: auto`/`min`/`max`）、首行基线向上传播与溢出 `content_size`；`src/dispatcher_wbtest.mbt` 覆盖上述全部语义。
  2. **`LayoutEngine` 顶层门面与 UTF-16 查询/二进制转发（`REQ-02`、`D-03`）**：在 `src/` 实现无循环引用的 `LayoutEngine`（持有 `@tree.LayoutTree`、`UnifiedSolver`、`@wire.WireEncoder`），完整封装节点创建/拓扑修改/样式与文本读写/`@delta` 响应式绑定（`bind_style`/`bind_text`/`bind_children` 及对应 `unbind_*`/`has_*`）、`compute_incremental` / `compute` / `compute_with_solver`、`compute_wire` / `compute_wire_view` / `wire_encoder_reallocation_count`、`committed_frame` / `is_alive` / `is_dirty` / `is_relayout_boundary`、`drain_retired_shaped_texts` / `release_retired_shaped_texts`、`diagnostics() -> RetainedDiagnostics`，以及基于已提交 `LayoutFrame.shaped_text_id` 的 UTF-16 `caret_rect` / `selection_rects` / `hit_test_point` 安全转发（死节点、未提交节点或非文本节点安全返回 `None` / `[]`）。
  3. **根包正交重导出与 `src/pkg.generated.mbti` 洁净门禁（`REQ-03`、`D-01`、`D-04`）**：通过 `pub using` 重导出 7 个子包核心公开类型、错误、Trait 与入口函数并提供人体工学构建器；经 `bash scripts/update-mbti.sh` 更新 `src/pkg.generated.mbti` 且无未提交漂移；`src/pkg.generated.mbti` 严禁出现 `NodeIdAllocator`、`sanitize_finite`、`sanitize_non_negative`、`try_finite`、`try_positive_finite`、`HEADER_OFFSET_`、`REMOVE_OFFSET_`、`UPSERT_OFFSET_`；`src/facade_nesting_test.mbt` 与 `README.mbt.md` 仅通过 `@layout` 与 `@delta` 编写（不直接导入任何 `fluxionlab/layout/<subpkg>`）。
  4. **可执行 `README.mbt.md` 文档示例（`REQ-04`）**：更新根目录 `README.mbt.md` 为可执行 `mbt check` doctest，端到端覆盖 `@delta` 响应式绑定、`Flex <-> Grid` 嵌套排版、增量 `LayoutPatch` 计算、UTF-16 文本查询、`@wire` 二进制往返及三重诊断归零。
  5. **4+ 层 `Flex <-> Grid <-> Block <-> Text` 工作台门禁（`REQ-05`、`D-05`、退休 `R-03`）**：在 `src/facade_nesting_test.mbt`（黑盒，仅用 `@layout` + `@delta`）构建不少于 4 层交替嵌套工作台（外层 `Grid` 骨架 -> 顶部 `Baseline` `Flex` 工具栏 + 左侧 `RelayoutBoundary` 侧边栏 + 右侧自适应 `FlexWrap` 卡片流 -> 卡片内 `Grid` 表单 + `Block` 说明区 + `Baseline` 操作栏 -> 含 ASCII/CJK/Emoji UTF-16 代理对的多行文本叶），显式断言几何坐标与基线精确性、多趟协商期间同一 `(text, constraint)` 零重复塑形、`LayoutFrame.shaped_text_id` 透传驱动 `TextLayoutQuery` 光标/选区/命中查询且绝不切裂 UTF-16 代理对、动态改字与卸载子树后旧 `ShapedTextId` 100% 退役释放且无非法/重复释放，以及全部卸载后 `engine.diagnostics().is_clean()`、`rt.diagnostics().is_clean()` 与 `measurer.assert_clean()` 三重归零。
  6. **代码边界与跨模块根因修复（`D-06`、`REQ-09`）**：若端到端测试暴露下层子包真实缺陷，按「先红后绿」在对应子包根因修复并补回归测试，不在 `src/` 写兜底绕过；严禁引入 `extern`、严禁修改 `.deps/delta` 或队列文档。
  7. **交付与自查**：完成交给验收前自查，全部门禁通过并保存输出至 `docs/layout-facade-and-parity/evidence/cycle-1/`，提交并推送检查点至 `origin layout-facade-and-parity`，在设计文档中将 `M-01` 标为 `待审`，并在本文件末尾写好「工作者提案」。
- **下一圈（Cycle 1）可二元判定的预期**：
  1. `bash scripts/ci.sh` 与三后端 `--release` 全包测试（含 `README.mbt.md` doctest）在 `native` / `js` / `wasm-gc` 全部退出码 `0`、零警告、`.mbti` 零漂移、0 `extern`、`.deps/delta` 零改动。
  2. `src/pkg.generated.mbti` 洁净门禁检出 0 项禁用内部符号，且 `src/facade_nesting_test.mbt` 与 `README.mbt.md` 仅使用 `@layout` 与 `@delta` 通过 4+ 层嵌套几何、基线、零冗余塑形、UTF-16 代理对查询、退役释放与三重诊断归零断言（支持退休 `R-03`）。
  3. 工作者完成自查、检查点推送至 `origin layout-facade-and-parity` 并将 `M-01` 标为 `待审`。
- **预计投入**：工作者约 `7–10 分钟`（1 步），验收者约 `4 分钟`（1 圈），硬预算消耗 `0 美元`。

## 门禁

- **当前应红**（尚未实现）：
  - `src/pkg.generated.mbti` 尚不包含 `LayoutEngine`、`UnifiedSolver` 及 7 子包重导出；
  - `src/dispatcher_wbtest.mbt` 与 `src/facade_nesting_test.mbt` 尚未建立；
  - `README.mbt.md` 尚未包含端到端 `LayoutEngine` / `@delta` / `UTF-16` / `@wire` doctest。
- **完成应绿（`M-01` 标 `待审` 时全部通过）**：
  ```bash
  cd "/Users/draco/Work/fluxionlab/layout/layout-facade-and-parity"
  export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH"
  export DELTA_DIR="/Users/draco/Work/fluxionlab/delta"

  # 1. C-01 / C-02 Debug 3-target CI (incl. moon fmt, .mbti zero drift, --deny-warn, README doctest)
  bash scripts/ci.sh

  # 2. C-02 Release 3-target full test suite
  PKGS=($(find ./src -name "moon.pkg" -exec dirname {} \; | sort))
  moon test --target native --release "${PKGS[@]}" README.mbt.md
  moon test --target js --release "${PKGS[@]}" README.mbt.md
  moon test --target wasm-gc --release "${PKGS[@]}" README.mbt.md

  # 3. C-01 Facade cleanliness (0 leaked internal symbols; black-box single-package check)
  ! grep -E '\b(NodeIdAllocator|sanitize_finite|sanitize_non_negative|try_finite|try_positive_finite|HEADER_OFFSET_|REMOVE_OFFSET_|UPSERT_OFFSET_)' src/pkg.generated.mbti
  ! grep -E '@(geom|style|text|tree|flex|grid|wire)\.' src/facade_nesting_test.mbt README.mbt.md

  # 4. C-03 Static pure-MoonBit & read-only .deps/delta check
  ! grep -rnE '^\s*(pub\s+)?extern\b' ./src --include='*.mbt'
  test -z "$(git -C .deps/delta status --porcelain)"
  ```
- **不得退化**：全仓既有 `144/144` 测试在 `native` / `js` / `wasm-gc` 三后端 debug 与 `--release` 下零警告全绿、`.mbti` 零漂移、0 `extern`、`.deps/delta` 零改动。

## 工作者提案

- **本步执行摘要（`M-01 Step 1`，代码检查点 `0c783db`）**：
  1. **统一 `@tree.ChildSolver` 分派器与 `Display::Block` 求解（`REQ-01`、`D-02`、`N-02`）**：在 `src/dispatcher.mbt` 实现无状态 `UnifiedSolver`（按 `Display::Flex` / `Display::Grid` / `Display::Block` / `Display::None` 路由）与完备 `compute_block_layout`（支持 `padding`/`border`/`margin`、`BoxSizing`、`SizingMode::ContentSize` vs `InherentSize`、`width`/`height`/`min_*`/`max_*` 及 `min` 优于 `max`、`aspect_ratio` 双向与传递约束、水平自动拉伸与 `margin: auto` 居中/右对齐、垂直堆叠与 `row_gap`、`Position::Absolute` 相对 padding box 解析与静态回退、首行基线向上传播及按 `Overflow::Visible` 区分裁剪的 `content_size` 溢出汇总）。新增 `src/dispatcher_wbtest.mbt`（5 项白盒测试）全面验证上述语义。
  2. **`LayoutEngine` 顶层门面与 UTF-16 查询/二进制转发（`REQ-02`、`D-03`、`N-03`）**：在 `src/engine.mbt` 实现严格单向无环所有权的 `LayoutEngine`（持有 `@tree.LayoutTree`、`UnifiedSolver`、`@wire.WireEncoder`），完整转发节点 CRUD、树拓扑、样式/文本读写、`@delta` `bind_style`/`bind_text`/`bind_children` 及对应 `unbind_*`/`has_*`、`compute`/`compute_incremental`/`compute_with_solver`、`compute_wire`/`compute_wire_view`/`encode_patches_view`/`encode_patches_bytes`/`wire_encoder_reallocation_count`、`drain_retired_shaped_texts`/`release_retired_shaped_texts`、`diagnostics()`，以及通过已提交 `LayoutFrame.shaped_text_id` 安全转发的 UTF-16 `caret_rect`/`selection_rects`/`hit_test_point`（死节点/未提交/非文本安全返回 `None`/`[]`）。
  3. **根包正交重导出与人体工学构建器（`REQ-03`、`D-01`、`D-04`）**：在 `src/reexports.mbt` 精确重导出 7 个子包核心公开类型、错误、Trait 与入口函数，在 `src/builders.mbt` 提供无冲突快捷构建器，经 `bash scripts/update-mbti.sh` 更新 `src/pkg.generated.mbti`（0 项禁用内部符号泄漏）；`src/moon.pkg` 按 `D-01` 配置生产与测试导入；零修改下层子包。
  4. **可执行 `README.mbt.md` Doctest（`REQ-04`）**：更新 `README.mbt.md` 为仅导入 `@layout` 与 `@delta` 的端到端 `mbt check` 示例，覆盖响应式 `Grid <-> Flex <-> Block <-> Text`、`compute_wire` / `decode_patches` 往返、静态 0 访问、UTF-16 CJK+Emoji 代理对查询与三重诊断归零。
  5. **4+ 层 `Flex <-> Grid <-> Block <-> Text` 工作台门禁（`REQ-05`、`D-05`、`N-04`、目标退休 `R-03`）**：新增黑盒测试 `src/facade_nesting_test.mbt`（3 项测试，仅用 `@layout` + `@delta`），验证完整 `LayoutEngine` API、5 层嵌套工作台几何/双层 `Baseline` 对齐/自适应 `FlexWrap`、跨层 `MinContent`/`MaxContent` 协商与 `LayoutCache` 复用、零重复 `(text, constraint)` 塑形（`RecordingMeasurer` `duplicate_calls == 0` 且静态重跑 `0` 新增 `measure_calls()`）、UTF-16 代理对光标/选区/命中查询不切裂代理对、动态改字与 `card1_scope.dispose()` 卸载子树后 `ShapedTextId` 100% 退役且与 `engine.diagnostics().active_shaped_texts` 1:1 严格一致，以及全树销毁后三重诊断归零。
- **实际投入**：约 `8 分钟`（1 步完成），硬预算消耗 `0 美元`。
- **对照 Cycle 1 预期的完成情况**：
  1. `bash scripts/ci.sh` 与三后端 `--release` 全包测试（含 `README.mbt.md`）在 `native` / `js` / `wasm-gc` 全部 `153/153` 通过（基线 `144` + 新增 `9`），退出码 `0`、零警告、`.mbti` 零漂移、61 个 `.mbt` 文件 `0` `extern`、`.deps/delta` 零改动（证据：`evidence/cycle-1/ci-debug.txt`、`evidence/cycle-1/release-tests.txt`、`evidence/cycle-1/static-gates.txt`）。
  2. `src/pkg.generated.mbti` 洁净门禁检出 `0` 项禁用内部符号；`src/facade_nesting_test.mbt` 与 `README.mbt.md` 含 `0` 处子包直接引用；4+ 层嵌套工作台、零冗余塑形、UTF-16 代理对查询、退役释放与三重诊断归零全部通过；交给验收前已完成负向变异自查（将 `Display::Block` 分派改为 `Flex` 致 7/10 根包测试立即变红，注入 `NodeIdAllocator` 被洁净正则精确拦截，还原后 10/10 全绿；证据：`evidence/cycle-1/self-check.txt`）。
  3. 已在设计文档将 `M-01` 标为 `待审`，检查点已提交并推送至 `origin layout-facade-and-parity`。
- **进度量本步值及来源**：`remaining-milestones(down)` 仍待验收者复验后从 `3` 推进至 `2`（当前 `M-01` 已标 `待审`，实测全包测试 `153/153` × 三后端 debug & `--release` 均绿）。
- **下一步提案及理由**：建议验收者核验 `M-01`（退休风险 `R-03`）通过后，推进 `next-step` 至 `M-02 Step 1`（编写 `src/parity_stress_test.mbt` 覆盖 `REQ-06` 四档高分屏无裂缝像素闭合、`REQ-07` 5,000+ 节点严格 `O(|Δ_layout|)` + 二进制往返 + `RxList` `splice`/`reorder`、`REQ-08` 2,000+ 轮三后端 `--release` 三重零泄漏压力门禁）。
- **复评或换量提案**：无（决定 `D-01..D-06` 均成立，估算与进度量有效，无需复评或换量）。
- **向主 agent 提过的问题及回答**：无（Task、设计与项目规则均已明确回答全部实现问题）。
