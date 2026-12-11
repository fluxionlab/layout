# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| B-01 | d0 | blocking | D-08 | D-08规定Row交叉轴探测在容器交叉轴确定时传available_height=Definite(avail_inner_h)并主张随后PerformLayout(Definite(target_main),Definite(final_h))在MeasureCache中100%命中；同理D-04 §9.2在容器交叉轴确定且非拉伸时传avail_inner_cross-margin_cross。但核对src/text/measure_cache.mbt:47-56(axis_compatible)与src/tree/solver.mbt:473-488：Definite(v_prev)仅在v_req==v_prev或(v_req<=v_prev && entry_actual<=v_req+tol)时命中，当文本折行高度或兄弟撑高后的final_h大于avail_inner_h(如定高Row容器内文本溢出折行或被更高兄弟拉伸)时，v_req>v_prev导致100%缓存未命中并触发冗余TextMeasurer::measure调用。后果：关键技术主张与真实源码不符，直接违反核心目标2与REQ-07(多余测量残余容忍为0)且将导致实现期返工修改冻结决定D-08/D-04。同类检查范围：D-04 §9.2与D-08中所有面向文本叶节点的ComputeSize探测available_height参数(及区分唯一合法未命中情形即max_height截断致final_h<actual_h)。 | open | |
| B-02 | d0 | blocking | D-04 | D-04在多行折行与不定主轴容器求解上存在两处规格缺失：(1)§9.3折行仅写avail_inner_main==Definite(limit)，未规定当node_inner_main为None且容器自身存在max_inner_main时需参照src/tree/solver.mbt:353-373用max_inner_main截断avail_inner_main(否则width:Auto+max_width:Px+flex_wrap:Wrap在MaxContent或更宽父可用空间下不按max_width折行)；(2)§9.7不定主轴目标尺寸仅规定单行取clamp(total_hypothetical,...)，未定义多行(Wrap/WrapReverse)且node_inner_main为None时容器主轴尺寸及各行§9.7目标主轴尺寸(W3C §9.3/§9.9.1应取clamp(max_line_hypothetical_main,min_inner_main,min_opt(max_inner_main,avail_definite_main))供各行执行flex_grow/flex_shrink)。后果：M-01实现sizing.mbt与M-02多行对齐矩阵存在跨里程碑语义缺口，违反REQ-03/核心目标1零偏差容忍并引发完成M-01后的返工。同类检查范围：D-04全部不定主轴(单行/多行)×(MinContent/MaxContent/Definite)×(min/max约束)分支。 | open | |
| B-03 | d0 | blocking | C-02 | C-02存在两处冻结验收契约缺口：(1)人口与未知即失败条款声明核验src/flex/moon.pkg导入列表(严格限4个产品依赖，仅test允许fluxionlab/delta，承重REQ-01与核心目标2)，但命令清单完全缺失moon.pkg依赖检查命令且d0未做资格化；(2)extern静态检查正则仅匹配extern "js"/"C"/"c"，静默漏检MoonBit合法的extern "wasm"、extern "wasm-gc"及裸extern fn/type，违背概念2未知即失败与REQ-01零extern全称约束。后果：不满足评审条件2(阻塞性全称要求与冻结契约命令清单齐备且能拒绝失败)，若实现期补写将触碰固定约束6冻结契约修改。同类检查范围：C-02全部静态隔离命令及其正/负向资格化切片。 | open | |
| N-01 | d0 | note | D-07 | src/tree/tree.mbt:405的is_text_node仅检查slot.text is Some(_)，而src/tree/solver.mbt:576仅在(slot.child_count==0,slot.text,slot.text_style)同时成立时按文本叶求解；D-07 content_size分支与D-08文本叶判定应采用ctx.child_count(c)==0 && ctx.is_text_node(c) && ctx.text_style(c) is Some(_)，避免兼有text与子节点的容器误走文本叶公式。 | note | |
| N-02 | d0 | note | D-05 | W3C §9.7第4c步分配自由空间前应将未冻结项target_main重置为flex_base，且仅在(growing && remaining_free_space>0.0)时按flex_grow分配、在(!growing && remaining_free_space<0.0)时按scaled_shrink分配，防止冻结违约项后剩余空间反号导致反向伸缩。 | note | |
| N-03 | d0 | note | D-04 | W3C §9.2.3步骤B(aspect_ratio+确定交叉尺寸)在单行确定交叉尺寸容器且项可拉伸(无auto交叉margin)时需按§9.8将拉伸交叉尺寸视为确定值推导flex_base_size；且确定flex_basis需与width/height一致遵循BoxSizing(ContentBox加main_inset、BorderBox下限钳至main_inset)。 | note | |
| N-04 | d0 | note | C-02 | 工作区自查阶段除git diff --name-only <base>..HEAD外，建议确认git status --porcelain无越界未跟踪文件(干净克隆验收天然仅覆盖已提交树)。 | note | |


