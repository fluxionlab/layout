# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| B-01 | d0 | blocking | D-05 | pending_retirements 仅在 ref_counts 1->0 时追加且不与 ref_counts 保持互斥/去重：同帧内槽位 LRU 淘汰或 invalidate 后再 adopt(id)（或宿主同帧复用返回同一 ID，或槽位覆写先减旧再增新且 old_id==new_id），会导致 release_retired 早释当前存活/采纳中的 ShapedTextId（is_active(adopted)==false）并在后续释放时触发重复释放（double_release_calls==1），直接违反核心目标 2、REQ-05 与价值判断（早释/重复释放容忍均为 0），并引发 M-02 与 Q-04 帧提交返工。证据：evidence/d0/review-d0-verify.txt。须确立 ref_counts 与待退役集合严格互斥且去重的结构不变量（retain 撤销待退役登记、槽位覆写先增新再减旧），并将淘汰后采纳复现纳入 R-03 与 M-02 验收。 | open | |
| B-02 | d0 | blocking | D-04 | 浮点容差与 R-01 边界验证存在两处已复现矛盾（证据：evidence/d0/review-d0-verify.txt）：(1) D-04 定义 tol(a,b)=max(1e-5, 1e-9*max(\|a\|,\|b\|)) 并声称拒绝 >=0.001px 真实收窄，但在 1e6 时 tol=0.001px、1e7（L2 接缝契约 §2.2 千万像素目标量级）时 tol=0.01px，放行 >=0.001px 收窄；(2) D-04(CACHE_EPS=1e-5) 比 D-06 折行容差(1e-9) 宽 10^4 倍，在 M-02 明确的 1e-7 抖动测试上（如 "hello world" w_max=88、w_req=88-1e-7），未缓存 D-06 折为 2 行(h=40) 而暖缓存 MaxContent->Definite 命中返回 1 行(h=20)，反之先测 Definite(88-1e-7) 再测 Definite(88) 误命中返回 2 行(h=40)，导致 2 倍高度失真；(3) R-01 实验 evidence/d0/cache-containment-exp.txt 未包含边界抖动与 1e7 量级切片且未留存可复核脚本/样本。违反核心目标 2 与 REQ-04 且属立项期关键主张未真实关闭，须修正 D-04 容差与 D-06/M-02 口径一致性并重跑含边界抖动与 1e7 切片的 R-01 实验留存可复核证据。 | open | |
| N-01 | d0 | note | D-02/D-06 | D-02 允许 font_size==0.0 与 LineHeight::Px(0.0)/Multiple(0.0)，而 D-06 声明 caret_rect 满足 Rect::is_empty()==false（line_height==0 时不成立）且 hit_test_point 按 y 定位行（实现须防 line_height<=0 时 y/line_height 产生 NaN/Inf）；同时可明确 try_with_font_size 是否拒绝 0.0。 | note | |
| N-02 | d0 | note | D-06 | D-06 在 Definite 软折行处理连续 ASCII 空白（如 "aa   bb"）时，实现须保证每行已落位簇的宽度计入 line.width（或悬挂空白不因 w_req 在 [w_actual, w_prev] 内收窄而折入下行），避免破坏 D-04 贪心宽度包含单调性。 | note | |
| N-03 | d0 | note | D-05 | M-02 实现时建议明确 cache_hits() 与 cache_misses() 为 MeasureCache 生命周期累计计数（不因 invalidate/clear_all 清零），与 VirtualTextMeasurer::measure_calls() 口径一致。 | note | |
| N-04 | d0 | note | C-01 | C-01 静态检查 '! grep -rn \'extern "\' src/text' 仅匹配带双引号写法，建议同时关注小写 extern "c" 或使用 '\bextern\b' 防止漏检。 | note | |

## d0 独立评审结论（首次立项的评审）

- **结论**：`需要修订`（`design-round` 已推进至 `1/3`，`status` 保持 `立项中`）。
- **四项评审条件核验**：
  1. **设计中没有未反驳的阻塞问题**：**未满足**——检出 2 项带复现证据的阻塞问题 `B-01`（`D-05` 待退役队列未与 `ref_counts` 保持互斥/去重导致同帧淘汰后采纳或重获同 ID 早释及重复释放）与 `B-02`（`D-04` 浮点容差公式在 `1.0e6..1.0e7` 量级违背 `>= 0.001 px` 拒绝声明、与 `D-06` `1.0e-9` 折行容差差 `10^4` 倍在 `1e-7` 抖动上产生 2 倍高度分歧，且 `R-01` 实验缺少该切片与可复核样本）。另有 4 项非阻塞注意事项 `N-01..N-04`（不阻塞通过、不要求写入设计）。
  2. **验收契约字段齐全、残余容忍一致、全称阻塞要求写明确立方式**：**满足**（`C-01..C-03` 字段完整、残余容忍与 Task 价值判断一致，`REQ-01..REQ-08` 确立方式齐备）。
  3. **真实切片运行与单位成本、估算与硬预算分离**：**部分满足**（基线 `bash scripts/ci.sh` 三后端 `25/25` 与 `R-02` MoonBit 1.0 三后端 `String::at`/`&Trait` 探针已由独立评审亲测复核通过，估算引用 Q-01 实测单位成本并与 `0 美元` 硬预算分离；但 `C-02`/`R-01` 的切片实验受 `B-02` 影响需在修订后补跑含边界抖动与 `1.0e7` 量级的真实可复核切片）。
  4. **风险清单消除方式完备、立项期义务退休、首里程碑为竖切片**：**部分满足**（`R-02` 独立复核退休成立，`R-03`/`R-04` 消除方式明确，`M-01` 为完整可验收竖切片；但 `R-01` 因 `B-02` 需重跑复验闭环）。
- **独立复核证据**：`docs/layout-text-and-cache/evidence/d0/review-d0-verify.txt`。
- **下一步**：主 agent 进入「再设计」（先 `snapshot design-d1`，逐项处置 `B-01`、`B-02` 并重跑 `R-01` 可复核切片实验后，再次派发首次立项独立评审）。
