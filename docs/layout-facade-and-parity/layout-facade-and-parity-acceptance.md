# 验收记录：layout-facade-and-parity

## 未闭合缺陷

无（Cycle 1 独立验收 `M-01` 通过，0 项实现缺陷、0 项验证缺口、0 项阻塞问题）。

## 根因与范围

- **Cycle 1 验收结论**：`接受` —— `M-01` 标为 `已完成`（`milestones: 1/3`），风险 `R-03` 标为 `已退休`（`risks: 3/5`），进度量 `remaining-milestones(down)` 推进为 `3, 2`，`current-milestone` 切换至 `M-02`，`cycle` 推进为 `1/4`。
- **Cycle 1 上一圈预期逐条核对**：
  1. `bash scripts/ci.sh` 与三后端 `--release` 全包测试（含 `README.mbt.md` doctest）退出码 `0`、零警告、`.mbti` 零漂移、0 `extern`、`.deps/delta` 零改动：**命中**（在代码提交 `0c783db` 的独立干净克隆实跑 `bash scripts/ci.sh` 与三后端 `--release` 均 `153/153` 通过，61 个 `.mbt` 文件 0 `extern`，`.deps/delta` 0 改动，`docs/layout/layout.md` 0 改动，证据：`docs/layout-facade-and-parity/evidence/cycle-1/acceptance-clean-clone.txt`）。
  2. `src/pkg.generated.mbti` 洁净门禁 0 项禁用内部符号，`src/facade_nesting_test.mbt` 与 `README.mbt.md` 仅使用 `@layout` 与 `@delta` 通过 4+ 层嵌套几何、基线、零冗余塑形、UTF-16 代理对查询、退役释放与三重诊断归零断言（支持退休 `R-03`）：**命中**（0 项内部符号泄漏、0 处子包直接引用；经独立对抗探针复核 `Display::None -> Block -> Flex -> Grid -> None` 循环、`ContentBox + aspect_ratio`、纯 `Position::Absolute`、前导 `Display::None + row_gap`、auto-width `Block` vs `Flex(Column)` 百分比语义一致性及 6 层交替嵌套基线传播，全部通过且三重归零）。
  3. 工作者完成自查、检查点推送至 `origin layout-facade-and-parity` 并将 `M-01` 标为 `待审`：**命中**（检查点 `0c783db` 与文档提交 `90feb4a` 均已推送至 `origin/layout-facade-and-parity`，`evidence/cycle-1/self-check.txt` 完整留证）。
- **范围与边界确认**：`M-01` 仅改动根包 `src/`、`README.mbt.md` 与 `docs/layout-facade-and-parity/`，下层 7 个子包 0 改动，`.deps/delta` 与队列文档 0 改动。

## 下一步要达成的结果

