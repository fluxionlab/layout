# 任务

status: 进行中

会话后端：Antigravity（独立顶层会话；编排任务内部子角色使用 Antigravity 原生 `invoke_subagent` 隔离执行）
会话启动：`/Users/draco/Work/fluxionlab/layout/main/prompt/skill/new-antigravity-session.md`（派发多行模板时必须经 `--stdin <<'PROMPT_EOF'` 传入 `bash /Users/draco/Work/fluxionlab/layout/main/prompt/skill/new_antigravity_session.sh -w <执行目录> --model gemini-4-neon-high --stdin <<'PROMPT_EOF'`，严禁将含反引号的多行模板置于双引号参数内）
会话启动参数：`-w /Users/draco/Work/fluxionlab/layout/main --model gemini-4-neon-high`
主仓库根：`/Users/draco/Work/fluxionlab/layout/main`（检出主分支 `main`，远端 `origin`）
hub：`/Users/draco/Work/fluxionlab/layout`（隔离 worktree 建在 `<hub>/<任务名>`）
并发上限：1（同时处于`修复中`的行数上限）
模型放置（编排项）：主 agent Gemini 4 Neon / High；独立评审 Gemini 4 Neon / High；工作者 Gemini 4 Neon / High；验收者 Gemini 4 Neon / High

你的任务是：作为**队列调度者**检查一次本文「队列」表，严格按下方「分支」完成状态更新与新 session 派发；处理完立即结束，不向用户提问，不等待下游任务完成。

职责红线：你只做按第 0 步拉取与同步本文改动、按「建立 worktree」与「收尾 worktree」执行 git 命令、按模板启动新 session。**严禁**自己调用任务生成 skill、自己当主 agent、自己建立并行监督或执行汇合、自己执行 Task 1、自己修复业务代码、修改来源文档或改写队列项的范围与正文。

## 分支

0. 在主仓库根执行 `git pull --ff-only`，然后读本文开头 `status` 与「队列」表。本文的每次改动在标记后立即同步。下文的「同步」指：在主仓库根提交本文的改动并 `git push origin main`；推送被拒绝时 `git pull --ff-only`，从第 0 步重新执行一次。

1. 如果本文开头 `status` 为 `已解除` 或 `已完成`：直接结束，不启动新 session。

2. 对每一个 `修复中` 的任务，按该行 `类型` 检查进度：`编排` 项与 `循环` 项读 `<执行目录>/docs/${任务名}/${任务名}.md`（按 2.1–2.3）；`并列` 项读主仓库根下的 `prompt/${任务名}.md`（按 2.4–2.6）。`执行目录` 由该行 `隔离` 列决定：`main` 为主仓库根，`worktree` 为 `/Users/draco/Work/fluxionlab/layout/${任务名}`。

   2.1. 如果 status 为 `已完成`：`隔离`=`worktree` 时先按「收尾 worktree」执行；收尾成立后（或 `隔离`=`main`）将该行状态改为 `已修复`，同步。收尾不成立时该行保持 `修复中`，在结束前报告。

   2.2. 如果 status 为 `停止尝试`、`不可实现` 或 `协议失败`：将该行状态改为 `已终止`，同步。worktree 与分支保留给用户，本文不处理。

   2.3. 如果没有该文件，或 status 为 `立项中` 或 `实现中`：该行不动。

   2.4. 如果 status 为 `已完成`：将该行状态改为 `已修复`，同步。

   2.5. 如果 status 为 `部分完成` 或 `已解除`：将该行状态改为 `已终止`，同步。汇合残留的 worktree 与分支保留给用户，本文不处理。

   2.6. 如果没有该文件，或 status 为 `进行中` 或 `汇合中`：该行不动。

