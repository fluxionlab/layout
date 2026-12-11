# 任务

status: 进行中

会话后端：Antigravity（独立顶层会话；编排任务内部子角色使用 Antigravity 原生 `invoke_subagent` 隔离执行）
会话启动：`/Users/draco/Work/fluxionlab/layout/main/prompt/skill/new-antigravity-session.md`（执行 `bash /Users/draco/Work/fluxionlab/layout/main/prompt/skill/new_antigravity_session.sh -w <执行目录> --model gemini-4-carbon-high "<prompt>"`）
会话启动参数：`-w /Users/draco/Work/fluxionlab/layout/main --model gemini-4-carbon-high`
主仓库根：`/Users/draco/Work/fluxionlab/layout/main`（检出主分支 `main`，远端 `origin`）
hub：`/Users/draco/Work/fluxionlab/layout`（隔离 worktree 建在 `<hub>/<任务名>`）
并发上限：3（同时处于`修复中`的行数上限）
模型放置（编排项）：主 agent Gemini 4 Carbon / High；独立评审 Gemini 4 Carbon / High；工作者 Gemini 4 Carbon / High；验收者 Gemini 4 Carbon / High

我们在全局有生成任务的 skill，它们能自动启动新 session，用主从编排或循环的方式解决问题。每个任务一次只处理一个问题；本文按`依赖`列与`并发上限`同时运行多个互不依赖的任务，`隔离`=`worktree` 的任务各在自己的 worktree 与分支上运行，完成时由任务自己合入 `main`。队列项分三类：`编排`项派发一个主从编排任务（新 session 生成任务文件并作为主 agent 运行到终态，终态后接力回本文）；`循环`项派发单个循环任务；`并列`项派发一个并行批次（由新 session 建立并行监督，汇合完成后接力回本文）。

你的任务是：检查一次本文「队列」表，并按下面的分支执行。处理完即结束，不要向用户提问。

你只做队列调度、改本文「队列」表中的状态、按「建立 worktree」与「收尾 worktree」执行 git 命令、按第 0 步同步本文的改动、按模板启动新 session。不要自己调用任务生成 skill，不要自己当主 agent，不要自己建立并行监督或执行汇合，不要自己执行 Task 1，不要自己修复代码。不要修改来源文档。不要改写队列项的范围或正文。

## 分支

0. 在主仓库根执行 `git pull --ff-only`，然后读本文「队列」表。本文的每次改动在标记后立即同步。下文的「同步」指：在主仓库根提交本文的改动并 `git push origin main`；推送被拒绝时 `git pull --ff-only`，从第 0 步重新执行一次。

1. 如果本文开头 status 为`已解除`或`已完成`，直接结束，不启动新 session。

2. 如果全部任务都已经结束（没有`未修复`也没有`修复中`）：将本文开头 status 改为`已完成`，同步后直接结束。

3. 对每一个`修复中`的任务，按该行`类型`检查进度：`编排`项与`循环`项读任务方案文档 `<执行目录>/docs/${任务名}/${任务名}.md`，按 3.1–3.3 执行；`并列`项读并列文档 `prompt/${任务名}.md`，按 3.4–3.6 执行。`执行目录`由该行`隔离`列决定：`main` 为主仓库根，`worktree` 为 `/Users/draco/Work/fluxionlab/layout/${任务名}`。

   3.1. 如果 status 为`已完成`：`隔离`=`worktree` 时先按「收尾 worktree」执行；收尾成立后（或`隔离`=`main`）将该行状态改为`已修复`，同步。收尾不成立时该行保持`修复中`，在结束前报告。

   3.2. 如果 status 为`停止尝试`、`不可实现`或`协议失败`：将该行状态改为`已终止`，同步。worktree 与分支保留给用户，本文不处理。

   3.3. 如果没有该文件，或 status 为`立项中`或`实现中`：该行不动。

   3.4. 如果 status 为`已完成`：将该行状态改为`已修复`，同步。

   3.5. 如果 status 为`部分完成`或`已解除`：将该行状态改为`已终止`，同步。汇合残留的 worktree 与分支保留给用户，本文不处理。

   3.6. 如果没有该文件，或 status 为`进行中`或`汇合中`：该行不动。

4. 当`修复中`的行数少于`并发上限`时派发：按优先级（相同则取表中更靠前的一行）选取一个`未修复`、且`依赖`列中每个 id 的状态都为`已修复`（`依赖`为`无`视为满足）的任务；`隔离`=`main` 的行只在没有其它`隔离`=`main` 的`修复中`行时可派发；先把该行状态改为`修复中`并同步；`隔离`=`worktree` 时按「建立 worktree」执行；再按该行`类型`选模板作为 prompt：`编排`用「编排派发模板」，`循环`用「循环派发模板」，`并列`用「并列派发模板」。把模板中的`${任务名}`换成该行的任务名、`${范围}`换成该行范围的原文、`${执行目录}`换成该行的执行目录；`隔离`=`worktree` 的`编排`项保留模板第 6 条，其它情况删去第 6 条。用「会话启动」中的方法启动新 session（必须执行 `bash /Users/draco/Work/fluxionlab/layout/main/prompt/skill/new_antigravity_session.sh` 创建独立顶层会话，不得用当前会话的 `invoke_subagent` 代替），启动参数为「会话启动参数」中的参数并把 `-w` 改为该行的执行目录，prompt 为填好的模板。重复本步直到`修复中`的行数达到`并发上限`或没有可派发的任务。`依赖`中含`已终止`任务的行不可派发，在结束前报告。

5. 结束前报告：本轮改动的行、启动的 session、因依赖未满足或收尾不成立而未处理的行。本轮没有任何改动时只报告一句。

## 建立 worktree

在主仓库根执行；`git status --porcelain` 非空时先 `git add -A && git commit -m "queue: 派发前提交" && git push origin main`。

```bash
git worktree add -b ${任务名} /Users/draco/Work/fluxionlab/layout/${任务名} main
bash /Users/draco/Work/fluxionlab/layout/${任务名}/scripts/ensure-deps.sh /Users/draco/Work/fluxionlab/layout/${任务名}
```

## 收尾 worktree

在主仓库根执行。成立条件：`git fetch origin && git merge-base --is-ancestor ${任务名} origin/main` 退出 0（任务的分支已合入 `main`）。成立时（远端分支已不存在时跳过最后一条）：

```bash
git worktree remove /Users/draco/Work/fluxionlab/layout/${任务名}
git branch -d ${任务名}
git push origin --delete ${任务名}
```

不成立时不执行任何删除，该行保持`修复中`。

## 编排派发模板