- **归属**：`M-02 Step 1`（覆盖 `REQ-06`、`REQ-07`、`REQ-08`，目标退休风险 `R-04`）。
- **要成立的不变量、输入范围、判定标准与完成条件**：
  1. **单包黑盒测试约束（`D-01`、`D-05`、`REQ-03`）**：新增黑盒测试文件 `src/parity_stress_test.mbt`，仅导入/使用 `@layout` 与 `@delta`（严禁直接引用 `@geom`/`@style`/`@text`/`@tree`/`@flex`/`@grid`/`@wire`）。
  2. **高分屏无裂缝像素网格闭合门禁（`REQ-06`、`D-05`、`N-01`）**：
     - **输入范围**：`scale_factor` 完整覆盖 `1.25`、`1.5`、`2.0`、`3.0` 四档缩放因子；包含奇数/分数逻辑宽高的容器嵌套 `1fr 2fr 1fr` CSS Grid 与三等分 `flex_grow: 1` Flexbox（含多层偏移与内边距，注意对齐 `N-01` 关于已舍入累积父原点与缩放公倍数对齐内边距的断言口径）。
     - **判定标准**：端到端调用 `engine.compute_incremental(..., scale_factor=sf)`，对每组紧邻兄弟 `(a, b)` 严格断言逻辑坐标与物理像素边缘完全无缝闭合（`abs((a.x + a.w) - b.x) <= 1.0e-9`、物理像素整数倍零 `1px` 缝隙或重叠），且首项起始边与末项结束边与父容器内边界精确闭合（行轴与列轴均闭合）。
  3. **5,000+ 节点严格 `O(|Δ_layout|)` 增量复杂度、扁平二进制往返与 `RxList` 局部更新门禁（`REQ-07`、`D-05`）**：
     - **输入范围**：构造节点总数 `>= 5,000` 的层级 UI 树，包含多个独立固定视口 `RelayoutBoundary` 面板（每面板 ~20 节点，混合 `Grid`/`Flex`/`Block`/文本叶），绑定 `@delta` `Atom`、`Computed` 读取闭包与 `RxList` 子节点列表。
     - **判定标准**：
       - (a) 首次全量计算后静态帧重跑：`stats.visited_nodes == 0` 且 `patches.length() == 0`；
       - (b) 修改单个 ~20 节点 `RelayoutBoundary` 内部叶节点的文本 `Atom` 或尺寸 `Atom`：`stats.visited_nodes < 50`（严格与 `5,000+` 全树规模解耦）、`patches.length() > 0`，`engine.compute_wire` / `decode_patches` 逐比特往返与 `res.patches` 完全等价，且稳态下 `engine.wire_encoder_reallocation_count()` 不增长；
       - (c) 对目标 `RelayoutBoundary` 内绑定的 `RxList` 执行 `splice`（删旧插新）与 `reorder`：仅局部更新目标子树（`stats.visited_nodes < 50`），全量 `patches` 中所有 `LayoutPatch::Remove` 严格排在所有 `LayoutPatch::Upsert` 之前，且完整通过二进制编码/解码往返等价断言。
  4. **2,000+ 轮 Perceus 与 `@delta` 双重零泄漏三后端 `--release` 压力门禁（`REQ-08`、`D-05`）**：
     - **输入范围**：使用确定性固定种子循环执行 `>= 2,000` 轮动态 `@delta.OwnerScope` 创建、响应式样式/文本闭包高频翻转、`Display` 在 `Flex`/`Grid`/`Block`/`None` 间动态切换、`RxList` 确定性增删重排、布局计算与二进制编码，并覆盖「提前手动 `remove_node` + `OwnerScope::dispose()`」与「直接 `OwnerScope::dispose()`」两类混合卸载路径。
     - **判定标准**：在 `native`、`js`、`wasm-gc` 三后端的 debug 与 `--release` 双模式下，全部周期检查点与循环结束后同时满足 `engine.diagnostics().is_clean()`、`rt.diagnostics().is_clean()`、`measurer.active_shaped_count() == 0` 且 `measurer.assert_clean()` 无错。
  5. **跨模块根因修复与代码边界（`D-06`、`REQ-09`）**：若压力门禁暴露任何下层 `src/{geom,style,text,wire,tree,flex,grid}/` 真实缺陷（如高分屏像素缝隙、`O(N)` 扫描、`ShapedTextId`/订阅残留），必须按「先红后绿」在对应子包根因修复并补回归测试（如有公开接口变动同步运行 `bash scripts/update-mbti.sh`），严禁在 `src/` 写兜底绕过；严禁引入 `extern`、严禁修改 `.deps/delta` 或队列文档。
  6. **交付与自查**：完成交给验收前负向变异自查，全部门禁通过并留证至 `docs/layout-facade-and-parity/evidence/cycle-2/`，提交并推送检查点至 `origin layout-facade-and-parity`，在设计文档将 `M-02` 标为 `待审`，并在本文件末尾写好「工作者提案」。
- **下一圈（Cycle 2）可二元判定的预期**：
  1. `src/parity_stress_test.mbt`（仅使用 `@layout` + `@delta`）真实覆盖 `REQ-06`（四档缩放因子无裂缝嵌套）、`REQ-07`（`>= 5,000` 节点静态 `0` 访问 / 局部 `< 50` 访问 / 二进制往返 / `RxList` `splice`+`reorder` 且 `Remove` 先于 `Upsert`）与 `REQ-08`（`>= 2,000` 轮混合卸载三重归零），支持退休风险 `R-04`。
  2. `bash scripts/ci.sh` 与 `native` / `js` / `wasm-gc` 三后端 `--release` 全包测试（含 `README.mbt.md` doctest）全部退出码 `0`、零警告、`.mbti` 零漂移、0 项内部符号泄漏、0 `extern`、`.deps/delta` 与 `docs/layout/layout.md` 零改动。
  3. 工作者完成负向变异自查、留证于 `docs/layout-facade-and-parity/evidence/cycle-2/`、检查点推送至 `origin layout-facade-and-parity` 并将 `M-02` 标为 `待审`。
- **预计投入**：工作者约 `8–10 分钟`（1 步），验收者约 `4–5 分钟`（1 圈），硬预算消耗 `0 美元`。

## 门禁

- **当前应红**（尚未实现）：
  - `src/parity_stress_test.mbt` 尚未建立（`REQ-06`、`REQ-07`、`REQ-08` 尚无可执行黑盒门禁）。
