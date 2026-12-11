# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| B-01 | d0 | blocking | D-05 | pending_retirements 仅在 ref_counts 1->0 时追加且不与 ref_counts 保持互斥/去重：同帧内槽位 LRU 淘汰或 invalidate 后再 adopt(id)（或宿主同帧复用返回同一 ID，或槽位覆写先减旧再增新且 old_id==new_id），会导致 release_retired 早释当前存活/采纳中的 ShapedTextId（is_active(adopted)==false）并在后续释放时触发重复释放（double_release_calls==1），直接违反核心目标 2、REQ-05 与价值判断（早释/重复释放容忍均为 0），并引发 M-02 与 Q-04 帧提交返工。证据：evidence/d0/review-d0-verify.txt。须确立 ref_counts 与待退役集合严格互斥且去重的结构不变量（retain 撤销待退役登记、槽位覆写先增新再减旧），并将淘汰后采纳复现纳入 R-03 与 M-02 验收。 | closed | d1: 已修订 D-05、R-03、M-02：引入 pending_set + pending_order 强制 keys(ref_counts) ∩ keys(pending_set) == ∅ 互斥与去重不变量（retain 撤销未排空待退役登记、所有槽位覆写与 adopt 先 retain 新 ID 再 dec_ref 旧 ID），并在 evidence/d1/verify_d1_invariants.mjs Part 2 与 d1-reverify.txt 复验淘汰后采纳/同 ID 覆写/重复入队去重均零早释零重复释放。 |
| B-02 | d0 | blocking | D-04 | 浮点容差与 R-01 边界验证存在两处已复现矛盾（证据：evidence/d0/review-d0-verify.txt）：(1) D-04 定义 tol(a,b)=max(1e-5, 1e-9*max(abs(a),abs(b))) 并声称拒绝 >=0.001px 真实收窄，但在 1e6 时 tol=0.001px、1e7（L2 接缝契约 §2.2 千万像素目标量级）时 tol=0.01px，放行 >=0.001px 收窄；(2) D-04(CACHE_EPS=1e-5) 比 D-06 折行容差(1e-9) 宽 10^4 倍，在 M-02 明确的 1e-7 抖动测试上（如 "hello world" w_max=88、w_req=88-1e-7），未缓存 D-06 折为 2 行(h=40) 而暖缓存 MaxContent->Definite 命中返回 1 行(h=20)，反之先测 Definite(88-1e-7) 再测 Definite(88) 误命中返回 2 行(h=40)，导致 2 倍高度失真；(3) R-01 实验 evidence/d0/cache-containment-exp.txt 未包含边界抖动与 1e7 量级切片且未留存可复核脚本/样本。违反核心目标 2 与 REQ-04 且属立项期关键主张未真实关闭，须修正 D-04 容差与 D-06/M-02 口径一致性并重跑含边界抖动与 1e7 切片的 R-01 实验留存可复核证据。 | closed | d1: 已修订 D-04、D-06、R-01、C-02、M-02：改为非对称单向容差 cache_tol(a,b)=max(1e-7,16*DBL_EPSILON*max(abs(a),abs(b),1.0)) <= wrap_tol(limit)=max(1e-6,64*DBL_EPSILON*max(abs(limit),1.0)) 且 w_req<=w_prev/h_req<=h_prev 禁上浮松弛；已在可复核脚本 evidence/d1/verify_d1_invariants.mjs 与 d1-reverify.txt 验证 100..1e8 量级稳定拒绝 >=0.001px 收窄、w_max/w_crit 边界抖动 132 组与 1.1e7 大坐标 72 组暖冷测量零分歧。 |
| N-01 | d0 | note | D-02/D-06 | D-02 允许 font_size==0.0 与 LineHeight::Px(0.0)/Multiple(0.0)，而 D-06 声明 caret_rect 满足 Rect::is_empty()==false（line_height==0 时不成立）且 hit_test_point 按 y 定位行（实现须防 line_height<=0 时 y/line_height 产生 NaN/Inf）；同时可明确 try_with_font_size 是否拒绝 0.0。 | note | |
| N-02 | d0 | note | D-06 | D-06 在 Definite 软折行处理连续 ASCII 空白（如 "aa   bb"）时，实现须保证每行已落位簇的宽度计入 line.width（或悬挂空白不因 w_req 在 [w_actual, w_prev] 内收窄而折入下行），避免破坏 D-04 贪心宽度包含单调性。 | note | |
| N-03 | d0 | note | D-05 | M-02 实现时建议明确 cache_hits() 与 cache_misses() 为 MeasureCache 生命周期累计计数（不因 invalidate/clear_all 清零），与 VirtualTextMeasurer::measure_calls() 口径一致。 | note | |
| N-04 | d0 | note | C-01 | C-01 静态检查 '! grep -rn \'extern "\' src/text' 仅匹配带双引号写法，建议同时关注小写 extern "c" 或使用 '\bextern\b' 防止漏检。 | note | |
| B-03 | d1 | blocking | D-04 | d1 为修复 B-02 删除了 Definite 槽位的精确相等命中分支，导致 D-04 规定 Definite(w_prev) 与 Definite(h_prev) 当且仅当 w_req <= w_prev 且 w_actual <= w_req + cache_tol（高度同理）才命中。一旦文本溢出容器宽度（如 TextWrap::NoWrap 或窄容器内的超宽 Emoji/CJK 簇）、溢出容器高度（如 D-06 VirtualTextMeasurer 不按 avail_h 截断时的多行文本），或处于 [w_max - wrap_tol, w_max - cache_tol] 临界带，连续重复完全相同的 (Definite(w), Definite(h)) 查询也会次次未命中，引发无界冗余 measure_calls() 与 8 个 LRU 槽位被完全相同键反复挤占（证据：evidence/d1/review-d1-verify.txt，4 类场景 8 次完全相同查询均产生 8 次 measure_calls 与 8 个重复槽位，预期应为 1）。直接违反核心目标 2 与 REQ-04，且 D-04 一旦冻结将在 M-02 与 Q-05/Q-06 引发实现期返工。须在 D-04 的 Definite(w_prev) 与 Definite(h_prev) 规则中恢复严格相等命中语义（w_req == w_prev 与 h_req == h_prev，禁止重新引入大于 w_prev/h_prev 的上浮松弛），并在 R-01 可复核脚本与 M-02 验收条件中补充溢出宽度/不截断高度/临界带重复查询切片验证。 | closed | d2: 已修订 D-04、R-01、C-02、M-02：在 Definite(w_prev) 与 Definite(h_prev) 规则中恢复严格相等命中分支（w_req == w_prev / h_req == h_prev，同时维持零上浮松弛），并在 evidence/d2/verify_d2_invariants.mjs Part 2 与 d2-reverify.txt 复验 4 类溢出/临界带连续 8 次重复查询均保持 measure_calls==1、lru_slots==1 且零上浮放宽成立。 |

