# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| B-01 | d0 | blocking | D-06 | 条款3仅在干净缓存命中子节点未舍入累积原点变化且scale_factor为Some时触发重对齐；但当scale_factor跨帧变化(如None转Some(1.5)、1.0转1.5或1.5转None)而整树干净命中LayoutCache时，root原点(0,0)未变且转None时不满足Some条件，导致干净子树跳过重对齐并保留陈旧committed_frame(以及此前None模式下位移造成的陈旧last_parent_origin)；同时未明确scale_factor需先经try_positive_finite规范化防NaN破坏相等比较。后果：直接违反REQ-07与核心目标2零对齐偏差容忍。同类检查范围：所有scale_factor切换路径(None/正有限/非法值)与缓存命中重对齐路径。 | closed | d1: 修：修订D-06条款3，经try_positive_finite规范化scale_factor；跨帧变更时在干净缓存树上强制沿root_id执行force_realign提交刷新last_parent_origin与committed_frame（零冗余Solver/Measurer调用）；覆盖None与正有限全部切换；证据evidence/d1/d1-reverify.txt，已同步M-02与C-02 |
| B-02 | d0 | blocking | D-05/D-06 | hide_subtree与detached_committed存在三处状态机缺口：(1)D-05仅在节点标脏时清LayoutCache，未规定hide_subtree清空被隐藏整棵子树的LayoutCache；当Display::None切回Flex或拆离后重挂时，未标脏后代命中陈旧LayoutCache跳过递归与MeasureCache重测，导致后代Upsert永久丢失或透传已释放ShapedTextId；(2)D-06条款1仅检查detached_committed是否仍在root_id下而未检查路径上是否存在Display::None祖先，结合D-05容器后扫描仅检查先前已提交的Display::None直接子节点，把已提交可见节点重挂进已隐藏Display::None容器时Remove丢失且ShapedTextId泄漏；(3)REQ-07要求支持根节点切换，D-06未规定root_id切换时对旧last_root_id遗弃子树执行hide_subtree。后果：违反核心目标1/2与价值判断(ShapedTextId早释与泄漏容忍为0)。同类检查范围：全部隐藏/拆离/重挂/切根与Display::None恢复路径。 | closed | d1: 修：修订D-05与D-06条款1，确立hide_subtree无条件清空隐藏子树全部LayoutCache、detached_committed校验同时检查root_id可达性与路径无Display::None祖先、切根时对非可见旧last_root_id执行hide_subtree，并补全容器后扫描脏态Display::None子项；证据evidence/d1/d1-reverify.txt，已同步M-02 |
| B-03 | d0 | blocking | D-06 | 条款4规定节点缓存淘汰时即调用MeasureCache::drain_retired_into汇入tree级pending_retired_shaped；若自定义TextMeasurer复用或驻留ShapedTextId，在ComputeSize探测淘汰S1后立即drain移出MeasureCache.pending_set，随后PerformLayout调用MeasureCache::adopt(S1)时retain无法撤销已移入tree账本的S1，帧末release将对仍在采纳中的S1早释(在tree层复现Q-02 B-01)；另文本叶节点追加子节点转为容器(或清除文本)时，D-05/D-06未要求调用measure_cache.clear_all()释放旧采纳ShapedTextId导致泄漏。后果：违反价值判断(ShapedTextId早释与泄漏容忍为0)及L2接缝契约3.3节。同类检查范围：所有MeasureCache::measure/adopt/invalidate/clear_all与tree级pending_retired_shaped及RetainedDiagnostics::active_shaped_texts汇总路径。 | closed | d1: 修：修订D-05与D-06条款4，帧内缓存淘汰保留MeasureCache.pending_set的retain撤销保护，延迟至compute_incremental全部measure/adopt完成后再drain_retired_into汇入树级账本并release；文本叶转容器或clear_text在PerformLayout执行clear_all()释放旧采纳ShapedTextId；证据evidence/d1/d1-reverify.txt，已同步M-02 |
| N-01 | d0 | note | D-05 | ComputeSize模式不得覆写last_layout_input、raw_frame、edges、adopted_shaped_text_id或has_committed_frame，仅PerformLayout写入提交态，避免两趟求解探测污染RelayoutBoundary输入基准。 | note | |
| N-02 | d0 | note | D-03 | bind_children的on_change回调若在多条ListPatch批次中因早先一条补丁触发安全回退set_children(parent_id, rx_list.peek_array())，须立即break跳出批次循环，避免对已达终态的子链重复应用后续补丁。 | note | |
| N-03 | d0 | note | D-06 | detached_committed须保存完整带代数LayoutNodeId而非裸Int32槽位下标，防止同帧拆离后remove_node并复用槽位引发ABA误隐藏新节点。 | note | |
| N-04 | d0 | note | D-04 | 条款2中自身样式变脏与后代/文本变脏需保持style_dirty与self_dirty语义严格区分；条款3若dirty_roots候选边界因丧失资格向上提升至祖先anc，须同时清空提升路径上的LayoutCache并重检anc的祖先支配关系。 | note | |
| N-05 | d0 | note | R-01 | evidence/d0/delta-moonbit-probe.txt仅留存测试汇总未附探针源码；本次评审已在临时克隆三后端独立重建并复验全部R-01主张通过，确认R-01退休成立。 | note | |
| N-06 | d1 | note | D-06 | 条款3实现同scale_factor帧的干净缓存子节点位移重对齐时，应按子节点自身的last_parent_origin != child_origin直接判定是否递归子孙（避免父节点自身未位移但某干净子节点x/y改变时漏更新其子孙原点）；条款1切根若新root_id恰好为old_root后代，可跳过root_id分支以减少同帧对root_id的冗余Remove+Upsert。 | note | |