- **完成应绿（`M-02` 标 `待审` 时全部通过）**：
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

  # 3. C-01 Facade cleanliness & single-package black-box check
  ! grep -E '\b(NodeIdAllocator|sanitize_finite|sanitize_non_negative|try_finite|try_positive_finite|HEADER_OFFSET_|REMOVE_OFFSET_|UPSERT_OFFSET_)' src/pkg.generated.mbti
  ! grep -E '@(geom|style|text|tree|flex|grid|wire)\.' src/facade_nesting_test.mbt src/parity_stress_test.mbt README.mbt.md

  # 4. C-03 Static pure-MoonBit & read-only checks
  ! grep -rnE '^\s*(pub\s+)?extern\b' ./src --include='*.mbt'
  test -z "$(git -C .deps/delta status --porcelain)"
  test -z "$(git diff origin/main...HEAD -- docs/layout/layout.md)"
  ```
- **不得退化**：`M-01` 已完成的全部 `153/153` 测试（含 `src/dispatcher_wbtest.mbt`、`src/facade_nesting_test.mbt`、`README.mbt.md` doctest 及下层 7 子包 144 项测试）在三后端 debug 与 `--release` 下零警告全绿、`.mbti` 零漂移、0 内部符号泄漏、0 `extern`、`.deps/delta` 零改动。

## 工作者提案

- **本步完成了什么**（`M-02 Step 1`，代码检查点 `7a1dabf`，已推送 `origin layout-facade-and-parity`）：
  1. **单包黑盒压力与一致性门禁套件 `src/parity_stress_test.mbt`**（仅使用 `@layout` 与 `@delta`，0 处子包直接引用）：
     - `REQ-06`（高分屏无裂缝像素网格闭合）：覆盖 `1.25x`、`1.5x`、`2.0x`、`3.0x` 四档缩放因子与多组奇数/半像素 ULP 悬崖/非整除分数视口（`117x111`、`333x221`、`415x317`、`799x503`、`517.3x389.7`）及 `0px`/`4px`/`8px` 公倍数内边距（对齐 `N-01`），在 `Flex(Row) [37px 偏移轨 + 1fr]` -> `3x3 1fr 2fr 1fr Grid` -> 三等分 `flex_grow: 1` `Flex(Row/Column)` -> 内嵌 `3x3 1fr 2fr 1fr Grid` 多层嵌套与 `1.25 -> 1.5 -> 2.0 -> 3.0 -> 1.25` 热切换下，逐层逐轴断言紧邻兄弟及父容器内边界逻辑与物理像素零裂缝闭合、二进制往返等价与三重归零。
     - `REQ-07`（5,000+ 节点严格 `O(|Δ_layout|)` 增量复杂度、扁平二进制往返与 `RxList` 局部更新）：构建 `5,201` 节点层级树（`260` 个固定视口 `Overflow::Scroll` `RelayoutBoundary` 面板 × `20` 节点 + `1` 根），绑定 `@delta.Atom`、`@delta.Computed` 与 `@delta.RxList`，逐项断言：(a) 静态帧重跑 `visited_nodes == 0`、`patches == 0`、`WireEncoder` 零重分配；(b) 单叶文本 `Atom` 与 `Computed` 尺寸变更时 `engine.is_dirty(root) == false`、`engine.is_dirty(target_panel) == true`、`0 < visited_nodes < 50`、`visited_nodes + layout_cache_hits < 50`、`compute_wire`/`encode_patches_view` 二进制往返等价且稳态 `reallocation_count` 不增；(c) `RxList` `splice`（删旧插新含提前 `remove_node` 与脱离后清理）、`reorder` 及 `@delta.batch` 合并 `splice + reorder` 仅局部更新（`is_dirty(root) == false`、`visited_nodes < 50`、`layout_cache_hits < 100`），且所有 `LayoutPatch::Remove` 严格先于所有 `LayoutPatch::Upsert` 并通过二进制往返校验。
     - `REQ-08`（2,000+ 轮三重零泄漏三后端 `--release` 压力门禁）：使用确定性 `XorShift32` 种子运行 `2,048` 轮（`1,024` 轮独立 `OwnerScope` + `1,024` 轮持久化宿主容器下挂动态子 `OwnerScope`），覆盖 `Atom`/`Computed`/`RxList`、`Display` 在 `Flex`/`Grid`/`Block`/`None` 间动态切换、`1.25x..3.0x` 缩放切换、二进制编解码及「提前手动 `remove_node` + `scope.dispose()`」与「纯 `scope.dispose()`」混合路径，每 256 轮检查点及终态同步断言 `engine.diagnostics().is_clean()`、`rt.diagnostics().is_clean()`、`measurer.active_shaped_count() == 0` 与 `measurer.assert_clean()`。
  2. **按 `D-06` 先红后绿完成两处跨模块嵌套高分屏根因修复**（由 `REQ-06` 端到端测试暴露出 `1.5x` 嵌套 `Flex <-> Grid` 末子项与父右边界 `1px` 缝隙）：
     - `src/flex/sizing.mbt`（`+14/-3`）与 `src/flex/flex_test.mbt` 回归测试：将 `flex_grow` / `flex_shrink` 空间分配改为单次除法 `remaining_free_space * factor / sum_factors`（带溢出回退保护），消除 `W * (1.0 / 3.0)` 双重舍入导致的 `1 ULP` 欠分配（`W = 7.0`/`148.0`）。
     - `src/geom/pixel_grid.mbt`（`+9/-1`）与 `src/geom/geom_test.mbt` 回归测试：在 `snap_px` 中引入相对半像素边界稳定项 `1.0e-11 * max(1.0, |v|)`，消除 IEEE-754 加法非结合律 `ox + (rx + rw)` vs `(ox + rx) + rw` 在精确 `.5` 半像素悬崖（如 `1/3` 乘以 `1.5x`/`3.0x`）处引发的父右/下边缘与末子项 `1px` 裂隙。
     - 两个子包 `.mbti` 零接口变更，严格遵循 `REQ-09` 与 `D-06`。
  3. **交付前负向变异自查与证据落盘**（`docs/layout-facade-and-parity/evidence/cycle-2/`）：
     - `self-check.txt`：三项跨目录负向变异探针（移除 `pixel_grid.mbt` 半像素稳定项 -> `req-06` 报 `1px` 缝隙失败；禁用 `src/tree/engine.mbt` `RelayoutBoundary` 截断 -> `req-07` 报 `is_dirty(root)` 失败；跳过 `release_retired_shaped_texts` -> `req-08` 报诊断非 clean 失败），全部精准变红，还原后 `13/13` 恢复全绿（并在自查中发现了初始 `REQ-07` 未断言 `is_dirty(root) == false` 与 `layout_cache_hits` 边界的盲区，已当场补强）。
     - `ci-debug.txt`：`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端均 `158/158` 通过，零警告、`.mbti` 零漂移。
     - `release-tests.txt`：三后端 `--release` 全包 + `README.mbt.md` 均 `158/158` 通过（`native 8.69s`、`js 0.68s`、`wasm-gc 0.58s`）。
     - `static-gates.txt`：0 项内部符号泄漏、0 处子包直接引用、62 个 `.mbt` 文件 0 `extern`、`.deps/delta` 0 改动、`docs/layout/layout.md` 0 改动。
  4. 已将设计文档 `M-02` 状态标为 `待审`。