## d0 独立评审结论（首次立项的评审）

- **结论**：`需要修订`（`design-round` 已推进至 `1/3`，`status` 保持 `立项中`）。
- **四项评审条件核验**：
  1. **设计中没有未反驳的阻塞问题**：**未满足**——检出 2 项带复现证据的阻塞问题 `B-01`（`D-05` 待退役队列未与 `ref_counts` 保持互斥/去重导致同帧淘汰后采纳或重获同 ID 早释及重复释放）与 `B-02`（`D-04` 浮点容差公式在 `1.0e6..1.0e7` 量级违背 `>= 0.001 px` 拒绝声明、与 `D-06` `1.0e-9` 折行容差差 `10^4` 倍在 `1e-7` 抖动上产生 2 倍高度分歧，且 `R-01` 实验缺少该切片与可复核样本）。另有 4 项非阻塞注意事项 `N-01..N-04`（不阻塞通过、不要求写入设计）。
  2. **验收契约字段齐全、残余容忍一致、全称阻塞要求写明确立方式**：**满足**（`C-01..C-03` 字段完整、残余容忍与 Task 价值判断一致，`REQ-01..REQ-08` 确立方式齐备）。
  3. **真实切片运行与单位成本、估算与硬预算分离**：**部分满足**（基线 `bash scripts/ci.sh` 三后端 `25/25` 与 `R-02` MoonBit 1.0 三后端 `String::at`/`&Trait` 探针已由独立评审亲测复核通过，估算引用 Q-01 实测单位成本并与 `0 美元` 硬预算分离；但 `C-02`/`R-01` 的切片实验受 `B-02` 影响需在修订后补跑含边界抖动与 `1.0e7` 量级的真实可复核切片）。
  4. **风险清单消除方式完备、立项期义务退休、首里程碑为竖切片**：**部分满足**（`R-02` 独立复核退休成立，`R-03`/`R-04` 消除方式明确，`M-01` 为完整可验收竖切片；但 `R-01` 因 `B-02` 需重跑复验闭环）。
- **独立复核证据**：`docs/layout-text-and-cache/evidence/d0/review-d0-verify.txt`。
- **下一步**：主 agent 进入「再设计」（先 `snapshot design-d1`，逐项处置 `B-01`、`B-02` 并重跑 `R-01` 可复核切片实验后，再次派发首次立项独立评审）。

## d1 独立评审结论（首次立项的评审）

- **结论**：`需要修订`（`design-round` 已推进至 `2/3`，`status` 保持 `立项中`）。
- **上轮 `open` 项核验（经 `diff design-d1` 与亲测运行 `verify_d1_invariants.mjs`）**：
  - `B-01`（`D-05` 互斥去重退役账本）：**关闭成立**。`pending_set` + `pending_order` 强制 `keys(ref_counts) ∩ keys(pending_set) == ∅`、`retain` 撤销待退役登记、所有槽位覆写与 `adopt` 先 `retain` 新 ID 再 `dec_ref` 旧 ID，且 `R-03`/`M-02` 已纳入淘汰后采纳复现场景。
  - `B-02`（`D-04` 容差尺度与 `D-06` 折行容差耦合）：**关闭成立**。`cache_tol <= wrap_tol` 在 `100..1.0e8` 全量程稳定拒绝 `>= 0.001 px` 收窄并消除 `w_max`/`w_crit` 邻域 2 倍高度分歧，且 `verify_d1_invariants.mjs` 已独立复跑通过。