```
生成主从编排任务并执行：
使用全局 skill orchestrated-task（阅读 `/Users/draco/.codex/skills/orchestrated-task/SKILL.md`）生成任务文件，然后在本 session 里作为主 agent 执行它。需求：${范围}，以其中描述的事项为任务需求。

注意：
1. 一定使用 ${任务名} 作为任务 slug（任务文件 docs/${任务名}/${任务名}-task.md）。范围中的「本文」指主仓库根队列文档 `/Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md`（请从该绝对路径读取「各项共同约定」及对应的 Q-xx 正文）。
2. 模型放置：主 agent Gemini 4 Carbon / High；独立评审 Gemini 4 Carbon / High；工作者 Gemini 4 Carbon / High；验收者 Gemini 4 Carbon / High。在 Antigravity 内派发子角色时使用 `invoke_subagent`（`TypeName: "self"`, `Model: "inherit"`，继承当前主会话 Gemini 4 Carbon High 模型；brief 中写明本任务执行目录 `${执行目录}` 以便子角色每次 `run_command` 先 `cd "${执行目录}"`），并用 `send_message` 实现同一步续用与双工问答。
3. 本任务属于队列 `/Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md`。生成任务文件时，在「任务」一节的「任务特定说明」里写入下面这段接力条款（原文），并在 retro.md 的运行标题之后重复一次：「本任务属于队列 `/Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md`。主 agent 在任何终止出口（状态头 status 为 已完成、停止尝试、不可实现 或 协议失败）向用户报告之后，使用 `/Users/draco/Work/fluxionlab/layout/main/prompt/skill/new-antigravity-session.md` 中的方法启动一个新的 chat（执行 `bash /Users/draco/Work/fluxionlab/layout/main/prompt/skill/new_antigravity_session.sh -w /Users/draco/Work/fluxionlab/layout/main --model gemini-4-carbon-high "Please execute /Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md"`），只要启动并确认输出 conversationId 就可以结束，不要自己执行队列文档。主会话中断后恢复的主 agent 到终态时同样执行本条。」
4. 生成后不要停下等待用户：立即按任务文件「主 agent」段的「首次进入」开始立项，并全程作为主 agent 运行到终态，终态后按第 3 条接力。若 docs/${任务名}/${任务名}-task.md 已经存在（上一个主会话中断），不要重新生成，按「主会话中断后的恢复」继续。
5. 生成阶段无法完成（准入分类或价值判断写不出、前置资源不满足等需要用户决定的情况）时不要向用户提问：把原因写进 docs/${任务名}/retro.md（目录不存在则创建；不要写任务文件和方案文档），到主仓库根队列文档 `/Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md`「队列」表中把任务名为 ${任务名} 的一行状态改为`已终止`，在主仓库根提交改动并 `git push origin main`，然后用第 3 条的方法启动 `Please execute /Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md`，启动即结束。重新派发时沿用同一 slug 与目录（只留下 retro.md、没有任务文件的目录不算已有任务），不改用 -v2 等新 slug。
6. 本任务在隔离 worktree `${执行目录}`（分支 `${任务名}`，从 `main` 切出）上执行，不直接改动 `main`：检查点提交推送到 `origin ${任务名}`。生成任务文件时把本条写进「任务特定说明」，并把「合入 main」作为最后一个里程碑的完成条件：工作者把最新 `origin/main` 合并进分支（`git fetch origin && git merge --no-edit origin/main`，不用 rebase；冲突按仓库规则解决，共享的台账与清单取并集），本地全量门禁 `bash scripts/ci.sh` 通过后推送分支（`git push -u origin ${任务名}`），执行 `gh pr create --base main --head ${任务名} --fill` 并 `gh pr merge ${任务名} --merge`（本地研发阶段合入条件以本机 `bash scripts/ci.sh` 全绿为准，不阻塞等待远程云端 runner）；验收者在 `origin/main` 的干净克隆上（设置 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）运行 `bash scripts/ci.sh` 独立核验该里程碑。终态之后、接力之前，主 agent 确认 `docs/${任务名}/` 终态记录已全部提交（工作区 `git status --porcelain` 为空），再把终态的记录提交合入 `main`：`git fetch origin && git merge --no-edit origin/main && git push origin HEAD:main`（若推送因并发合入被拒绝，重新执行一次 `git fetch origin && git merge --no-edit origin/main && git push origin HEAD:main`；此时分支领先 `main` 的只有 `docs/${任务名}/` 的记录提交，不重跑合入前检查）。`.deps/delta` 是指向 `/Users/draco/Work/fluxionlab/delta` 的只读符号链接，严禁对其任何文件做写操作或无路径裸跑 `moon info`（统一使用 `bash scripts/update-mbti.sh`）；`bash scripts/ci.sh` 为纯内存无共享端口门禁，支持多 worktree 并行独立运行。队列文档本身只在主仓库根 `/Users/draco/Work/fluxionlab/layout/main` 改动，不在本 worktree 改动。
```

## 循环派发模板

```
生成循环任务：
${范围}，深度求证其中指出的所有问题，如果问题存在就进行修复。

注意：
1. 一定使用 ${任务名} 作为任务名.
2. 启动新 session 的部分使用 `/Users/draco/Work/fluxionlab/layout/main/prompt/skill/new-antigravity-session.md` 的版本（参数 `-w <目录> --model gemini-4-carbon-high`）.
3. 如果正常生成任务，完成后应该直接启动新 session 执行 Task 1.
4. 本循环任务属于队列 `/Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md`。生成任务文件时必须把该路径写入任务文件头部 `queue:` 字段，并把所有终止出口写成启动 `Please execute /Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md`（不要写成「终止，不启动新的 chat」）。
```

## 并列派发模板

```
建立并行监督（队列内嵌模式）：
使用全局 skill parallel-supervisor 的队列内嵌模式建立并行监督。${范围}，按该正文小节中的子项表建立，不要重新拆分、不要合并子项，也不要重新判定改动面。

注意：
1. 一定使用 ${任务名} 作为监督名，并列文档为 prompt/${任务名}.md。范围中的「本文」指队列文档 `/Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md`。
2. 本批次属于队列 `/Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md`：建立时必须把 `queue: /Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md` 写入并列文档头部，汇合终止句写成启动 `Please execute /Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md`；队列接力使用 `/Users/draco/Work/fluxionlab/layout/main/prompt/skill/new-antigravity-session.md`，启动参数 `-w /Users/draco/Work/fluxionlab/layout/main --model gemini-4-carbon-high`。
3. 全部扇出即完成，不要等待，不要自己执行 Task 1，也不要自己执行「分支」或「汇合」一节。
```

## 队列