## d0 独立评审结论（首次立项的评审）

- **结论**：`需要修订`（登记 3 项阻塞问题 `B-01`、`B-02`、`B-03` 与 5 项非阻塞注意事项 `N-01..N-05`；`design-round` 推进至 `1/3`）。
- **四项评审条件核验**：
  1. **无未反驳阻塞问题**：**未满足**——检出 3 项状态机级阻塞问题并附可复现反例（证据：`docs/layout-arena-tree/evidence/d0/review-d0-verify.txt`）：
     - `B-01`（`D-06` 条款 3）：`scale_factor` 跨帧切换（`None <-> Some(sf)`、`Some(s1) -> Some(s2)`）且树干净命中 `LayoutCache` 时，按现口径仅在「原点变化且为 `Some(sf)`」才重对齐，导致跳过干净子树保留陈旧 `committed_frame` / `last_parent_origin`，且缺少 `try_positive_finite` 规范化；
     - `B-02`（`D-05/D-06`）：`hide_subtree` 未清空被隐藏整棵子树的 `LayoutCache`（导致 `Display::None -> Flex` 或拆离重挂后陈旧缓存命中丢 `Upsert` / 复用已释 `ShapedTextId`）；`detached_committed` 未检路径上的 `Display::None` 祖先（导致已提交可见节点重挂进已隐藏容器时漏 `Remove` 且泄漏 `ShapedTextId`）；`root_id` 切换时未对旧 `last_root_id` 遗弃子树执行 `hide_subtree`；
     - `B-03`（`D-06` 条款 4）：缓存淘汰时立即 `drain_retired_into` 移出 `MeasureCache.pending_set`，会破坏同帧 `PerformLayout` 调用 `MeasureCache::adopt(S1)` 时的撤销保护，在 `tree` 层复现 `Q-02 B-01` 早释；且文本叶节点追加子节点转为容器或清除文本时未 `clear_all()` 释放旧采纳 `ShapedTextId`。
  2. **验收契约与编号要求**：**满足**——`C-01..C-03` 字段齐全、残余容忍与 Task 一致、`REQ-01..REQ-09` 确立方式清晰。
  3. **真实切片运行、单位成本与估算**：**满足**——独立复跑基线 `bash scripts/ci.sh`（三后端 `54/54` 通过、0 警告）与 `verify_d0_invariants.mjs`（PASS）成立；估算引用 `Q-02` 实测单位成本并与硬预算（`0 美元`）分离。
  4. **风险清单、立项期义务退休与竖切片**：**满足**——独立在临时克隆三后端重建并跑通 `R-01` MoonBit 探针（验证 `@delta` 根导入 5 类 `ListPatch`、销毁中/已销毁 `OwnerScope` 判别、`without_owner`、`&Trait` 与诊断归零），确认 `R-01`/`R-02` 退休成立；`M-01` 为合理竖切片。