## d0 独立评审结论（首次立项的评审）

- **结论**：`需要修订`（登记 3 项阻塞问题 `B-01`、`B-02`、`B-03` 与 4 项非阻塞注意事项 `N-01..N-04`；状态头保持 `status: 立项中`，`design-round` 推进至 `1/3`）。
- **四项评审条件核验**：
  1. **无未反驳阻塞问题**：**未满足**——独立核对源码检出 3 项阻塞问题（证据：`docs/layout-flex-solver/evidence/d0/review-d0-verify.txt`）：
     - `B-01`（`D-08`，同类及 `D-04` §9.2）：针对定高 `Row` 容器，在文本叶 `ComputeSize` 探测传入 `available_height = Definite(avail_inner_h)` 并断言后续 `PerformLayout(Definite(target_main), Definite(final_h))` 100% 命中 `MeasureCache`——与 `src/text/measure_cache.mbt:47-56`（`axis_compatible`）真实语义冲突，在文本溢出定高容器或被兄弟撑高使 `final_h > avail_inner_h` 时必触发缓存未命中与多余 `TextMeasurer::measure` 调用；
     - `B-02`（`D-04`）：§9.3 多行折行未规定当 `node_inner_main == None` 时用 `max_inner_main` 截断 `avail_inner_main`，且 §9.7 不定主轴目标尺寸仅覆盖单行而遗漏多行（`Wrap`/`WrapReverse`）容器规则；
     - `B-03`（`C-02`）：`C-02` 声明检查 `src/flex/moon.pkg` 依赖边界但命令清单缺失对应检查与资格化，且 `extern` 正则仅匹配 `(js|C|c)` 静默漏检 `extern "wasm"` / `extern "wasm-gc"` 及裸 `extern fn`/`type`。
  2. **验收契约与编号要求**：**未满足**——`C-01`、`C-03` 完备，但 `C-02` 存在 `B-03` 所述冻结契约命令缺口与正则盲区。
  3. **真实切片运行、单位成本与估算**：**满足**——独立复跑 `bash scripts/ci.sh` 确认基线 `522b44a` 在 `native` / `js` / `wasm-gc` 三后端全部 `84/84` 通过、零警告、`.mbti` 与 `.deps/delta` 零改动；核实 `Q-04` 实测单位成本引用（`docs/layout-arena-tree/retro.md:476-481`）准确，`C = 5` 估算与硬预算（`0 美元`）清晰分离。
  4. **风险清单、立项期义务退休与竖切片**：**满足**——独立复核 `R-01`（基线 CI 与自动发现）与 `R-02`（`src/tree`/`src/text`/`src/style`/`src/geom` 接缝审计）退休成立，剩余 `R-03..R-05` 均有清晰消除里程碑与触发分支；`M-01` 为合理竖切片。
- **下一步**：主 agent 先执行 `node prompt/skill/cycle.mjs docs/layout-flex-solver snapshot design-d1`，逐项处置 `B-01`、`B-02`、`B-03`（修订 `D-08`、`D-04`、`C-02` 并对补齐后的 `C-02` 静态检查执行正/负向对照资格化）后再次派发首次立项独立评审（`d1`）。