来源：依据仓库权威规范 `docs/agent-project-profile.md`、跨仓接缝规范 `docs/l2-architecture-and-seam-contract.md`、`AGENTS.md` 及上游只读 `@delta` 契约（`.deps/delta/src/*.mbti`），在 MoonBit 1.0 三后端（`native` / `js` / `wasm-gc`）下从零构建完整的 **FluxionLab L2 纯 MoonBit 增量约束布局与文本测量缓存内核 `fluxionlab/layout`**：覆盖基础几何与无裂缝像素网格对齐、完整盒模型/Flexbox/Grid 样式代数、同步可注入文本测量与多槽位约束缓存及 `ShapedTextId` 退役释放生命周期、基于 Arena 与 `@delta` `OwnerScope` 的响应式布局树及 `RelayoutBoundary` `O(|Δ_layout|)` 增量脏传播底座、W3C Flexbox 完整约束求解器、CSS Grid 核心轨道与自动放置求解器、8 字节自然对齐扁平二进制序列化协议，以及 `Flex <-> Grid` 深度嵌套统一门面与 Perceus 双重 `RetainedDiagnostics` 零泄漏压力门禁。

| id | 优先级 | 状态 | 类型 | 任务名 | 依赖 | 隔离 | 范围 |
|---|---|---|---|---|---|---|---|
| Q-01 | P0 | 修复中 | 编排 | layout-geom-and-style | 无 | worktree | 阅读本文 Q-01 正文 |
| Q-02 | P0 | 未修复 | 编排 | layout-text-and-cache | Q-01 | worktree | 阅读本文 Q-02 正文 |
| Q-03 | P0 | 未修复 | 编排 | layout-binary-wire | Q-01 | worktree | 阅读本文 Q-03 正文 |
| Q-04 | P0 | 未修复 | 编排 | layout-arena-tree | Q-02 | worktree | 阅读本文 Q-04 正文 |
| Q-05 | P0 | 未修复 | 编排 | layout-flex-solver | Q-04 | worktree | 阅读本文 Q-05 正文 |
| Q-06 | P0 | 未修复 | 编排 | layout-grid-solver | Q-04 | worktree | 阅读本文 Q-06 正文 |
| Q-07 | P0 | 未修复 | 编排 | layout-facade-and-parity | Q-03, Q-05, Q-06 | worktree | 阅读本文 Q-07 正文 |

### 各项共同约定

每一项正文均以本节为共同前提与默认价值判断；各项正文补充该项特有的目标、子包单向依赖边界与验收约束。

- **权威画像与环境**：`docs/agent-project-profile.md` 与 `docs/l2-architecture-and-seam-contract.md` 已在仓库就绪（生成编排任务文件时将当前 worktree 中的 `docs/agent-project-profile.md` 全文逐字嵌入，无需停下等待人工确认画像）。执行任何 shell 命令前先 `cd` 进入本任务执行目录，并设置 `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH"` 与 `export DELTA_DIR="/Users/draco/Work/fluxionlab/delta"`（确保验收者在任意临时干净克隆目录运行 `bash scripts/ci.sh` 时均可自动解析 `.deps/delta`）。本机前置资源 `moon`、`node`、`gh` 与 `prompt/skill/cycle.mjs` 均已就绪。
- **跨仓接缝与只读铁律**：上游 `fluxionlab/delta`（`/Users/draco/Work/fluxionlab/delta`，工作区链接于 `.deps/delta`）严格只读，严禁修改本仓库之外的任何文件；更新公开接口 `.mbti` 必须且只能运行 `bash scripts/update-mbti.sh`（严禁不带路径裸跑 `moon info`）。全部子包保持 100% 纯 MoonBit，严禁引入 `extern "js"` 或平台专有 `extern "C"`。
- **统一门禁（A 类可执行契约基础）**：每个工作步检查点与每个里程碑验收均须通过 `bash scripts/ci.sh`（覆盖 `.deps/delta` 链接检查、`moon fmt --check ./src`、全子包 `pkg.generated.mbti` 零未提交漂移与零未跟踪残留、`native` / `js` / `wasm-gc` 三后端 `moon check --deny-warn` 与 `moon test` 全绿，以及 `.deps/delta` 零改动校验）。
- **准入分类与价值判断通用口径**：
  - **准入分类**：全部队列项的核心目标均通过仓库内确定性单元/属性/复杂度/生命周期测试套件与 `bash scripts/ci.sh` 三后端判定（**A 类可执行契约**）。对涉及“Perceus 与 `@delta` 销毁零残留”“`O(|Δ_layout|)` 局部重排访问计数”“高分屏相邻边缘零裂缝”“`Eq` 结构零 `NaN` 污染”的不变量，统一通过显式诊断计数器（`RetainedDiagnostics` + `@delta.Runtime::diagnostics()`）、测量与求解器访问计数器及边界矩阵断言在三后端实测验证，残余容忍一律为 `0`。
  - **付费验证上限**：`0 美元`（纯本地内存确定性几何与集合计算，不依赖任何外部付费 API 或云端服务）。
  - **范围判定**：在 `Q-01` 至 `Q-06` 中，每个任务**只允许新建与修改自身归属的 `src/<subpkg>/` 子包目录与 `docs/<任务名>/` 目录**，严禁修改根包 `src/moon.pkg`、`src/layout.mbt`、`src/layout_test.mbt`、`README.mbt.md`、`moon.mod`、`scripts/` 或非归属兄弟子包，从机制上保证并行 worktree 合入 `main` 时零源码与零 `.mbti` 冲突；跨子包建议或范围外发现统一登记在 `docs/<任务名>/retro.md` 或设计风险表。
  - **降级分支**：核心几何/接缝契约、双重 `RetainedDiagnostics` 归零与三后端 `--deny-warn` 全绿无降级分支；首期非目标（CSS 字符串解析、书写方向 `vertical-rl`、Table/Float 传统流式排版、2D 仿射变换渲染）明确不在范围内，若个别辅助构造器受 MoonBit 静态类型系统约束需采用具名变体替代重载，在设计决定 `D-n` 中记录依据即可。

### Q-01 正文