- **下一步**：主 agent 先 `snapshot design-d1`，逐项处置 `B-01`、`B-02`、`B-03`（修订 `D-05`/`D-06` 及对应验证切片与 `M-02` 验收条件）后再次派发首次立项独立评审（`d1`）。


## d1 独立评审结论（首次立项的评审）

- **结论**：`通过`（`B-01`、`B-02`、`B-03` 全部核验关闭成立；新增非阻塞注意事项 `N-06`；状态头已更新为 `status: 实现中`、`next-step: M-01 Step 1`）。
- **`diff design-d1` 与上一轮 `open` 项逐项核验**：
  1. **`B-01`（`closed` 成立）**：`D-06` 条款 3 已修订为经 `@geom.try_positive_finite` 规范化 `scale_factor`（核对 `src/geom/pkg.generated.mbti` 符号存在），跨帧变更（`None <-> Some(sf)`、`Some(s1) -> Some(s2)`）保留 `LayoutCache` 并沿 `root_id` 执行 `force_realign = true` 提交遍历刷新 `last_parent_origin` 与 `committed_frame`；同步更新 `C-02` 与 `M-02` 完成条件。独立复跑 `node docs/layout-arena-tree/evidence/d1/verify_d1_invariants.mjs` 验证 `1.0 -> 1.5 -> None -> NaN` 全路径通过。
  2. **`B-02`（`closed` 成立）**：`D-05` 与 `D-06` 条款 1 已确立 `hide_subtree` 无条件清空隐藏子树全部 `LayoutCache`、`detached_committed` 同时校验 `root_id` 可达性与路径无 `Display::None` 祖先、切根时对非可见旧 `last_root_id` 执行 `hide_subtree`，并补全容器后扫描脏态 `Display::None` 子项；同步更新 `M-02` 完成条件。独立复跑 `verify_d1_invariants.mjs` 验证 `B-02(1)`、`B-02(2)`、`B-02(3)` 全部通过。
  3. **`B-03`（`closed` 成立）**：`D-05` 与 `D-06` 条款 4 已改为帧内延迟排空 `MeasureCache` 待退役句柄至 `compute_incremental` 全部 `measure()`/`adopt()` 完成后（核对 `src/text/measure_cache.mbt` 中 `MeasureCache::retain` 对 `pending_set` 的撤销机制完全契合），并在文本叶节点转容器或 `clear_text` 后的 `PerformLayout` 中调用 `clear_all()` 释放旧采纳 `ShapedTextId`；同步更新 `M-02` 完成条件。独立复跑 `verify_d1_invariants.mjs` 验证 `B-03(1)`、`B-03(2)` 全部通过。
- **四项评审条件核验**：
  1. **无未反驳阻塞问题**：**满足**——账本 `blocking` 项（`B-01`、`B-02`、`B-03`）全部有效闭合，无新阻塞问题（`N-06` 为非阻塞实现注意事项）。
  2. **验收契约与编号要求**：**满足**——`C-01..C-03` 字段齐全、残余容忍与 Task 一致（均为 `0`），`REQ-01..REQ-09` 确立方式完备。
  3. **真实切片运行、单位成本与估算**：**满足**——基线 `ci.sh`（`54/54`）、`R-01` 三后端探针、`verify_d0_invariants.mjs` 与 `verify_d1_invariants.mjs`（6/6 反例切片 PASS）均已独立复验；`C = 5` 估算引用 `Q-02` 实测单位成本并与用户硬预算（`0 美元`）分离。
  4. **风险清单、立项期义务退休与竖切片**：**满足**——立项期义务风险 `R-01`/`R-02` 已退休，剩余 `R-03..R-05` 均有明确消除里程碑与分支；`M-01` 为合理竖切片。
- **下一步**：进入实现阶段，主 agent 按状态头 `next-step: M-01 Step 1` 与验收记录 `docs/layout-arena-tree/layout-arena-tree-acceptance.md`「下一步要达成的结果」派发工作者。