- **四项评审条件核验**：
  1. **设计中没有未反驳的阻塞问题**：**未满足**——在核验 `d1` 对 `D-04` 的修订时检出 1 项新引入的阻塞回归 `B-03`：`d1` 移除 `Definite` 槽位上浮松弛时一并移除了严格相等命中分支，导致溢出容器宽度（`TextWrap::NoWrap`、超宽 Emoji/CJK 簇）、溢出容器高度（`D-06` 不按 `avail_h` 截断的多行文本）或处于 `[w_max - wrap_tol, w_max - cache_tol]` 临界带时，连续重复完全相同的 `(Definite(w), Definite(h))` 查询次次未命中并挤占全部 8 个 LRU 槽位（证据：`docs/layout-text-and-cache/evidence/d1/review-d1-verify.txt`）。
  2. **验收契约字段齐全、残余容忍一致、全称阻塞要求写明确立方式**：**满足**（`C-01..C-03` 与 `REQ-01..REQ-08` 齐备）。
  3. **真实切片运行与单位成本、估算与硬预算分离**：**部分满足**（`C-02`/`R-01` 可复核脚本因仅覆盖高度截断且未含溢出重复查询切片，须随 `B-03` 修订补跑验证）。
  4. **风险清单消除方式完备、立项期义务退休、首里程碑为竖切片**：**部分满足**（`R-02` 退休成立、`R-03`/`R-04` 与 `M-01` 竖切片完备；`R-01` 随 `D-04` 修订补充溢出精确重复切片后即可彻底闭环）。
- **独立复核证据**：`docs/layout-text-and-cache/evidence/d1/review-d1-verify.txt`。
- **下一步**：主 agent 进入「再设计」（先 `snapshot design-d2`，处置 `B-03` 恢复 `D-04` `Definite` 严格相等命中语义并在 `R-01` 脚本与 `M-02` 验收条件补充溢出宽度/不截断高度/临界带重复查询切片后，再次派发首次立项独立评审）。

## d2 独立评审结论（首次立项的评审）

- **结论**：`通过`（`status` 更新为 `实现中`，`design-round` 保持 `2/3`，`next-step` 设为 `M-01 Step 1`）。
- **上轮 `open` 项核验（经 `diff design-d2`、查阅 `src/style/dimension.mbt` 与独立复跑 `verify_d2_invariants.mjs` + 跨轴对抗验证）**：
  - `B-03`（`D-04` `Definite` 槽位严格相等命中回归）：**关闭成立**。`D-04` 已恢复 `w_req == w_prev` / `h_req == h_prev` 严格相等命中分支并保持零上浮松弛；结合 `src/style` 中 `AvailableSpace::definite` 边界净化（无 `NaN`/`-0.0`/`+Inf`），独立复跑 `verify_d2_invariants.mjs` Part 1–3 与 7 组跨轴对抗用例（覆盖 `MinContent`/`MaxContent` 配不截断溢出高重复查询、溢出宽配兼容高命中、溢出高/溢出宽/临界带放宽与临界带收窄均精确未命中）全部通过；`R-01`、`C-02`、`M-02` 完成条件均已同步更新。
- **四项评审条件核验**：
  1. **设计中没有未反驳的阻塞问题**：**满足**（`B-01`、`B-02`、`B-03` 全部关闭成立，账本 `open` 项为 `0`，无新阻塞问题）。
  2. **验收契约字段齐全、残余容忍一致、全称阻塞要求写明确立方式**：**满足**（`C-01..C-03` 字段齐全且残余容忍与 Task 价值判断严格一致，`REQ-01..REQ-08` 均有明确可执行确立方式）。
  3. **真实切片运行与单位成本、估算与硬预算分离**：**满足**（`C-01`/`C-03` 已有基线 `bash scripts/ci.sh` 三后端 `25/25`、墙钟 `2.8s` 与 MoonBit 三后端 `&Trait`/UTF-16 探针切片；`C-02` 已有 `verify_d2_invariants.mjs` 独立复跑通过切片；未验证部分列为 `R-03`/`R-04`；`C = 5` 引用 `Q-01` 实测单位成本与本任务基线数据并标明假设，与 `0 美元` 硬预算分开列明）。
  4. **风险清单消除方式完备、立项期义务退休、首里程碑为竖切片**：**满足**（立项期义务 `R-01`/`R-02` 已验证退休，`R-03`/`R-04` 排入 `M-02`/`M-03` 且消除方式与分支明确，`M-01` 为完整可运行可验收的竖切片）。
- **独立复核证据**：`docs/layout-text-and-cache/evidence/d2/review-d2-verify.txt`。
- **下一步**：主 agent 派发工作者执行 `M-01 Step 1`（预期与完成条件已写入 `docs/layout-text-and-cache/layout-text-and-cache-acceptance.md`「下一步要达成的结果」）。