目标：
1. 在 `src/geom/`（包路径 `fluxionlab/layout/geom`，零内部子包依赖）建立跨仓度量衡严格对齐的基础代数句柄、几何原语、帧输出契约与无裂缝像素网格对齐算法（遵循 `docs/l2-architecture-and-seam-contract.md` 第 2 节与第 3.2 节）：
   - **代数安全句柄**：使用 `#valtype` 定义带 `Int32` 下标与 `Int32` 代数（generation）的私有构造 `LayoutNodeId`（不暴露裸下标伪造入口，提供包内或受控槽位分配辅助、`invalid()`、`is_valid()`、`index()`、`generation()` 及无损 64 位编解码 `to_u64()` / `from_u64()`）与不透明宿主塑形段落标识 `ShapedTextId`（`none()`、`is_none()`、`from_u64()` / `to_u64()`）。
   - **无 `NaN` 污染的 `Double` 几何类型**：定义 `Point`、`Size`、`Edges`（`top`、`right`、`bottom`、`left` 及水平/垂直轴求和与内缩辅助）与左上角原点 `Rect`（`x`、`y`、`width`、`height`）。提供边界净化构造/校验（将 `NaN` 或非法非有限输入归一到安全有限值或显式 `Option`，严防 `NaN` 混入实现 `Eq` 的结构破坏 `@delta` 相等性短路）；严格实现**非正宽高空矩形在 `Rect::union` 包围盒并集中作为单位元**（不得将包围盒拉向 `(0.0, 0.0)`）且 `contains` 不包含任何点。
   - **布局帧与增量 Patch 契约**：定义 `LayoutFrame`（未叠加父容器滚动偏移的父相 `rect : Rect`、子内容溢出总尺寸 `content_size : Size`、已解析 `padding : Edges` 与 `border : Edges`、首行基线 `first_baseline : Double?`、当前采纳的 `shaped_text_id : ShapedTextId`）以及增量输出枚举 `LayoutPatch`（`Remove(node_id~, user_tag~)` 与 `Upsert(node_id~, user_tag~, frame~)`，携带 64 位 `user_tag : UInt64` 防止跨仓同帧槽位复用 ABA 误写）。
   - **高分屏无裂缝累积边缘像素对齐**：实现支持任意正数 `scale_factor : Double`（如 `1.0`、`1.25`、`1.5`、`2.0`、`3.0`）的父子累积原点边缘舍入函数（由父节点累积绝对逻辑原点 `(ox, oy)` 对子节点左右/上下绝对边缘分别执行 `round(edge * scale) / scale` 后反推闭合宽高与相对偏移，而非独立 `round(width)`），从数学上消除相邻兄弟节点间的 `1px` 物理裂缝或溢出。
2. 在 `src/style/`（包路径 `fluxionlab/layout/style`，仅依赖 `src/geom`）建立供统一节点树持有的完整盒模型、Flexbox 与 CSS Grid 样式描述层：
   - **基础尺度与盒模型枚举**：`AvailableSpace`（`Definite(Double)`、`MinContent`、`MaxContent`）、`Dimension`（`Auto`、`Px(Double)`、`Percent(Double)`，构造入口过滤 `NaN`）、`LengthPercentage`（`Px(Double)`、`Percent(Double)`）、`DimensionEdges`（供 `margin` 与 `inset` 支持单边 `Auto`）、`LengthPercentageEdges`（供 `padding` 与 `border`）、`BoxSizing`（默认 `BorderBox` 及 `ContentBox`）、`Display`（`Flex`、`Grid`、`Block`、`None`）、`Position`（`Relative`、`Absolute`）、`Overflow`（`Visible`、`Hidden`、`Scroll`、`Clip`，支持 X/Y 双轴表达）。
   - **Flexbox 完整样式类型**：`FlexDirection`（`Row`、`RowReverse`、`Column`、`ColumnReverse`）、`FlexWrap`（`NoWrap`、`Wrap`、`WrapReverse`）、`JustifyContent`（`FlexStart`、`FlexEnd`、`Center`、`SpaceBetween`、`SpaceAround`、`SpaceEvenly`）、`AlignItems`（`Stretch`、`FlexStart`、`FlexEnd`、`Center`、`Baseline`）、`AlignSelf`（`Auto` 及全部对齐项）、`AlignContent`（`Stretch`、`FlexStart`、`FlexEnd`、`Center`、`SpaceBetween`、`SpaceAround`、`SpaceEvenly`）。
   - **CSS Grid 核心样式类型**：`GridMinTrack`（`Auto`、`MinContent`、`MaxContent`、`Px(Double)`、`Percent(Double)`）、`GridMaxTrack`（`Auto`、`MinContent`、`MaxContent`、`Px(Double)`、`Percent(Double)`、`Fr(Double)`）、`GridTrackSize`（单轨道与 `MinMax(GridMinTrack, GridMaxTrack)` 及重复轨道展开描述）、`GridAutoFlow`（`Row`、`Column`、`RowDense`、`ColumnDense`）、`GridLine`（`Auto`、`Index(Int32)`、`Span(Int32)`）、`GridPlacement`（行/列起止线）。
   - **统一 `BoxStyle` 与辅助语义**：聚合尺寸（`width`/`height`/`min_width`/`min_height`/`max_width`/`max_height`）、`aspect_ratio : Double?`（仅接受正有限值）、边距边框内边距、`inset`、`gap`（`row_gap`/`column_gap`）、`order : Int32`、Flex 字段与 Grid 字段；提供 `BoxStyle::default()`、人体工学函数式修改器/构造器，以及判定节点自身样式是否具备 `RelayoutBoundary` 候选资格的纯函数谓词。
边界：**只允许新建与修改 `src/geom/`、`src/style/` 及 `docs/layout-geom-and-style/`**；严禁触碰根包 `src/` 下的既有文件或其它子包目录。
验收约束：`bash scripts/ci.sh` 在 `native`、`js`、`wasm-gc` 三后端零警告全绿；测试覆盖 `LayoutNodeId`/`ShapedTextId` 64 位无损往返、空矩形 `union` 单位元性质、`NaN` 输入净化后 `BoxStyle`/`Rect` 的 `Eq` 自反性，以及在 `1.25x`/`1.5x`/`2.0x`/`3.0x` 缩放因子下不少于 200 组任意分数切分相邻兄弟矩形对齐后 `left_i + width_i == left_{i+1}` 零裂缝不变量；完成 PR 合入 `main` 并在干净克隆核验通过。
价值判断：A 类确定性契约；`NaN` 逃逸与相邻像素裂缝残余容忍均为 `0`；付费上限 `0 美元`。

### Q-02 正文

目标：
1. 在独立子包 `src/text/`（包路径 `fluxionlab/layout/text`，仅依赖 `src/geom` 与 `src/style`）定义解耦操作系统字体引擎的同步文本测量、塑形标识透传与 UTF-16 几何查询契约（遵循 `docs/l2-architecture-and-seam-contract.md` 第 2.4 节与第 3.3 节）：
   - **文本测量请求与结果**：定义无 `NaN` 且满足 `Eq + Hash` 的 `TextStyle`（字体标识、字号、行高、字重/斜体、折行策略与最大行数约束等）及 `TextMeasureResult`（逻辑尺寸 `size : @geom.Size`、首行基线 `first_baseline : Double`、末行基线 `last_baseline : Double`、行数 `line_count : Int32`、宿主返回的 `shaped_text_id : @geom.ShapedTextId`）。
   - **可注入测量与释放 Trait**：`pub(open) trait TextMeasurer`，包含同步测量方法 `measure(Self, text : String, style : TextStyle, available_width : @style.AvailableSpace, available_height : @style.AvailableSpace) -> TextMeasureResult` 与宿主资源释放通知 `release(Self, @geom.ShapedTextId) -> Unit`。
   - **UTF-16 文本光标/选区/命中查询 Trait**：`pub(open) trait TextLayoutQuery`，所有文本索引严格采用 **UTF-16 代码单元偏移（`Int32`）**，提供 `caret_rect(Self, @geom.ShapedTextId, utf16_offset : Int32) -> @geom.Rect?`、`selection_rects(Self, @geom.ShapedTextId, start_utf16 : Int32, end_utf16 : Int32) -> Array[@geom.Rect]`（支持跨多行拆分为多矩形）与 `hit_test_point(Self, @geom.ShapedTextId, local_point : @geom.Point) -> TextHitResult?`（返回 UTF-16 偏移、前/后缘亲和性与行号），直接支撑桌面端 IME 候选框定位与光标选区渲染。
