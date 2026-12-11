# 验收记录：layout-text-and-cache

> 更新来源：Cycle 1 验收者独立核验通过（结论：`接受`；`M-01` 已转为 `已完成`，`milestones: 1/3`，`cycle: 1/5`，`progress: remaining-milestones(down): 3, 2`，进入 `M-02 Step 1`）。

## 未闭合缺陷

无（Cycle 1 在代码提交 `1352f41a30589a47be2ffc83cf9baec09ed2f505` / 文档提交 `faa0d20d151a051841aa7894bf1c4ca01ffad921` 的独立干净克隆上完成全量核验与 4 组额外对抗性探针，未检出阻塞实现缺陷或验证缺口）。

## 根因与范围

无（当前里程碑 `M-02` 尚未出现缺陷卡片；`M-01` 全周期零缺陷卡片、零逃逸）。

## 下一步要达成的结果

- **所属里程碑与步**：`M-02 Step 1`（`MeasureCache` 多槽位宽/高包含复用 + `ShapedTextId` 确定性互斥去重退役账本；覆盖 `REQ-01`、`REQ-04`、`REQ-05`、`REQ-07`，退休风险 `R-03`）。
- **要成立的不变量**：
  1. **包边界与纯 MoonBit 不变量（REQ-01 / D-01）**：修改严格限于 `src/text/` 与 `docs/layout-text-and-cache/`；`src/text/moon.pkg` 仅依赖 `fluxionlab/layout/geom` 与 `fluxionlab/layout/style`；`src/text/` 零 `extern` 声明；不触及 `src/geom/`、`src/style/`、根包 `src/*`、`scripts/`、`moon.mod`、`.deps/delta` 或队列文档。
  2. **多槽位约束缓存与特征对象契约（REQ-04 / D-03 / D-04）**：`MeasureCache` 面向单文本节点支持 `MinContent`、`MaxContent` 与有界 LRU `Definite` 槽位（支持配置容量并将非法 `<= 0` 夹紧至 `1`），`measure` 与 `release_retired` 接受 `&TextMeasurer` 特征对象且缓存实例本身不持有 `&TextMeasurer` 强引用；文本或 `TextStyle` 变化时自动失效旧缓存槽位并保留当前采纳帧（`adopted`）。
  3. **非对称宽/高包含复用与零分歧不变量（REQ-04 / D-04）**：
     - 满足全量程 `cache_tol(a, b) = max(1.0e-7, 16.0 * DBL_EPSILON * max(|a|, |b|, 1.0)) <= wrap_tol(b)` 且严格禁止 `Definite` 槽位大于 `w_prev`/`h_prev` 的上浮松弛；
     - `MaxContent` 命中 `MaxContent` 及满足 `w_actual <= w_req + cache_tol`（高度同理）的 `Definite`；`MinContent` 仅命中 `MinContent`；`Definite(w_prev)` 命中 `Definite(w_req)` 当且仅当 `w_req == w_prev`（严格相等）或（`w_req <= w_prev` 且 `w_actual <= w_req + cache_tol`）（高度轴同理）；
     - 任意缓存命中结果与冷测量 `VirtualTextMeasurer` 的几何尺寸与行数严格一致，在 `w_max`/`w_crit` 邻域抖动及 `1.0e7` 大坐标量级下零高度分歧，且溢出宽/不截断溢出高/临界带重复查询不产生冗余 `measure_calls()` 或重复挤占 LRU 槽位。
  4. **`ShapedTextId` 确定性引用计数与互斥去重退役不变量（REQ-05 / D-05 / R-03）**：
     - `ShapedTextId::none()` 永不计入引用计数、永不进入待退役集合、永不触发 `release`；
     - 任意时刻存活引用集合与待退役集合严格互斥且去重（同一 ID 永不重复排空）；对已进入待退役集合但尚未排空的 ID 重新获得引用（如槽位淘汰或 `invalidate` 后调用 `adopt(evicted_id)`）时，必须撤销其待退役登记，严禁早释；
     - 槽位覆写与 `adopt` 切换绝不因 `old_id == new_id` 产生瞬态归零误退役；
     - `invalidate()` 仅清空缓存槽位并保留 `adopted`；`clear_all()` 使所有残留活跃句柄归零入队；`drain_retired` / `drain_retired_into` / `release_retired` 精确排空待退役集合并保持内存有界；诊断视图（`cached_entry_count`、`live_shaped_count`、`pending_retirement_count`、`adopted_shaped_text_id`、`cache_hits`、`cache_misses`）与底层状态严格一致。