3. 当 `修复中` 的行数少于 `并发上限` 时，循环派发可运行的任务，直到 `修复中` 行数达到 `并发上限` 或没有可派发的行：

   3.1. **选行**：按优先级（`P0` → `P1` → `P2`，优先级相同取表中更靠前的一行）选取第一行满足以下全部条件的任务：
        - `状态` 为 `未修复`；
        - `依赖` 为 `无`，或所列每个 `id` 的状态都为 `已修复`（`依赖` 中含 `已终止` 任务的行不可派发，留到第 5 步报告）；
        - 若该行 `隔离`=`main`，当前没有其它 `隔离`=`main` 的 `修复中` 行。

   3.2. **占槽与建环境**：先把该行状态改为 `修复中` 并同步；若该行 `隔离`=`worktree`，按「建立 worktree」执行。

   3.3. **渲染与启动**：按该行 `类型` 选用对应派发模板（`编排` / `循环` / `并列`），把模板中的 `${任务名}` 换成该行任务名、`${范围}` 换成该行范围原文、`${执行目录}` 换成该行执行目录；仅 `隔离`=`worktree` 的 `编排` 项保留「编排派发模板」第 6 条，其它情况删去第 6 条。用「会话启动」中的方法启动新 session，启动参数取「会话启动参数」并把其中的 `-w` 目录改为 `${执行目录}`，prompt 为填好的模板。

4. 如果完成第 2、3 步后，表中已经没有 `未修复` 也没有 `修复中` 的行：将本文开头 `status` 改为 `已完成`，同步。

5. 结束前报告：本轮改动的行、启动的 session、因依赖未满足（含依赖 `已终止`）或收尾不成立而未处理的行。本轮没有任何改动时只报告一句。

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

不成立时不执行任何删除，该行保持 `修复中`。

## 编排派发模板