2. 实现消除多趟布局协商重复跨界测量的约束缓存 `MeasureCache` 与确定性 `ShapedTextId` 退役账本：
   - **多槽位约束命中与宽度包含复用**：为每个文本节点缓存 `MinContent`、`MaxContent` 及有限槽位 `Definite` 测量结果；精确实现 W3C / Yoga 宽度包含复用规则（例如：单行或未折行的 `MaxContent` 测量宽度 `w_max <= w_req` 时直接命中任意 `Definite(w_req)` 查询；先前在 `Definite(w_prev)` 下测得实际宽度 `w_actual <= w_req <= w_prev` 时亦直接命中，无需重复调用 `TextMeasurer::measure`；高度约束与微小浮点容差同样正确处理）。
   - **零早释、零泄漏的 `ShapedTextId` 引用生命周期**：精确追踪某 `ShapedTextId` 是否仍驻留在存活缓存槽位或正被节点当前提交帧（adopted frame）持有；当缓存槽位被淘汰替换、文本或 `TextStyle` 变更失效、或节点整体销毁时，仅将引用计数真正归零的 `ShapedTextId` 推入待退役队列供上层统一排空调用 `measurer.release(id)`，绝不提前释放当前存活帧仍在复用的塑形句柄，亦绝不遗漏任何退役句柄。
3. 实现 100% 纯内存确定性测试测量桩 `VirtualTextMeasurer`（同时实现 `TextMeasurer` 与 `TextLayoutQuery`）：
   - 支持 ASCII 窄字符、CJK 全角宽字符、显式换行符 `\n`、基于 `Definite`/`MinContent`/`MaxContent` 的软折行，以及 **UTF-16 代理对（Surrogate Pairs，如 Emoji 占 2 个 UTF-16 代码单元但作为一个不可拆分的字素簇测量、折行与光标定位，严禁把光标或折行切在高低代理项中间）**。
   - 内置精确诊断计数器：`measure_calls()`、`release_calls()`、`active_shaped_count()` 与非法重复释放/越界释放检测器（重复释放同一已释放 ID 或未知 ID 时可显式断言报错），供本包与下游 `tree`/`flex`/`grid` 单测直接做精确调用计数与零泄漏断言。
边界（并行 worktree 强隔离）：**只允许新建与修改 `src/text/` 及 `docs/layout-text-and-cache/`**；仅依赖 `src/geom` 与 `src/style`，严禁修改仓库内任何其它子包或根文件，确保与并行运行的 Q-03 零合并冲突。
验收约束：`bash scripts/ci.sh` 三后端全绿；测试验证多趟 Flexbox/Grid 典型探测序列（`MaxContent` -> `MinContent` -> `Definite` 多次微调）下 `MeasureCache` 精确命中而不产生冗余 `measure_calls()`、UTF-16 Emoji 代理对跨行选区与命中偏移绝不切裂代理对、多轮文本更新与缓存容量淘汰及最终清理后 `active_shaped_count() == 0` 且零重复释放；完成 PR 合入 `main` 并在干净克隆核验通过。
价值判断：A 类确定性契约；`ShapedTextId` 泄漏/早释/重复释放与 UTF-16 代理对切裂容忍均为 `0`；付费上限 `0 美元`。

### Q-03 正文

目标：
1. 在独立子包 `src/wire/`（包路径 `fluxionlab/layout/wire`，仅依赖 `src/geom`）实现面向 `--target native` 单帧单次跨 C-FFI / JNI 批量提交的无堆指针、自然字节对齐连续小端二进制序列化与反序列化协议（遵循 `docs/l2-architecture-and-seam-contract.md` 第 3.4 节）：
   - **严格 8 字节自然对齐帧布局**：
     - 16 字节固定帧头（`magic : UInt32`、`version : UInt16`、`flags : UInt16`、`remove_count : Int32`、`upsert_count : Int32`，总长 16 字节对齐到 8 字节边界）；
     - 紧随其后连续排列 `remove_count` 条定长 8 字节对齐的 `Remove` 记录（包含 `user_tag : UInt64` 与打包 `LayoutNodeId::to_u64() : UInt64`）；
     - 紧随其后连续排列 `upsert_count` 条定长 8 字节对齐的 `Upsert` 记录（完整无损编码 `user_tag : UInt64`、`LayoutNodeId::to_u64() : UInt64`、`ShapedTextId::to_u64() : UInt64`、元数据标志位如 `has_first_baseline`、以及全部 `Double` IEEE-754 64 位浮点几何字段：`rect` 的 `x, y, width, height`、`content_size` 的 `width, height`、`padding`、`border` 与 `first_baseline`；**每一条记录内的所有 64 位整型与 `Double` 字段相对于缓冲区起始地址的字节偏移量必须严格满足 `offset % 8 == 0`**，便于 Native 宿主 C/C++/Swift/Rust 直接按自然对齐结构体零拷贝映射读取）。
   - **零稳态重分配缓冲编码器与安全解码器**：
     - 提供一次性便捷函数 `encode_patches(Array[@geom.LayoutPatch]) -> Bytes` 以及可跨帧复用底层字节缓冲的 `WireBuffer` / `WireEncoder`（稳态高频帧编码不重复分配大块临时数组），编码时确保输出顺序满足所有 `Remove` 在前、`Upsert` 在后。
     - 提供完备的 `decode_patches(Bytes) -> Array[@geom.LayoutPatch] raise WireError`（或 `BytesView`），对非法 `magic`、不兼容 `version`、字节长度截断或尾随脏字节、负计数/整数乘法溢出、以及损坏的 `NaN` 浮点载荷给出精确的强类型 `WireError` 错误变体，绝不越界 panic 或放行 `NaN` 污染结构。
边界（并行 worktree 强隔离）：**只允许新建与修改 `src/wire/` 及 `docs/layout-binary-wire/`**；仅依赖 `src/geom`，严禁修改仓库内任何其它子包或根文件，确保与并行运行的 Q-02、Q-04 零合并冲突。
验收约束：`bash scripts/ci.sh` 在 `native`、`js`、`wasm-gc` 三后端全绿；白盒与黑盒测试逐字段断言二进制偏移量 `% 8 == 0`、验证千万级像素大坐标（如 `1.0e7 + 0.125`）/ 极小正数 / 满 64 位高低位 `user_tag` / 带代数 `LayoutNodeId` / 有无基线与 `ShapedTextId` 的逐比特无损往返、复用 `WireEncoder` 连续编码 1,000 帧的内存稳定性，以及全部截断/篡改/溢出/注入 `NaN` 字节流的错误拦截；完成 PR 合入 `main` 并在干净克隆核验通过。
价值判断：A 类确定性契约；字节未对齐、精度损失与畸形字节流漏检容忍均为 `0`；付费上限 `0 美元`。

