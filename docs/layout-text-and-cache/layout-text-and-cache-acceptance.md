# 验收记录：layout-text-and-cache

> 初始化来源：`d2` 独立评审（首次立项的评审）通过，进入 `M-01 Step 1`（Cycle 1 待执行）。

## 未闭合缺陷

无（首次立项评审刚通过，尚未进入实现与验收周期）。

## 根因与范围

无（尚无实现缺陷或验证缺口卡片）。

## 下一步要达成的结果

- **所属里程碑与步**：`M-01 Step 1`（竖切片：文本测量/查询契约 + `VirtualTextMeasurer` 与 UTF-16 代理对安全；覆盖 `REQ-01`、`REQ-02`、`REQ-03`、`REQ-06`、`REQ-07`）。
- **要成立的不变量**：
  1. **包边界与纯 MoonBit 不变量（REQ-01 / D-01）**：新建 `src/text/`（`fluxionlab/layout/text`），`src/text/moon.pkg` 仅依赖 `fluxionlab/layout/geom` 与 `fluxionlab/layout/style`；`src/text/` 内零 `extern` 声明；本步修改严格限于 `src/text/` 与 `docs/layout-text-and-cache/`，不触及 `src/geom/`、`src/style/`、根包 `src/*`、`scripts/`、`moon.mod`、`.deps/delta` 或队列文档。
  2. **边界净化与 `Eq + Hash` 不变量（REQ-02 / D-02）**：`TextStyle`（含 `LineHeight`、`FontWeight`、`FontStyle`、`TextWrap`、`max_lines`）与 `TextMeasureResult` 均派生 `Eq + Hash + Debug`，任意合法或非法输入（`NaN`、`±Inf`、`-0.0`、负值、越界 `FontWeight`、`max_lines <= 0`）经公开构造器/修改器后均不含 `NaN`/`±Inf`/`-0.0`，满足 `x == x` 自反性与相等值哈希一致；严格构造器 `try_*` 对非法输入返回 `None`。
  3. **公开 Trait 与特征对象不变量（REQ-03 / D-03）**：公开 `pub(open) trait TextMeasurer`（`measure` / `release`）与 `pub(open) trait TextLayoutQuery`（UTF-16 `Int32` 偏移的 `caret_rect` / `selection_rects` / `hit_test_point` -> `TextHitResult?`，含 `TextAffinity`），支持外部自定义实现并通过 `&TextMeasurer` / `&TextLayoutQuery` 特征对象在三后端零警告调用。
  4. **确定性测量、折行与 UTF-16 代理对零切裂不变量（REQ-06 / D-06）**：`VirtualTextMeasurer` 同时实现 `TextMeasurer` 与 `TextLayoutQuery`，满足 `D-06` 度量、行高/基线、硬换行 `\n`/`\r\n`、`Definite`/`MinContent`/`MaxContent` 软折行（含 `wrap_tol(max_w) = max(1.0e-6, 64.0 * DBL_EPSILON * max(|max_w|, 1.0))`）、`TextWrap`、`max_lines` 与空串 `""` 语义；对包含 UTF-16 代理对（如 Emoji 占 2 个 UTF-16 代码单元）的文本，折行、极窄宽度强制前进、`caret_rect`（含传入代理对内部偏移 `hi+1` 吸附）、跨多行 `selection_rects`（含反向拖拽与内部偏移向外完整包裹）及 `hit_test_point`（左右半区与多行）均零切裂、不产生 `NaN`/`Inf`（包含 `font_size == 0.0` 或 `line_height == 0.0` 边界）。
  5. **诊断计数与非法释放检测不变量（REQ-07 / D-07）**：`VirtualTextMeasurer` 精确维护 `measure_calls()`、`release_calls()`、`active_shaped_count()`、`is_active()` 及非法释放计数（重复释放、未知 ID、`ShapedTextId::none()` 释放），已释放/未知/`none()` ID 查询返回 `None`/`[]`，`assert_no_invalid_releases()` 与 `assert_clean()` 在负例下返回 `TextMeasurerError` 报错并在正常闭环下通过（含可选 `strict_abort? : Bool`）。
