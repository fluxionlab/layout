# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| N-01 | d0 | note | D-05 | 高分屏像素闭合断言口径与未舍入 padding 交互（参考 src/geom/pixel_grid.mbt:37-108）：(1) committed_frame 返回的兄弟框 (a, b) 已是相对舍入后父原点的物理像素整数倍，若断言公式 ((ox + a.x + a.w) * sf).round() == ((ox + b.x) * sf).round() 误用未舍入父原点 ox，当 ox*sf - snap(ox*sf) = ±0.5 时会落于 .5 半像素边界引发 1 ULP 误判，应使用累积已对齐父原点或直接核对 ((a.x + a.w) * sf).round() == (b.x * sf).round() 且与整数物理像素误差 <= 1e-9；(2) round_layout_frame_to_pixel_grid 保持 padding/border 未舍入，故末项右/下边缘与 parent.content_box() 严格闭合需使用四档缩放因子公倍数物理像素对齐的 padding（如 0/4/8/12 px）或与对齐后内容边界比对。 | note | |
| N-02 | d0 | note | D-02 | compute_block_layout 细节对齐：(1) 须遵循 input.sizing_mode()（ContentSize 探测时忽略节点自身 style.width/height/min_*/max_* 除非传入 known_*，与 src/flex/sizing.mbt:39 及 src/tree/solver.mbt:395-471 一致），保证 Flex/Grid 嵌套 Block 时固有尺寸协商准确；(2) content_size 溢出汇总口径建议与 src/flex/flex.mbt:120-136 及 src/grid 保持一致（padding-box 坐标系并区分 Overflow::Visible 与非 Visible 子项裁剪）。 | note | |
| N-03 | d0 | note | D-03 | LayoutEngine 二进制编码与生命周期提示：除重导出自由函数 @layout.encode_patches 与 LayoutEngine::compute_wire/compute_wire_view 外，可按需提供 LayoutEngine::encode_patches_view 复用内部 WireEncoder；同时在文档注释中注明 compute_wire_view 返回的 ArrayView[Byte] 仅在下次 compute_wire* 调用前有效（对齐 docs/l2-architecture-and-seam-contract.md §3.4 同步消费契约）。 | note | |
| N-04 | d0 | note | REQ-05 | 多趟协商零冗余塑形计数断言（参考 src/tree/solver.mbt:182-215 与 src/text/measure_cache.mbt）：VirtualTextMeasurer::measure_calls() 统计宿主真实 measure() 总次数，src/facade_nesting_test.mbt 可同时验证：(a) 首次多趟 Flex/Grid 嵌套协商期间同一 (node, text, constraint) 不重复触发宿主 measure()（stats.text_measure_calls 等于唯一约束对数且严格低于原始求解探测次数），(b) 相同约束下二次重算产生 0 次新增 measure_calls()。 | note | |

## d0 首次立项评审结论

- **评审结论**：`通过`（状态头推进为 `status: 实现中`，`next-step` 指向 `M-01 Step 1`）
- **四项评审条件逐条核验**：
  1. **无未反驳的阻塞问题（概念 6）**：**满足** — 独立核验 `D-01..D-06`、`R-01..R-05`、`C-01..C-03`、`REQ-01..REQ-09` 及实际源码（`src/{geom,style,text,wire,tree,flex,grid}/pkg.generated.mbti`、`src/geom/pixel_grid.mbt`、`src/tree/{solver,engine}.mbt`、`src/flex/{flex,sizing}.mbt`、`src/grid/{solver,alignment}.mbt`、`.deps/delta/src/{facade.mbt,pkg.generated.mbti,delta_test.mbt}`），未发现阻塞问题（0 `open` 阻塞项）；另记录 4 项非阻塞注意事项 `N-01..N-04` 供实现期参考，不阻塞通过。
  2. **验收契约字段与残余容忍**：**满足** — 核心目标 1–3 对应 `C-01..C-03`，人口权威来源、信任基、未知即失败、残余容忍（均为 `0`，与 Task「价值判断」逐项一致）、可执行命令清单、资格化方式与立项切片运行字段齐全；全部 9 条编号要求 `REQ-01..REQ-09`（含全称阻塞要求 `REQ-03`、`REQ-09`）均已明确确立方式与归属里程碑。
  3. **真实切片运行、单位成本、估算与硬预算**：**满足** — 本轮在 `HEAD 32a55dc`（基线代码 `60ad0db`）独立复跑 `bash scripts/ci.sh`（`native`/`js`/`wasm-gc` 三后端 `144/144` 全绿、零警告、`.mbti` 零漂移）、三后端 `--release` 全包测试（`144/144` 全绿）、全仓 `55` 个 `.mbt` 文件零 `extern` 扫描（`0` 命中）及 `.deps/delta` 零改动校验（`0` 脏文件）；逐项核对 `docs/layout-grid-solver/retro.md` 终态总结（L315–L319），估算 `C = 4` 所引用的实测单位成本与假设准确无误，硬预算（`0 美元`、已用 `0 美元`、无时间/圈数硬限额）与估算分列清晰。
  4. **风险清单与首个里程碑竖切**：**满足** — 立项期义务 `R-01`（7 子包 `110` 符号 0 冲突与根包泄漏门禁正/负向资格化）与 `R-02`（三后端 debug/`--release` 基线、纯 MoonBit 扫描与 `.deps/delta` 洁净）均已在 `d0` 退休并经独立复核；剩余 `R-03..R-05` 各具明确消除里程碑与预设分支；`M-01` 为端到端竖切片并直接消除最高跨模块集成风险 `R-03`。
- **下一步**：进入 `status: 实现中`，由主 agent 派发工作者执行 `M-01 Step 1`（详情、预期与预计投入已写入 `docs/layout-facade-and-parity/layout-facade-and-parity-acceptance.md`）。