```
生成主从编排任务并执行：
使用全局 skill orchestrated-task（阅读 `/Users/draco/.agents/skills/orchestrated-task/SKILL.md`）生成任务文件，然后在本 session 里作为主 agent 执行它。需求：${范围}（含队列文档中的「各项共同约定」），以其中描述的事项为任务需求。

注意：
1. 一定使用 ${任务名} 作为任务 slug（任务文件 docs/${任务名}/${任务名}-task.md）。范围中的「本文」指队列文档 `/Users/draco/Work/fluxionlab/layout/main/docs/layout-v2/layout-v2.md`（请从该绝对路径或当次检出的 `docs/layout-v2/layout-v2.md` 读取「各项共同约定」及对应的 Q-xx 正文）。
2. 模型放置：主 agent Gemini 4 Neon / High；独立评审 Gemini 4 Neon / High；工作者 Gemini 4 Neon / High；验收者 Gemini 4 Neon / High。在 Antigravity 内派发子角色时使用 `invoke_subagent`（`TypeName: "self"`, `Model: "inherit"`，brief 中写明本任务执行目录 `${执行目录}` 以便子角色每次 `run_command` 先 `cd "${执行目录}"`），并用 `send_message` 实现同一步续用与双工问答。
3. 本任务属于队列 `/Users/draco/Work/fluxionlab/layout/main/docs/layout-v2/layout-v2.md`。生成任务文件时，在「任务」一节的「任务特定说明」里写入下面这段接力条款（原文），并在 retro.md 的运行标题之后重复一次：「本任务属于队列 `/Users/draco/Work/fluxionlab/layout/main/docs/layout-v2/layout-v2.md`。主 agent 在任何终止出口（状态头 status 为 已完成、停止尝试、不可实现 或 协议失败）写入终态总结并向用户报告之后、启动接力会话之前，必须先把 `docs/${任务名}/` 的终态记录提交落盘（执行 `git add -A docs/${任务名} && (git diff --cached --quiet || git commit -m "docs(${任务名}): record terminal status")` 并确认 `git status --porcelain` 为空；若本任务直接在 `main` 分支执行，紧接着执行 `git pull --rebase origin main && git push origin main` 将该纯文档终态记录推送至远端，无需重跑 CI；若本任务在隔离 worktree 执行，仅当终态 status 为 `已完成` 时按第 6 条将终态记录合入并推送 `main`，当终态 status 为 `停止尝试`、`不可实现` 或 `协议失败` 时只执行 `git push -u origin ${任务名}` 保留分支与 worktree 现场，严禁将未验收通过的分支推送至 `main`）。完成上述终态记录同步后，使用 `/Users/draco/Work/fluxionlab/layout/main/prompt/skill/new-antigravity-session.md` 中的方法启动一个新的 chat（执行 `bash /Users/draco/Work/fluxionlab/layout/main/prompt/skill/new_antigravity_session.sh -w /Users/draco/Work/fluxionlab/layout/main --model gemini-4-neon-high 'Please execute /Users/draco/Work/fluxionlab/layout/main/docs/layout-v2/layout-v2.md'`），只要启动并确认输出 conversationId 就可以结束，不要自己执行队列文档。主会话中断后恢复的主 agent 到终态时同样执行本条。」
4. 生成后不要停下等待用户：立即按任务文件「主 agent」段的「首次进入」开始立项，并全程作为主 agent 运行到终态，终态后按第 3 条接力。若 docs/${任务名}/${任务名}-task.md 已经存在（上一个主会话中断），不要重新生成，按「主会话中断后的恢复」继续。
5. 生成阶段无法完成（准入分类或价值判断写不出、前置资源不满足等需要用户决定的情况）时不要向用户提问：把原因写进 docs/${任务名}/retro.md（目录不存在则创建；不要写任务文件和方案文档），到主仓库根的队列文档 `/Users/draco/Work/fluxionlab/layout/main/docs/layout-v2/layout-v2.md`「队列」表中把任务名为 ${任务名} 的一行状态改为`已终止`并按队列文档第 0 步同步改动，然后用第 3 条的方法启动 `Please execute /Users/draco/Work/fluxionlab/layout/main/docs/layout-v2/layout-v2.md`，启动即结束。重新派发时沿用同一 slug 与目录（只留下 retro.md、没有任务文件的目录不算已有任务），不改用 -v2 等新 slug。
6. 本任务在隔离 worktree `${执行目录}`（分支 `${任务名}`，从 `main` 切出）上执行，不直接改动 `main`：检查点提交推送到 `origin ${任务名}`。生成任务文件时把本条写进「任务特定说明」，并把「合入 main」作为最后一个里程碑的完成条件：工作者把最新 `origin/main` 合并进分支（`git fetch origin && git merge --no-edit origin/main`，不用 rebase），`bash scripts/ci.sh` 通过后先 `git push -u origin ${任务名}`，创建 PR（`gh pr create --base main --head ${任务名} --fill`），轮询确认检查已注册（`until [ "$(gh pr checks ${任务名} --json name --jq 'length' 2>/dev/null || echo 0)" -gt 0 ]; do sleep 3; done`）后执行 `gh pr checks ${任务名} --watch` 全绿后 `gh pr merge ${任务名} --merge`（不要传 `--delete-branch`）；验收者在 `origin/main` 的干净克隆上（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh`）核验该里程碑。终态之后、接力之前，主 agent 先执行 `git add -A docs/${任务名} && (git diff --cached --quiet || git commit -m "docs(${任务名}): record terminal status")` 并确认工作区 `git status --porcelain` 为空；仅当终态 status 为 `已完成` 时执行 `git fetch origin && git merge --no-edit origin/main && git push origin HEAD:main`；非 `已完成` 终态只执行 `git push -u origin ${任务名}`，严禁推送 `main`。`.deps/delta` 为只读上游符号链接，严禁修改其内任何文件或无路径裸跑 `moon info`（统一运行 `bash scripts/update-mbti.sh`）。队列文档本身只在主仓库根改动，不在本 worktree 改动。
```

## 循环派发模板

```
生成循环任务：
${范围}，深度求证其中指出的所有问题，如果问题存在就进行修复。