- **输入范围与判定标准**：
  - 覆盖正向与负向对照测试：`NaN`/`±Inf`/`-0.0`/负值/零字号零行高净化与 `try_*` 拒绝；外部自定义 `&TextMeasurer`/`&TextLayoutQuery` 实现；ASCII、CJK 全角、显式 `\n`/`\r\n`、空串 `""`、多组 Emoji 代理对与孤立代理项、`Definite`/`MinContent`/`MaxContent`、`Wrap`/`NoWrap`/`BreakWord`、`max_lines` 矩阵；以及正常释放与重复/未知/`none()` 非法释放负例。
  - 通过 `bash scripts/update-mbti.sh` 同步 `src/text/pkg.generated.mbti`（严禁裸跑 `moon info`），在 `native`、`js`、`wasm-gc` 三后端全部零警告通过，并留下检查点提交、`evidence/cycle-1/` 输出与本文件末尾「工作者提案」。
- **完成条件**：满足 `M-01` 全部 5 条量反映不了的完成条件、`C-01` 与 `C-03` 本地分支门禁全绿、提交检查点后由工作者在设计文档将 `M-01` 标为 `待审`。
- **下一圈（Cycle 1）可二元判定的预期**：
  1. `M-01 Step 1` 完成 `src/text/` 全部 `REQ-01/02/03/06/07` 交付与 `.mbti` 同步，三后端 `bash scripts/ci.sh` 全绿且零越界文件、零 `extern` 声明；
  2. 新增确定性测试集全部覆盖 `NaN` 净化、`&Trait` 特征对象、ASCII/CJK/`\n`/Emoji UTF-16 代理对零切裂与非法释放负对照检测，并由验收者在干净克隆上独立复验通过；
  3. `M-01` 在 Cycle 1 验收通过转为 `已完成`，进度量 `remaining-milestones(down)` 从 `3` 推进至 `2`。
- **预计投入**：工作者约 `4–6 分钟`（1 步）+ 验收者约 `2–3 分钟`（Cycle 1 干净克隆复验）。

## 门禁

- **当前应红（开始前缺失）**：`src/text/` 尚未建立，`src/text/pkg.generated.mbti` 与对应测试尚不存在。
- **完成应绿**：
  ```bash
  bash scripts/update-mbti.sh
  bash scripts/ci.sh
  ! grep -rn '\bextern\b' src/text
  git diff --name-only c2dd7f290005b9ba7db3ed66a1308b126b7a73ef..HEAD | grep -vE '^(src/text/|docs/layout-text-and-cache/)' | (! grep .)
  ```
- **不得退化**：基线 `src/geom/` 与 `src/style/` 既有 25/25 测试在 `native` / `js` / `wasm-gc` 三后端继续 100% 通过且零警告，`.deps/delta` 零改动。

## 工作者提案

- **所属步与检查点提交**：`M-01 Step 1`；代码检查点提交 `1352f41a30589a47be2ffc83cf9baec09ed2f505`（已将设计文档中 `M-01` 状态标为 `待审`，交由 Cycle 1 验收者独立判定）。
- **本步做了什么**：
  1. 新建隔离纯 MoonBit 子包 `src/text/`（`src/text/moon.pkg` 仅导入 `fluxionlab/layout/geom` 与 `fluxionlab/layout/style`，零 `extern` 声明，未触及任何归属外文件）。
  2. 在 `src/text/types.mbt` 实现 `LineHeight`（只读 `pub enum` + `normal`/`multiple`/`px`/`try_multiple`/`try_px`/`resolve`）、`FontWeight`（`#valtype` 夹紧 `1..=1000` + `try_new`）、`FontStyle`、`TextWrap`、`TextStyle`（全部 `priv` 字段 + 边界净化 `new`/`with_*`/`try_with_font_size`/`with_italic`/`is_italic`）与 `TextMeasureResult`（全员 `#derive(Eq, Hash, Debug)`，零 `NaN`/`±Inf`/`-0.0` 污染）。
  3. 在 `src/text/traits.mbt` 公开 `TextAffinity`、`TextHitResult`、`pub(open) trait TextMeasurer`（`measure` / `release`）与 `pub(open) trait TextLayoutQuery`（UTF-16 `Int32` 偏移的 `caret_rect` / `selection_rects` / `hit_test_point`）。
  4. 在 `src/text/virtual_measurer.mbt` 实现 100% 纯内存确定性 `VirtualTextMeasurer` 与 `pub suberror TextMeasurerError`，完整实现 `TextMeasurer` 与 `TextLayoutQuery`（ASCII 窄字符、CJK 全角、显式 `\n`/`\r\n`、孤立代理项安全、空串 `""`、`Definite`/`MinContent`/`MaxContent`、`Wrap`/`NoWrap`/`BreakWord`、`max_lines`、`wrap_tol`、UTF-16 代理对零切裂保护、单调不复用 ID、诊断计数器与非法释放检测器及 `assert_no_invalid_releases`/`assert_clean`/`strict_abort`）。
  5. 在 `src/text/text_test.mbt`（黑盒，含外部自定义 `&TextMeasurer`/`&TextLayoutQuery` 实现）与 `src/text/text_wbtest.mbt`（白盒，含 `wrap_tol` 量程与孤立高低代理项字节构造验证）编写 9 项全维度确定性测试，并通过 `bash scripts/update-mbti.sh` 生成 `src/text/pkg.generated.mbti`；自查中发现直接续行软折行边界（如 `"hello   😀world"` / `"😀🎉🚀"` 无丢弃空格处）`caret_rect` 落在前一行行尾而非下一行簇首的问题并当场修复并补充断言。
  6. 运行全量门禁 `bash scripts/ci.sh` 与静态边界检查，三后端（`native` / `js` / `wasm-gc`）均 `34/34` 通过（原基线 25 项 + 新增 `src/text` 9 项）、0 警告、`.mbti` 零漂移、`.deps/delta` 零改动。
