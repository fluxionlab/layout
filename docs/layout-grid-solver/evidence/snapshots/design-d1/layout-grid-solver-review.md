# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| B-01 | d0 | blocking | D-05 | 行基线定位公式重复计入上外边距 + mt：D-05 第 3 项定义 row_max_ascent[r] = max(mt + child_baseline.unwrap_or(child_h))（已包含 mt），但定位公式写为 area_y + (row_max_ascent[r] - child_baseline) + mt。反例：项 A（mt=10, b=20, h=30）与项 B（mt=0, b=20, h=30）同处行 r 时 row_max_ascent=30，按 D-05 项 A 得 y=area_y+20、基线落在 area_y+40（偏离行基线 area_y+30 整整 +10 且溢出计算行高 40），项 B 基线在 area_y+30，二者无法对齐且违背核心目标 2 / REQ-06 零失真容忍，实现后必致 M-02 返工并触发冻结决定 D-05 修订。应修正为 child_y = area_y + row_max_ascent[r] - b（其中 b = child_baseline.unwrap_or(child_h)，等价于 area_y + mt + (row_max_ascent[r] - (mt + b))）；同类检查范围：D-05 基线行高需求聚合与首行基线向上导出公式。 | open | |
| B-02 | d0 | blocking | D-03 | W3C §8.5 第 3/4 步自动放置遗漏未放置的次轴确定项且硬编码负隐式轨道游标起点为 (0,0)：(1) 第 3 步公式 sec_limit = max(explicit_sec, current_max_sec_end, max_unplaced_sec_span, 1) 未纳入尚未放置但次轴确定的项（如 explicit 2 列，DOM 依次为 3 个 auto/auto 项和 1 个 col:4/row:auto 项：第 4 项在步骤 1–2 未放置，按 D-03 得 sec_limit=2，导致第 3 项误折行到 (1,0)、第 4 项落 (1,3)，违背 W3C §8.5 步骤 3 要求先将所有次轴确定项含未放置项计入隐式网格得 4 列、四项均排在行 0）；(2) 存在负次轴隐式轨道时（如 2 列显式网格中有项占 col:-5 即 Origin-Zero -2），W3C §8.5 步骤 3 隐式次轴范围为 [min_s, max_s) 且跨度校验相对宽度 max_s - min_s，步骤 4 游标初始位置（及 dense 重置）为隐式网格最起始行列线 (min_p, min_s) 而非硬编码 (0, 0)。后果：直接违背核心目标 1 / REQ-03 零失真容忍，导致 M-01 放置矩阵与 M-02 轨道归属跨里程碑返工。同类检查范围：D-03 步骤 3/4 的 Row/Column/RowDense/ColumnDense 全部四模式。 | open | |
| N-01 | d0 | note | D-06 | 绝对定位网格线映射基准：建议在实现中明确 Position::Absolute 的 GridLine::Index(k) 严格按 D-02 相对显式网格 E 映射至 Origin-Zero（k>0 -> k-1，k<0 -> E+1+k，绝不相对 total_tracks 倒数）再平移 +neg_count 落入 [0..total_tracks]，否则正/负隐式轨道存在时负线锚点会偏移。 | note | |
| N-02 | d0 | note | D-01 | SizingMode::ContentSize 协同：compute_grid_layout 与非 Grid 兼容回退应遵循 input.sizing_mode()（ContentSize 探测时忽略节点自身 style.width/height/min_*/max_* 除非传入 known_*，与 src/tree/solver.mbt:395-471 一致），避免嵌套 Grid 固有尺寸探测被自身样式截断。 | note | |
| N-03 | d0 | note | D-04 | W3C §11.5 中 Auto 与 MinContent 最小轨道函数的区分：当子项 overflow != Visible 且 min_* == Auto 时，自动最小贡献为 0.0（Auto 最小轨可缩至 0），但 min-content 贡献仍为其内容最小宽/高（MinContent 最小轨不应塌缩为 0），实现 §11.5 步序时应保留该区分。 | note | |
| N-04 | d0 | note | D-05 | 双轴 Auto 且带 aspect_ratio 子项：当 width==Auto、height==Auto 且 aspect_ratio==Some(r) 时，若行内轴按 normal 行为拉伸至 area_w，块轴应依据拉伸后的宽通过 aspect_ratio 推导高度而非独立按 AlignItems::Stretch 拉伸覆盖宽高比。 | note | |

## d0 首次立项评审结论

- **评审结论**：`需要修订`（`design-round` 推进至 `1/3`）
- **四项评审条件逐条核验**：
  1. **无未反驳的阻塞问题（概念 6）**：**未满足** — 检出 2 项阻塞问题：`B-01`（`D-05` 行基线定位公式重复计入 `+ mt`，违背核心目标 2 / `REQ-06`）、`B-02`（`D-03` W3C §8.5 步骤 3 遗漏未放置次轴确定项且步骤 3/4 负隐式轨道游标/边界硬编码 `0`，违背核心目标 1 / `REQ-03`）。另记 4 项非阻塞注意事项 `N-01..N-04`（不阻塞通过，不写入设计修订要求）。
  2. **验收契约字段与残余容忍**：**满足** — 核心目标 1–3 分别对应 `C-01..C-03`，字段齐全，残余容忍均为 `0`（与 Task 价值判断一致），全称阻塞编号要求 `REQ-01`/`REQ-09` 已写明静态与门禁确立方式，已逐项核对 `src/style`、`src/text`、`src/tree`、`src/geom` 接口（`VirtualTextMeasurer::assert_clean` 等符号均存在）。
  3. **真实切片运行、单位成本、估算与硬预算**：**满足** — 独立复跑基线 `bash scripts/ci.sh`（HEAD `da149df`）确认 `native`/`js`/`wasm-gc` 三后端 `84/84` 全绿零警告、`.mbti` 零漂移；已核对 `docs/layout-arena-tree/retro.md` 终态总结中 Q-04 实测单位成本与估算 `C = 5` 引用一致，硬预算 `0 美元` 与估算分列。
  4. **风险清单与首个里程碑竖切**：**满足** — 立项期义务 `R-01` 经源码核验与基线门禁实测已退休，`R-02..R-05` 各具消除里程碑与预设分支，`M-01` 为端到端竖切片并退休 `R-02`。
- **下一步**：主 agent 存快照 `design-d1` 前进入「再设计」（`d1`），逐项处理账本 `open` 项 `B-01`（`D-05`）与 `B-02`（`D-03`），随后重新派发独立评审。