- **实际投入**：约 `11 分钟`（含定位与先红后绿修复两处高分屏 ULP 跨模块根因缺陷及负向自查补强），硬预算消耗 `0 美元`。
- **对照预期的完成情况**：
  1. `src/parity_stress_test.mbt` 完整覆盖 `REQ-06`、`REQ-07`、`REQ-08` 且仅使用 `@layout` + `@delta`：已达成（支持退休风险 `R-04`）。
  2. `bash scripts/ci.sh` 与三后端 `--release` 全包测试全部退出码 `0`、零警告、`.mbti` 零漂移、0 项内部符号泄漏、0 `extern`、`.deps/delta` 与队列文档零改动：已达成。
  3. 负向变异自查完成、`evidence/cycle-2/` 留证完整、代码检查点 `7a1dabf` 已推送 `origin layout-facade-and-parity`、`M-02` 已标 `待审`：已达成。
- **进度量的本步值及来源**：`remaining-milestones(down)` 当前仍为 `2`（`M-02` 已标 `待审`，待 Cycle 2 验收者在 `7a1dabf` 干净克隆上独立复验后推进至 `1` 并退休 `R-04`）。
- **下一步提案及理由**：交 Cycle 2 独立验收者核验 `M-02`（及退休 `R-04`）；验收通过后进入 `M-03 Step 1`（普通合并 `origin/main`、推送并通过 PR 合入 `main`、在 `origin/main` 独立干净克隆自查并标 `待审`）。
- **复评或换量提案**：无（进度量、估算 `C = 4` 与方案均保持有效）。
- **向主 agent 提过的问题及得到的回答**：无（本步未触发模糊口径或冻结项变更，所有行为依据 Task、设计 `D-05`/`D-06` 与账本 `N-01` 明确落地）。