- **实际投入**：约 5 分钟（墙钟，符合预计 4–6 分钟）；付费验证用量 `0 美元`。
- **对照预期的完成情况**：
  - `REQ-01` 包边界与纯 MoonBit：完成（`evidence/cycle-1/static-checks.txt` 确认仅依赖 `geom`/`style`、0 `extern`、仅改 `src/text/` 与 `docs/layout-text-and-cache/`）。
  - `REQ-02` 边界净化与 `Eq + Hash`：完成（覆盖 `NaN`/`±Inf`/`-0.0`/负值/极端 `1.0e308` 与 `try_*` 负对照）。
  - `REQ-03` 公开 Trait 与 `&Trait` 特征对象：完成（外部 `CustomProbeMeasurer` 与 `VirtualTextMeasurer` 均经 `&TextMeasurer` / `&TextLayoutQuery` 三后端零警告调用）。
  - `REQ-06` 确定性测量、折行与 UTF-16 代理对零切裂：完成（覆盖空串、ASCII/CJK/`\n`/`\r\n`/孤立代理项、零字号零行高、`Definite`/`MinContent`/`MaxContent`/`TextWrap`/`max_lines`/`wrap_tol`，及多组 Emoji 在极窄/零宽折行、`caret_rect` 内部偏移吸附、正反向多行 `selection_rects` 外扩与全行 `hit_test_point` 扫描零切裂）。
  - `REQ-07` 诊断与非法释放检测：完成（覆盖正常闭环、泄漏检测 `LeakedShapedTexts`、重复释放 `DoubleRelease`、未知 ID `UnknownShapedTextId`、`none()` 释放 `NoneShapedTextId`、组合多错 `InvalidReleases` 与 `strict_abort=true`）。
  - `M-01` 全部验收命令与门禁：本地全绿（`evidence/cycle-1/ci.txt`），已将 `M-01` 标为 `待审`。
- **进度量的本步值及来源**：待完成里程碑数 `remaining-milestones(down)` 工作者自测视图为 `M-01` 已就绪待审（若 Cycle 1 验收通过将由验收者从 `3` 更新至 `2`）；来源：`docs/layout-text-and-cache/evidence/cycle-1/ci.txt` 与 `docs/layout-text-and-cache/evidence/cycle-1/static-checks.txt`。
- **下一步提案及理由**：若 Cycle 1 独立验收通过并确认 `M-01` 为 `已完成`，建议进入 **`M-02 Step 1`（实现 `MeasureCache` 多槽位宽/高包含复用与 `ShapedTextId` 确定性互斥退役账本，退休 `R-03`，同步 `.mbti` 并通过三后端 `bash scripts/ci.sh`）**；理由：`M-01` 已提供稳定的 `TextStyle`/`TextMeasureResult`/`&TextMeasurer` 与带非法释放检测的 `VirtualTextMeasurer`，可直接按 `D-04`/`D-05` 无阻塞推进 `M-02`。
- **复评或换量提案**：无（`D-01..D-08` 与进度量 `remaining-milestones(down)`、估算 `C = 5` 均未失准，无需复评或换量）。
- **向主 agent 提过的问题及得到的回答**：无（设计文档与 `D-01..D-08` 规范清晰，无未决歧义）。