- **输入范围与判定标准**：
  - **正向多趟探测与溢出重复矩阵**：覆盖 Flexbox/Grid 典型多趟探测序列（`MaxContent -> MinContent -> 宽 Definite -> 窄折行 Definite -> 区间内多次 Definite 微调 -> 兼容高度 Definite -> cache_tol 内 1e-7 微抖动`），以及 4 类溢出/临界带重复查询切片（窄容器超宽 Emoji、`TextWrap::NoWrap` 溢出宽、不截断多行溢出高、`[w_max - wrap_tol, w_max - cache_tol]` 临界带各重复 8 次，断言 `measure_calls() == 1` 且 `cached_entry_count()` 不重复增长）。
  - **负对照未命中矩阵**：覆盖 `MinContent -> Definite`、`Definite(w_req > w_prev)`（含 `max_lines` 与临界抖动反向放宽）、`Definite(w_req < w_actual - 0.001)`（含 `1.0e7` 大坐标量级）、`Definite(h_req < h_actual - 0.001)`，断言 `measure_calls()` 严格递增且暖缓存与冷测量在 `w_max`/`w_crit` 邻域零高度分歧。
  - **生命周期交错矩阵与伪随机压测（退休 `R-03`）**：确定性覆盖 LRU 容量淘汰命中当前采纳帧、同帧淘汰或 `invalidate` 后再 `adopt(evicted_id)` 再 `release_retired`（`B-01` 复现场景）、同 ID 槽位覆写、未排空前 `dec_ref -> retain -> dec_ref` 去重、宿主返回重复 ID 驻留多槽位、同 ID 重复 `adopt`、`adopt(none())` 与 `clear_all()`；加跑 >= 200 步确定性伪随机交错操作序列，每步断言当前 `adopted`（非 `none()`）均满足 `VirtualTextMeasurer::is_active(adopted) == true`（零早释），终态 `clear_all()` + `release_retired` 后断言 `active_shaped_count() == 0`、`live_shaped_count() == 0`、`pending_retirement_count() == 0`、`invalid_release_calls() == 0` 且 `VirtualTextMeasurer::assert_clean()` 通过。
  - 通过 `bash scripts/update-mbti.sh` 同步 `src/text/pkg.generated.mbti`，全量门禁 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端零警告全绿；提交检查点、写入 `evidence/cycle-2/` 与本文件末尾「工作者提案」，并将设计文档中 `M-02` 标为 `待审`。
- **完成条件**：满足 `M-02` 全部 3 条量反映不了的完成条件、`C-02` 全部正反对照、`R-03` 退休证据充分、全量三后端 `bash scripts/ci.sh` 与边界检查全绿、提交检查点后将 `M-02` 标为 `待审`。
- **下一圈（Cycle 2）可二元判定的预期**：
  1. `M-02 Step 1` 完成 `MeasureCache` 与 `ShapedTextId` 互斥去重退役账本交付及 `.mbti` 同步，三后端 `bash scripts/ci.sh` 全绿且零越界文件、零 `extern` 声明；
  2. 新增确定性正反对照测试、4 类溢出/临界带重复查询切片、以及含 `B-01` 场景与 >= 200 步伪随机交错的状态机测试全部通过，由验收者在干净克隆上独立复验零早释、零泄漏、零重复释放并确认 `R-03` 退休；
  3. `M-02` 在 Cycle 2 验收通过转为 `已完成`，`risks` 由 `2/4` 推进至 `3/4`，进度量 `remaining-milestones(down)` 从 `2` 推进至 `1`。
- **预计投入**：工作者约 `4–6 分钟`（1 步）+ 验收者约 `2–3 分钟`（Cycle 2 干净克隆复验）。

## 门禁

- **当前应红（开始前缺失）**：`src/text/` 尚未实现 `MeasureCache` 及其宽/高包含缓存、引用计数退役账本与对应测试（`src/text/pkg.generated.mbti` 尚无 `MeasureCache` 导出）。
- **完成应绿**：
  ```bash
  bash scripts/update-mbti.sh
  bash scripts/ci.sh
  ! grep -rnE '\bextern\b' src/text
  git diff --name-only c2dd7f290005b9ba7db3ed66a1308b126b7a73ef..HEAD | grep -vE '^(src/text/|docs/layout-text-and-cache/)' | (! grep .)
  ```
- **不得退化**：基线 `src/geom/` 与 `src/style/` 既有 25 项测试及 `M-01` 已完成的 `src/text/` 9 项测试（合计 34 项）在 `native` / `js` / `wasm-gc` 三后端继续 100% 通过且零警告，`.deps/delta` 零改动。

## 工作者提案