### Q-04 正文

目标：
1. 在 `src/tree/`（包路径 `fluxionlab/layout/tree`，依赖 `fluxionlab/delta`、`src/geom`、`src/style`、`src/text`）构建基于代数句柄 Arena 的无环布局树拓扑与 `@delta` 响应式绑定生命周期内核（遵循 `docs/agent-project-profile.md` 第 2.1、2.4、3.1、3.2 节与 `docs/l2-architecture-and-seam-contract.md` 第 3.1、3.5 节）：
   - **Arena 节点池与无环树拓扑**：通过槽位空闲链表与代数递增管理 `LayoutNodeId`（彻底杜绝父子节点对象双向强引用环）；维护 `user_tag : UInt64`、父子/兄弟双向侵入式索引链表（`create_node`、`remove_node` 递归或子树卸载、`append_child`、`insert_child_at`、`remove_child`、`replace_child`、`set_children`），在挂载子节点时强制执行祖先链无环校验（拒绝自环或祖先成环）并安全拒绝过期代数句柄。
   - **`@delta` 响应式解耦绑定与幂等销毁**：
     - 节点支持自动挂靠活跃 `@delta.Runtime::current_scope`（通过 `rt.on_cleanup`）或显式传入 `@delta.OwnerScope`（传入已销毁 scope 时安全拒绝且零泄漏）。
     - 响应式样式绑定 `bind_style` 与响应式文本绑定 `bind_text` **统一接收可追踪读取闭包**（如 `() -> @style.BoxStyle` 与 `() -> (String, @text.TextStyle)`，兼容 `@delta.Atom`、`@delta.Computed` 及内联派生表达式，支持可选 `scheduler? : &@delta.Scheduler`），值相等时短路不标脏；重复绑定、`remove_node` 手动移除与外层 `OwnerScope::dispose()` 三条路径均幂等释放底层 `@delta.EffectHandle` / `@delta.PatchSubscription`，严禁泄漏或重复扣减计数。
     - 响应式子节点列表绑定 `bind_children(parent_id, rx_list : @delta.RxList[@geom.LayoutNodeId], scheduler?)`：订阅 `rx_list.on_change` 并按 `ListPatch`（`Splice`、`SetAt`、`Reorder`、`Clear`、`ReplaceAll`）以 `O(|Δ|)` 增量同步子节点拓扑（重排与局部插入绝不重建未受影响兄弟节点）。
2. 构建 `RelayoutBoundary` 局部重排工作队列、多槽位 `LayoutCache`、开放递归 `ChildSolver` 分派协议与 `LayoutPatch` 增量提交引擎：
   - **`RelayoutBoundary` 截断与 `dirty_roots` 工作队列**：严格区分自身样式/拓扑变脏与后代变脏；当节点已拥有上一帧有效外框、自身宽高为确定定长、溢出非 `Visible` 且不向父容器贡献基线对齐时形成 `RelayoutBoundary`，后代变脏在此截断并入队 `dirty_roots`（自动去重，且若某祖先亦在脏路径中则自动跳过下层冗余边界避免重复求解），彻底消除自顶向下 `O(N)` 寻脏扫描。
   - **节点级多槽位约束记忆化 `LayoutCache` 与 `ChildSolver` Trait**：定义 `pub(open) trait ChildSolver` 与统计结构 `SolverStats`（记录本帧 `visited_nodes`、`layout_cache_hits`、`text_measure_calls`、`emitted_removes`、`emitted_upserts`），在 `tree` 层集中处理 `Display::None` 零尺寸短路与子树隐藏清理、`LayoutCache` 探测/最终布局槽位命中、叶节点 `TextMeasurer` + `MeasureCache` 调用，并将容器节点（`Flex` / `Grid` / `Block`）分派给 `ChildSolver` 递归求解，从架构上彻底消除未来 `flex` 与 `grid` 之间的循环包依赖。
   - **严格保序的增量 `LayoutPatch` 提交与退役塑形排空**：`compute_incremental`（支持根视口尺寸与可选高分屏 `scale_factor : Double?` 累积边缘像素对齐）仅求解 `dirty_roots`（根视口变化或根节点变脏时从根求解），自动抵消同帧瞬态创建并移除的节点，**严格保证输出数组中所有 `LayoutPatch::Remove` 排在所有 `LayoutPatch::Upsert` 之前**，仅对对齐后 `LayoutFrame` 相比上一提交帧真正发生改变的节点发射 `Upsert`（静态无变更帧发射 `0` 条 Patch），并在帧提交末尾统一将所有退役 `ShapedTextId` 回调 `measurer.release(id)` 排空。
   - **完备诊断接口 `RetainedDiagnostics`**：实时暴露 `active_nodes`、`active_style_bindings`、`active_text_bindings`、`active_children_bindings`、`cached_measure_entries`、`active_shaped_texts` 等计数及 `is_clean() -> Bool`。
边界：**只允许新建与修改 `src/tree/` 及 `docs/layout-arena-tree/`**；不修改 `src/geom/`、`src/style/`、`src/text/` 或根包 `src/`（测试中使用包内轻量 `MockStackSolver` 验证完整树生命周期与 `RelayoutBoundary` `O(|Δ|)` 行为）。
验收约束：`bash scripts/ci.sh` 三后端全绿；单测必须包含：(a) 1,000+ 节点树在 `RelayoutBoundary` 内部修改单个文本/样式 `Atom` 时 `stats.visited_nodes` 严格受限于局部边界子树（`< 20`）且无变更重跑 `visited_nodes == 0`、`patches.length() == 0`；(b) `Computed` 内联闭包 `bind_style` 与 `RxList` 全 5 类 `ListPatch` 拓扑同步正确性；(c) 同帧增删抵消与 `Remove` 先于 `Upsert` 顺序断言；(d) 嵌套 `OwnerScope` 提前手动 `remove_node` 与 `scope.dispose()` 混合路径下 `tree.diagnostics().is_clean()`、`rt.diagnostics().is_clean()` 与 `measurer.active_shaped_count() == 0` 三重归零；完成 PR 合入 `main` 并在干净克隆核验通过。
价值判断：A 类确定性契约；全树 `O(N)` 退化、生命周期泄漏与 `ShapedTextId` 残留容忍均为 `0`；付费上限 `0 美元`。

### Q-05 正文