注意：
1. 一定使用 ${任务名} 作为任务名.
2. 启动新 session 的部分使用 `/Users/draco/Work/fluxionlab/layout/main/prompt/skill/new-antigravity-session.md` 的版本.
3. 如果正常生成任务，完成后应该直接启动新 session 执行 Task 1.
4. 本循环任务属于队列 `/Users/draco/Work/fluxionlab/layout/main/docs/layout-v2/layout-v2.md`。生成任务文件时必须把该路径写入任务文件头部 `queue:` 字段，并把所有终止出口写成启动 `Please execute /Users/draco/Work/fluxionlab/layout/main/docs/layout-v2/layout-v2.md`。
```

## 并列派发模板

```
建立并行监督（队列内嵌模式）：
使用全局 skill parallel-supervisor 的队列内嵌模式建立并行监督。${范围}，按该正文小节中的子项表建立，不要重新拆分、不要合并子项，也不要重新判定改动面。

注意：
1. 一定使用 ${任务名} 作为监督名，并列文档为 prompt/${任务名}.md。范围中的「本文」指队列文档 `/Users/draco/Work/fluxionlab/layout/main/docs/layout-v2/layout-v2.md`。
2. 本批次属于队列 `/Users/draco/Work/fluxionlab/layout/main/docs/layout-v2/layout-v2.md`：建立时必须把 `queue: /Users/draco/Work/fluxionlab/layout/main/docs/layout-v2/layout-v2.md` 写入并列文档头部，汇合终止句写成启动 `Please execute /Users/draco/Work/fluxionlab/layout/main/docs/layout-v2/layout-v2.md`。
3. 全部扇出即完成，不要等待，不要自己执行 Task 1，也不要自己执行「分支」或「汇合」一节。
```

## 队列

来源：依据 [`docs/agent-project-profile.md`](../agent-project-profile.md)、[`docs/l2-architecture-and-seam-contract.md`](../l2-architecture-and-seam-contract.md) 与六仓完工后跨层穿透审计结论，补齐 `fluxionlab/layout` 的 `README.mbt.md` 文档测试真执行门禁、正式固化跨 L2/L3 的 31 位正整数文本池句柄契约辅助接口，并统一锁定远端 CI 编译器版本、上游 `@delta` SHA 与本地 `.deps` 陈旧软链自愈逻辑。

| id | 优先级 | 状态 | 类型 | 任务名 | 依赖 | 隔离 | 范围 |
|---|---|---|---|---|---|---|---|
| Q-01 | P0 | 修复中 | 编排 | layout-seam-and-ci-hardening | 无 | worktree | 阅读本文 Q-01 正文 |

### 各项共同约定

- **环境与门禁**：
  - 执行命令前确保 `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH"`。
  - `.deps/delta` 严格只读，严禁修改本仓外任何文件；更新接口统一运行 `bash scripts/update-mbti.sh`。
  - 每步检查点与每个里程碑均须通过 `bash scripts/ci.sh`（`native`、`js`、`wasm-gc` 三后端 `--deny-warn` 全绿）。
- **准入分类与价值判断（无人值守必填项）**：
  - **准入分类**：**A 类**（完全由三后端单测、`README.mbt.md` 文档测试、接口 `.mbti` 零漂移检查与双平台 GitHub Actions CI 客观判定）。
  - **残余容忍**：`0`（`README.mbt.md` 文档测试被编译器静默跳过、破坏既有公开符号向后兼容性、CI 未锁定工具链/依赖版本或编译警告容忍度均为 `0`）。
  - **抽样策略**：三后端 100% 全量执行。
  - **付费验证上限**：`0 美元`。
  - **范围判定与降级分支**：保持既有全部公开符号与 8 字节 wire 编码二进制格式 100% 向后兼容（下游 `prism` 与 `basis` 无需改码即可直接编译通过）；无降级分支。

### Q-01 正文