- **本步做了什么（`M-02 Step 1`）**：
  - 在 [`src/text/measure_cache.mbt`](src/text/measure_cache.mbt) 实现 `MeasureCache`：
    - 多槽位单节点约束缓存：`min_content`、`max_content` 与有界 LRU `definite_slots`（默认容量 `8`，`max_definite_slots <= 0` 夹紧至 `1`），`measure` 与 `release_retired` 接收 `&TextMeasurer` 特征对象且不持有 `&TextMeasurer` 强引用（零 Perceus 引用环）；
    - 按 `D-04` 实现非对称宽/高包含复用规则与 `cache_tol(a, b) = max(1.0e-7, 16.0 * DBL_EPSILON * max(|a|, |b|, 1.0)) <= wrap_tol(b)`，包含 `Definite(v_prev)` 严格相等命中分支与零上浮松弛、`(text, style)` 变更自动清空槽位并保留 `adopted`；
    - 按 `D-05` 实现确定性引用计数与严格互斥去重退役账本（`ref_counts`、`pending_set`、`pending_order` 及其内存有界自动压缩）：`ShapedTextId::none()` 永不入账/永不释放，`retain` 立即撤销 `pending_set` 待退役登记，全部槽位覆写与 `adopt` 严格「先 `retain(new_id)` 再 `dec_ref(old_id)`」，完整暴露 `adopt`、`invalidate`、`clear_all`、`drain_retired`、`drain_retired_into`、`release_retired` 及 6 项诊断视图。
  - 编写完整黑盒测试 [`src/text/measure_cache_test.mbt`](src/text/measure_cache_test.mbt)（8 项测试，涵盖容量夹紧与 `&TextMeasurer`/`none()` 处理、Flexbox/Grid 多趟探测零冗余测量、4 类溢出/临界带 8 次重复查询及零上浮验证、负对照矩阵 + `w_max`/`w_crit` 11×11 抖动 + `1.1e7` 大坐标零分歧、LRU 淘汰保活、确定性生命周期交错矩阵含 `B-01` 淘汰/`invalidate` 后再 `adopt`、同 ID 覆写与 `dec_ref->retain->dec_ref` 去重、300 步确定性伪随机交错压测及每步 `active == live + pending` 守恒断言、以及跨多空白/CJK/Emoji/CRLF/Wrap 模式的全量冷暖一致性自查扫描）。
  - 在 [`src/text/text_wbtest.mbt`](src/text/text_wbtest.mbt) 新增 3 项白盒测试（`cache_tol <= wrap_tol` 全量程校验、`pending_order` 60 次反复 `retain/dec_ref` 自动压缩边界验证、260 步伪随机压测每步核验内部 `ref_counts ∩ pending_set == ∅` 与精确槽位+采纳引用计数相等）。
  - 运行 `bash scripts/update-mbti.sh` 同步 [`src/text/pkg.generated.mbti`](src/text/pkg.generated.mbti)，通过全量三后端门禁 `bash scripts/ci.sh`（`native` / `js` / `wasm-gc` 均为 `45/45` 通过、0 警告、`.mbti` 零漂移、`.deps/delta` 零改动）与静态边界检查（0 `extern`、0 越界文件）。
  - 提交代码检查点 `290cb92f8c409192e54be04cbd7146b480e4a551`，将设计文档中 `M-02` 标为 `待审`。
- **实际投入**：约 5 分钟（单步完成实现、自查、三后端全量 CI 与检查点提交，位于预计 4–6 分钟区间内）。
- **对照预期的完成情况**：
  - 预期 1（交付 `MeasureCache` 与互斥去重退役账本、`.mbti` 同步、三后端 `bash scripts/ci.sh` 全绿且零越界文件、零 `extern`）：自测通过（证据：`docs/layout-text-and-cache/evidence/cycle-2/ci.txt`、`docs/layout-text-and-cache/evidence/cycle-2/static-checks.txt`），待验收者在干净克隆独立复验。
  - 预期 2（正反对照、4 类溢出/临界带 8 次重复查询、含 `B-01` 场景与 >= 200 步伪随机交错状态机测试全绿、支撑退休 `R-03`）：自测通过（黑盒 300 步 + 白盒 260 步均每步断言 `is_active(adopted)`、`invalid_release_calls() == 0`、`active == live + pending` 守恒及终态 `assert_clean()`），待验收者独立判定。
  - 预期 3（`M-02` 转为 `已完成`、`risks` 推进至 `3/4`、`remaining-milestones(down)` 推进至 `1`）：待 Cycle 2 验收者核验后判定。
- **进度量的本步值及来源**：当前仍记录为 `remaining-milestones(down): 2`（工作者不更新里程碑完成数；若 Cycle 2 验收通过 `M-02`，将由验收者推进至 `1` 并退休 `R-03`）。
- **下一步提案及理由**：若 Cycle 2 验收通过 `M-02` 并退休 `R-03`，建议下一步进入 `M-03 Step 1`（合并最新 `origin/main`、运行本地全量 `bash scripts/ci.sh`、推送分支并创建/合入 PR 至 `main`，由验收者在 `origin/main` 干净克隆独立终验并退休 `R-04`）。
- **复评或换量提案**：无（`D-04`/`D-05` 决定全部成立、估算准确、进度量清晰有效，无需复评或换量）。
- **向主 agent 提过的问题及得到的回答**：无（Task、设计与项目规则均已明确覆盖全部接口、容差与生命周期语义）。