目标：
1. 在独立子包 `src/flex/`（包路径 `fluxionlab/layout/flex`，依赖 `src/geom`、`src/style`、`src/text`、`src/tree`）基于 `@tree.ChildSolver` 开放分派契约实现完整的 W3C CSS Flexible Box Layout Level 1 约束求解器：
   - **主轴/交叉轴几何抽象与盒模型基础**：完整支持 `Row`、`RowReverse`、`Column`、`ColumnReverse` 四种主轴方向、`BoxSizing`（`BorderBox` 与 `ContentBox`）、`padding` 与 `border`（百分比按 CSS 规范相对包含块宽度解析）、`min_width`/`max_width`/`min_height`/`max_height` 夹紧、`aspect_ratio` 跨轴尺寸推导（确定单轴推导另一轴及固有尺寸保持宽高比）、稳定 `order` 排序，以及 `Display::None` 跳过与 `Position::Absolute` 脱离文档流分离（绝对定位子项不占据 Flex 行空间、不计入 `gap`）。
   - **W3C §9.2–9.4 假想主轴尺寸与单行/多行折行**：支持确定 `flex_basis`（`Px` / `Percent`）与 `Auto` 回退到主轴尺寸或通过 `ChildSolver` 探测子项固有内容/文本尺寸；精确实现 W3C 自动最小尺寸（`Overflow == Visible` 时受内容 `min-content` 尺寸下界保护，可滚动/裁剪容器下允许收缩至 `0`）；支持 `NoWrap`、`Wrap`、`WrapReverse` 多行分拆并精确计入 `column_gap` 与 `row_gap`。
   - **W3C §9.7 弹性伸缩冻结循环（Resolving Flexible Lengths）**：严格按规范迭代冻结违反 `min`/`max` 约束的项并重分配剩余正/负自由空间（`flex_grow` 按增长因子比例分配，`flex_shrink` 按 `flex_shrink * flex_base_size` 加权缩放比例收缩，处理总因子 `< 1.0` 的未满比例分配语义）。
   - **主轴/交叉轴对齐、首行基线与 `margin: auto`**：实现主轴 `margin: auto` 优先吸收正自由空间及 `JustifyContent`（`FlexStart`、`FlexEnd`、`Center`、`SpaceBetween`、`SpaceAround`、`SpaceEvenly`，正确处理 `Reverse` 起点）；实现交叉轴子项尺寸确定、`AlignItems` / `AlignSelf`（`Stretch`、`FlexStart`、`FlexEnd`、`Center`、**`Baseline` 首行基线对齐**——聚合行内基线项最大上行距并向上传播容器自身的首行基线）以及多行 `AlignContent`（`Stretch`、`FlexStart`、`FlexEnd`、`Center`、`SpaceBetween`、`SpaceAround`、`SpaceEvenly`）。
   - **绝对定位子项与溢出 `content_size` 求解**：基于容器 padding box 解析 `Position::Absolute` 子项的 `inset`（`left`/`right`/`top`/`bottom` 对边拉伸、单边锚定、缺省静态位置对齐回退、`aspect_ratio` 与 `margin: auto` 居中），并精确计算容器未裁剪子内容撑开的 `content_size`（供下游滚动容器与虚拟列表使用）。
边界（并行 worktree 强隔离）：**只允许新建与修改 `src/flex/` 及 `docs/layout-flex-solver/`**；严禁修改 `src/geom/`、`src/style/`、`src/text/`、`src/tree/` 或根包 `src/`，确保与并行运行的 Q-06（`src/grid/`）合并时零冲突。
验收约束：`bash scripts/ci.sh` 在 `native`、`js`、`wasm-gc` 三后端全绿；建立对齐 W3C Flexbox / Taffy / Yoga 标准语义的全维度几何测试矩阵（覆盖 4 种方向 × 3 种折行 × 6 种 `JustifyContent` × 5 种 `AlignItems` × 7 种 `AlignContent`、加权 `flex_shrink` 触碰 `min/max` 冻结重分配、`margin: auto` 居中/推挤、嵌套文本在 Flex 收缩下自动折行撑高交叉轴且命中 `MeasureCache`、嵌套首行基线传播、`inset` 绝对定位拉伸与溢出 `content_size` 断言）；完成 PR 合入 `main` 并在干净克隆核验通过。
价值判断：A 类确定性契约；W3C 核心几何用例偏差与多趟重复测量泄漏容忍均为 `0`；付费上限 `0 美元`。

### Q-06 正文

目标：
1. 在独立子包 `src/grid/`（包路径 `fluxionlab/layout/grid`，依赖 `src/geom`、`src/style`、`src/text`、`src/tree`）基于 `@tree.ChildSolver` 开放分派契约实现核心 W3C CSS Grid Layout Level 1 轨道与自动放置求解器：
   - **显式与隐式网格拓扑构建**：解析显式行列轨道模板（`Px`、`Percent`、`Fr`、`Auto`、`MinContent`、`MaxContent`、`MinMax(min, max)` 及重复轨道描述）；当子项放置越过显式网格边界时，支持正负方向的隐式网格轨道自动扩展与坐标原点平移归一化。
   - **W3C §8 网格项放置与占用矩阵（Grid Item Placement）**：完整支持 1-based 正向网格线与反向负索引网格线（`GridLine::Index`）、跨度 `GridLine::Span(n)` 及 `Auto` 自动放置；实现基于二维占用矩阵的 `GridAutoFlow` 四种模式（`Row`、`Column` 稀疏游标推进，以及 `RowDense`、`ColumnDense` 稠密回填放置），同时正确支持 `order` 排序与 `Display::None` 过滤。
   - **W3C §11 网格轨道尺寸求解算法（Track Sizing Algorithm）**：
     - 初始化各轨道的 `base_size` 与 `growth_limit`（容器尺寸未定时百分比轨道按规范回退为 `auto` 行为，容器尺寸确定后重新解析百分比）；
     - 固有尺寸轨道解析（Intrinsic Track Sizing）：先通过 `ChildSolver` 测量并解析 `span == 1` 子项对 `MinContent`、`MaxContent`、`Auto` 轨道的最小尺寸与最大内容贡献，再按跨度 `span = 2, 3, ...` 升序将跨多轨子项的额外空间增量公平分摊至受影响固有轨道且不突破既有有限 `growth_limit`；
     - 轨道最大化（Maximize Tracks）、`AlignContent`/`JustifyContent` 轨道分布与 `Auto` 轨道拉伸，以及 **W3C §11.7 `Fr` 弹性轨道求解**（迭代计算单位 `1fr` 尺寸，冻结 `1fr * flex_factor < base_size` 的轨道并重算剩余自由空间，同时在固有尺寸探测模式下按最大 `fr` 比例反推网格固有宽高），全程精确计入 `column_gap` 与 `row_gap`。
   - **网格区域内子项对齐、绝对定位与溢出尺寸**：在每个子项所属的合并网格区域（Grid Area）内支持 `Stretch`、`FlexStart`/`FlexEnd`/`Center`/`Baseline` 对齐、`margin: auto`、`aspect_ratio` 与 `min`/`max` 夹紧；支持 `Position::Absolute` 子项按起止网格线锚定网格区域（`Auto` 线锚定容器 padding box 边界）加 `inset` 求解；向上导出网格容器首行基线与完整 `content_size` 溢出总尺寸。