**目标**：
1. **恢复并强制固化 `README.mbt.md` 文档测试执行（修复 `[Seam-P1-5]`）**：
   - 在 `source = "src"` 结构下建立并提交 `src/README.mbt.md -> ../README.mbt.md` 符号链接（或与其它 FluxionLab 仓库一致的受控同步机制），并在 `scripts/ci.sh` 中新增显式闭环校验（确认 `src/README.mbt.md` 存在且与根 `README.mbt.md` 内容完全一致，且 `moon test` 真实编译执行了其中的 `test` 块）；若 `README.mbt.md` 存在任何与当前公开 API 漂移的代码片段，同步修正使其在 `native`、`js`、`wasm-gc` 三后端 `--deny-warn` 下 100% 编译并测试通过。
2. **固化跨层 `ShapedTextId` 31 位正整数池索引契约辅助 API（对齐 `[Seam-P1-8]`）**：
   - 保持既有 `ShapedTextId::from_u64(UInt64)`、`to_u64(Self) -> UInt64` 及 `@layout` 8 字节 wire 字段 100% 向后兼容，绝不破坏现有下游调用方。
   - 在 `src/geom/ids.mbt` 及顶层门面 `src/` 新增无损 31 位正整数池索引契约辅助方法：`ShapedTextId::from_pool_index(Int) -> ShapedTextId`（`<= 0` 返回 `ShapedTextId::none()`，`1..=2147483647` 构造对应句柄）、`ShapedTextId::to_pool_index(Self) -> Int?`（仅当 `1UL <= raw <= 2147483647UL` 时返回 `Some(raw.to_int())`，`0UL` 或超出 `2147483647UL` 返回 `None`）与 `ShapedTextId::is_locus_compatible(Self) -> Bool`（`raw == 0UL || raw <= 2147483647UL`）；在 `src/geom/ids.mbt` 与 `docs/l2-architecture-and-seam-contract.md` 明确写清跨 `@layout -> @locus` 共享句柄须位于 `1..=2147483647` 正 31 位池索引域的契约规范，并补齐边界单测（`0`、`1`、`2147483647`、`2147483648UL`、`UInt64::MAX`、负数输入）。
3. **CI 版本锁定与 `scripts/ensure-deps.sh` 陈旧软链自愈（修复 `[Seam-P1-4]`）**：
   - 将 `.github/workflows/ci.yml` 中 `fluxionlab/delta` 的 `ref` 固定为 `'7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e'`（配置 checkout token 优先读取仓库密钥 `FLUXIONLAB_READ_TOKEN` 并回退至 `github.token`，写法对齐 `/Users/draco/Work/fluxionlab/headless/main/.github/workflows/ci.yml`），并将 MoonBit 安装步骤固定为 `MOONBIT_INSTALL_VERSION: '1.0.0-rc2+ca74ebe6d'`。
   - 升级 `scripts/ensure-deps.sh`：当 `$TARGET_ROOT/.deps/$name` 是符号链接（`-L`）且其 `readlink` 目标路径匹配 `*/_build/*` 时，不提前早退，而是自动重新解析并重链到同级工作区检出目录（当 `.deps/$name` 为 CI `actions/checkout` 检出的真实目录而非符号链接时保持原样不动）。

**边界**：修改 `src/README.mbt.md`、`README.mbt.md`、`src/geom/ids.mbt`、`src/` 门面重导出（及对应 `.mbti` 与测试）、`docs/l2-architecture-and-seam-contract.md`、`scripts/ci.sh`、`scripts/ensure-deps.sh`、`.github/workflows/ci.yml` 及 `docs/layout-seam-and-ci-hardening/`。
**验收约束**：`bash scripts/ci.sh` 三后端零警告全绿（可从测试输出核实 `README.mbt.md` doctest 已真实运行）；新增 `ensure-deps.sh` 自愈校验与 `ShapedTextId` 31 位池索引边界测试通过；通过 `PR+CI`（`ubuntu-latest` + `macos-latest` 全绿）合入 `main`。
**价值判断**：遵循「各项共同约定」。