边界（并行 worktree 强隔离）：**只允许新建与修改 `src/grid/` 及 `docs/layout-grid-solver/`**；严禁修改 `src/geom/`、`src/style/`、`src/text/`、`src/tree/`、`src/flex/` 或根包 `src/`，确保与并行运行的 Q-05（`src/flex/`）合并时零冲突。
验收约束：`bash scripts/ci.sh` 在 `native`、`js`、`wasm-gc` 三后端全绿；建立对齐 W3C CSS Grid / Taffy 核心语义的几何测试矩阵（覆盖定长/百分比/`fr`/`minmax`/`auto`/`min-content`/`max-content` 混合轨道、跨 2~4 轨子项固有尺寸分摊、正负网格线定位、`Row`/`Column`/`RowDense`/`ColumnDense` 自动放置回填、行列 `gap`、嵌套文本折行撑高网格行、网格区域绝对定位及不定宽容器下的 Grid 固有尺寸反推）；完成 PR 合入 `main` 并在干净克隆核验通过。
价值判断：A 类确定性契约；轨道尺寸失真、无限膨胀与跨子包修改容忍均为 `0`；付费上限 `0 美元`。

### Q-07 正文

目标：
1. 在根包 `src/`（`fluxionlab/layout`）组装统一布局引擎 `LayoutEngine` 与人体工学顶层门面（Facade），打通任意深度 `Flex <-> Grid <-> Text` 无环嵌套互操作：
   - 实现统一的 `@tree.ChildSolver` 分派器，将 `Display::Flex` 路由至 `@flex`、`Display::Grid` 路由至 `@grid`、`Display::Block` / 文本叶节点统一接入盒模型与 `@text` 测量缓存，使任意层级的 `Flex` 容器内嵌 `Grid`、`Grid` 单元格内嵌多行折行 `Flex` 与文本节点时，均能跨层协商 `MinContent`/`MaxContent` 固有尺寸、传递首行基线并复用 `LayoutCache` 与 `MeasureCache`。
   - 在 `src/` 聚合重导出 `geom`、`style`、`text`、`tree`、`flex`、`grid`、`wire` 的核心公开类型、Trait、样式构建器、增量求解入口、UTF-16 文本几何查询转发接口、扁平二进制编解码入口及 `RetainedDiagnostics`，使下游 L3 Desktop、Mobile `basis` 与 `locus` 仅需导入 `fluxionlab/layout`（`@layout`）即可使用完整能力；更新 `README.mbt.md` 为覆盖响应式绑定、Flex/Grid 嵌套排版、增量 Patch 与二进制编码的可执行文档示例（纳入 `moon test` doctest）。
2. 建立全栈跨仓接缝不变量回归与大规模增量复杂度 / Perceus 零泄漏压力门禁（在 `src/` 新增综合黑盒测试套件）：
   - **`Flex <-> Grid` 深度交替嵌套与一次塑形复用门禁**：构建不少于 4 层交替嵌套（例如外层响应式 `Grid` 工作台骨架 -> 侧边栏虚拟滚动视口 `RelayoutBoundary` + 主区自适应 `FlexWrap` 卡片流 -> 卡片内 `Grid` 表单与 `Baseline` 对齐工具栏 -> 含 CJK 与 Emoji UTF-16 代理对的多行文本叶节点），验证几何坐标精确性、多趟协商期间同一 `(text, constraint)` 零重复塑形、`LayoutFrame.shaped_text_id` 透传后直接驱动 `TextLayoutQuery` 光标/选区/点击命中查询，以及动态改字/卸载子树后旧 `ShapedTextId` 100% 退役释放。
   - **高分屏无裂缝像素网格闭合门禁**：在 `1.25x`、`1.5x`、`2.0x`、`3.0x` 缩放因子下对含 `1fr 2fr 1fr` Grid 与三等分 `flex_grow: 1` Flex 嵌套布局执行端到端像素对齐求解，断言所有紧邻兄弟节点与父容器内边缘物理像素完全闭合（零 `1px` 缝隙或溢出）。
   - **严格 `O(|Δ_layout|)` 增量复杂度与扁平二进制端到端门禁**：构建不少于 5,000 个节点的层级 UI 树（含多个固定视口 `RelayoutBoundary` 面板，绑定 `@delta` `Atom`、`Computed` 读取闭包与 `RxList` 子列表），断言：(a) 静态帧重跑 `visited_nodes == 0` 且输出 `0` 条 Patch；(b) 修改某个 20 节点 `RelayoutBoundary` 内部的单个叶节点文本或尺寸 `Atom` 时，本帧 `visited_nodes` 严格受限于该局部边界子树（`< 50`，与全树 5,000+ 规模无关），且产出的增量 `LayoutPatch` 经 `@wire.encode_patches` 与 `@wire.decode_patches` 往返完全等价；(c) `RxList` 执行 `splice` / `reorder` 仅局部更新对应容器并保持 `Remove` 严格排在 `Upsert` 之前。
   - **Perceus 与 `@delta` 双重零泄漏压力门禁**：循环执行不少于 2,000 轮动态 `@delta.OwnerScope` 创建、响应式样式/文本闭包高频翻转、`Display` 在 `Flex`/`Grid`/`None` 间动态切换、`RxList` 随机增删重排以及手动 `remove_node` / 外层 `OwnerScope::dispose()`，在 `native`、`js`、`wasm-gc` 三后端（含 `--release` 模式）下同时断言 `engine.diagnostics().is_clean()`、`rt.diagnostics().is_clean()` 与 `measurer.active_shaped_count() == 0`。
边界：允许修改根包 `src/`、`README.mbt.md`，并在确有必要时对下层子包公开可见性做最小无破坏补充；严禁修改 `.deps/delta` 或引入非纯 MoonBit 外部 FFI。
验收约束：`bash scripts/ci.sh` 以及 `moon test --target native --release`、`moon test --target js --release`、`moon test --target wasm-gc --release` 全部零警告 100% 通过，`src/pkg.generated.mbti` 顶层公开接口正交清晰、无内部槽位裸指针或未封装辅助结构泄漏；完成 PR 合入 `main` 并在干净克隆核验通过。
价值判断：A 类确定性契约；增量退化、像素裂缝、编译警告与双重 `RetainedDiagnostics` 残留容忍均为 `0`；付费上限 `0 美元`。
