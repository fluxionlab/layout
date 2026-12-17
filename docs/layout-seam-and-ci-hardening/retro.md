# 运行记录：layout-seam-and-ci-hardening

`generated-by: orchestrated-task | template-sha256: e585c1c01309 | generated-at: 2026-12-17`

本任务属于队列 `/Users/draco/Work/fluxionlab/layout/main/docs/layout-v2/layout-v2.md`。主 agent 在任何终止出口（状态头 status 为 已完成、停止尝试、不可实现 或 协议失败）写入终态总结并向用户报告之后、启动接力会话之前，必须先把 `docs/layout-seam-and-ci-hardening/` 的终态记录提交落盘（执行 `git add -A docs/layout-seam-and-ci-hardening && (git diff --cached --quiet || git commit -m "docs(layout-seam-and-ci-hardening): record terminal status")` 并确认 `git status --porcelain` 为空；若本任务直接在 `main` 分支执行，紧接着执行 `git pull --rebase origin main && git push origin main` 将该纯文档终态记录推送至远端，无需重跑 CI；若本任务在隔离 worktree 执行，仅当终态 status 为 `已完成` 时按第 6 条将终态记录合入并推送 `main`，当终态 status 为 `停止尝试`、`不可实现` 或 `协议失败` 时只执行 `git push -u origin layout-seam-and-ci-hardening` 保留分支与 worktree 现场，严禁将未验收通过的分支推送至 `main`）。完成上述终态记录同步后，使用 `/Users/draco/Work/fluxionlab/layout/main/prompt/skill/new-antigravity-session.md` 中的方法启动一个新的 chat（执行 `bash /Users/draco/Work/fluxionlab/layout/main/prompt/skill/new_antigravity_session.sh -w /Users/draco/Work/fluxionlab/layout/main --model gemini-4-neon-high 'Please execute /Users/draco/Work/fluxionlab/layout/main/docs/layout-v2/layout-v2.md'`），只要启动并确认输出 conversationId 就可以结束，不要自己执行队列文档。主会话中断后恢复的主 agent 到终态时同样执行本条。

## d0 · 主 agent（立项）
- **模型与强度**：Gemini 4 Neon / High（Antigravity 主会话）
- **结论**：完成任务文件生成（`docs/layout-seam-and-ci-hardening/layout-seam-and-ci-hardening-task.md`）与首次立项设计（`docs/layout-seam-and-ci-hardening/layout-seam-and-ci-hardening.md`），用 `d0` 最小实验退休风险 `R-01`、`R-02` 并记录基线实测。
- **上一轮预期核对**：无（首轮）。
- **本轮预期与预计投入**：预期独立评审核验 4 个评审条件并给出明确结论（通过或列出具体阻塞项）；预计独立评审投入 1 次调用、约 2–3 分钟。
- **方法偏离**：无。
- **证据位置**：`docs/layout-seam-and-ci-hardening/evidence/d0/baseline-ci.log`、`docs/layout-seam-and-ci-hardening/evidence/d0/experiments.log`、`docs/layout-seam-and-ci-hardening/evidence/d0/experiments-part2.log`、`docs/layout-seam-and-ci-hardening/evidence/d0/experiments-part3.log`。
- **用量**：无（执行环境未报告）
- **活动墙钟**：约 4 分钟
- **下一步**：派发独立评审执行「首次立项的评审」。


## d0 · 独立评审（首次立项的评审）
- **模型与强度**：Gemini 4 Neon / High（独立评审子 agent）
- **结论**：`通过`（4 个评审条件全部满足，无阻塞问题；账本记录 4 条非阻塞注意事项 `N-01..N-04`）。
- **上一轮预期核对**：
  - 「预期独立评审核验 4 个评审条件并给出明确结论（通过或列出具体阻塞项）」：命中（证据：`docs/layout-seam-and-ci-hardening/layout-seam-and-ci-hardening-review.md`）。
  - 「预计独立评审投入 1 次调用、约 2–3 分钟」：命中（1 次调用，墙钟约 3 分钟）。
- **本轮预期与预计投入**：
  - 预期 `M-01/S-01` 一次性完成 `REQ-01..REQ-05` 改动并通过 `bash scripts/ci.sh`（含三后端 `README.mbt.md` 真执行与 `ensure-deps.sh` 4 场景自测）、两次 `C-01` 负向对照及范围/`.mbti` 兼容性核对，推送检查点并将 `M-01` 标为 `待审`（详见 `docs/layout-seam-and-ci-hardening/layout-seam-and-ci-hardening-acceptance.md`「下一步要达成的结果」）；
  - 预计投入：工作者 1 步（约 `3–5 min`），验收者 1 圈（约 `1–2 min`）。
- **方法偏离**：无。
- **证据位置**：`docs/layout-seam-and-ci-hardening/layout-seam-and-ci-hardening-review.md`、`docs/layout-seam-and-ci-hardening/layout-seam-and-ci-hardening-acceptance.md`、`docs/layout-seam-and-ci-hardening/layout-seam-and-ci-hardening.md` 状态头。
- **用量**：无（执行环境未报告）
- **活动墙钟**：约 3 分钟
- **下一步**：`M-01/S-01`（由主 agent 派发工作者执行）。


## cycle-1 · 主 agent（派发工作者 `M-01/S-01`）
- **模型与强度**：Gemini 4 Neon / High（主 agent -> 工作者 `Gemini 4 Neon / High`）
- **结论**：核对状态头（`status: 实现中`、`next-step: M-01/S-01`）与验收记录一致，派发工作者执行 `M-01/S-01`。
- **用量**：无
- **活动墙钟**：< 1 分钟
- **下一步**：等待工作者完成 `M-01/S-01` 并返回「工作者提案」。


## cycle-1 · 工作者（`M-01/S-01`）
- **模型与强度**：Gemini 4 Neon / High（工作者子 agent）
- **结论**：完成 `REQ-01..REQ-05` 全部加固实现、自查与负向对照，提交检查点 `83c6b406fdfae0c5d2f05fbb0d420453085e0d5e` 并推送 `origin/layout-seam-and-ci-hardening`，将 `M-01` 标为 `待审`。
- **上一轮预期核对**：
  - 预期 1（`bash scripts/ci.sh` 三后端全绿含 `README.mbt.md` 真执行与 `ensure-deps.sh` 4 场景自测）：本步自测命中（待验收者独立判定；证据：`docs/layout-seam-and-ci-hardening/evidence/cycle-1/ci.log`）。
  - 预期 2（临时克隆两次 `C-01` 负向对照均非零退出）：本步自测命中且扩展验证了普通文件替代软链与 `--deny-warn` 警告拦截（待验收者独立判定；证据：`docs/layout-seam-and-ci-hardening/evidence/cycle-1/negative-controls.log`）。
  - 预期 3（范围与 `.mbti` / wire 向后兼容审计及推送远端分支）：本步自测命中（待验收者独立判定；提交 `83c6b40`）。
- **本轮预期与预计投入**：提案由验收者按 `M-01` 完整验收命令在 `83c6b40` 干净克隆独立复验并推进至 `M-02/S-01`；预计验收投入 1 圈、约 1–2 分钟。
- **方法偏离**：无。
- **证据位置**：`docs/layout-seam-and-ci-hardening/evidence/cycle-1/ci.log`、`docs/layout-seam-and-ci-hardening/evidence/cycle-1/negative-controls.log`、`docs/layout-seam-and-ci-hardening/layout-seam-and-ci-hardening-acceptance.md`（工作者提案段）、提交 `83c6b406fdfae0c5d2f05fbb0d420453085e0d5e`。
- **用量**：无（执行环境未报告）
- **活动墙钟**：约 4 分钟
- **下一步**：由主 agent 派发验收者执行 `cycle 1` 独立验收。


## cycle-1 · 主 agent（核对工作者产出并派发验收者 `cycle 1`）
- **模型与强度**：Gemini 4 Neon / High（主 agent -> 验收者 `Gemini 4 Neon / High`）
- **结论**：已核对工作者完成 `M-01/S-01`，留下检查点提交 `83c6b406fdfae0c5d2f05fbb0d420453085e0d5e`（已推送至 `origin/layout-seam-and-ci-hardening`）与「工作者提案」，并将 `M-01` 标为 `待审`。现派发独立验收者执行 `cycle 1`。
- **用量**：无
- **活动墙钟**：< 1 分钟
- **下一步**：等待验收者完成 `cycle 1` 独立核验并返回结论。


## cycle-1 · 验收者（`M-01` 独立验收）
- **模型与强度**：Gemini 4 Neon / High（验收者子 agent）
- **结论**：`接受`（`M-01` 独立复验全部通过，由 `待审` 更新为 `已完成`，`milestones: 1/2`，切换 `current-milestone: M-02`，推进 `cycle: 1/3`，无新增/复发实现缺陷或验证缺口）。
- **上一轮预期核对**：
  - 预期 1（`bash scripts/ci.sh` 三后端全绿含 `README.mbt.md` 真执行、无 `skipping path`、内置 `ensure-deps.sh` 4 场景自测通过、`.mbti` 零漂移且 `.deps/delta` 零修改）：**命中**（干净克隆 commit `83c6b406fdfae0c5d2f05fbb0d420453085e0d5e` 实测退出码 `0`，耗时 `5s`，三后端 `186/186` 通过且均运行 `README.mbt.md:14`；证据：`docs/layout-seam-and-ci-hardening/evidence/cycle-1/acceptance-clean-clone.log`）。
  - 预期 2（临时克隆中破坏 `README.mbt.md` 断言与删除 `src/README.mbt.md` 两次负向对照均非零退出）：**命中**（实测 `NEG1_CORRUPT_README_ASSERT_EXIT=2`、`NEG2_DELETE_SYMLINK_EXIT=1`，且额外验证 0 doctest `EXIT=1`、已提交陈旧 `.mbti` `EXIT=1`、未格式化 README `EXIT=255` 及 `ensure-deps.sh` 相对 `_build` 与断链自愈；证据：`docs/layout-seam-and-ci-hardening/evidence/cycle-1/acceptance-clean-clone.log`）。
  - 预期 3（`git diff 7467dbdef280e34346c05edfedc44619750ad272..HEAD --stat` 严格位于允许列表、`src/geom/pkg.generated.mbti` 仅增量新增 3 个 `ShapedTextId` 方法、未破坏既有符号或 `src/wire/` 8 字节编码、检查点已推送至 `origin/layout-seam-and-ci-hardening`）：**命中**（仅改 10 个允许范围内文件，`.github/workflows/ci.yml` 与 `headless` 逐字节一致，`git ls-remote` 确认远端分支为 `83c6b406fdfae0c5d2f05fbb0d420453085e0d5e`）。
  - 预计投入核对（工作者 1 步 `3–5 min`、验收者 1 圈 `1–2 min`、付费 `0 美元`）：**命中**（实测工作者 1 步约 `4 min`、验收者 1 圈约 `2 min`、付费 `0 美元`；与 `d0` 估算一致，当前 `C = 3` 估算保持可信）。
- **进度量与换量理由**：实测 `M-01` 进度 `remaining-hardening-items(down)` 归零（`progress append 0`）；因 `M-01` 已完成并切换至 `M-02`，按设计文档第 6 节将进度量重定义为 `merge-gates-remaining(down)`（初值 `3`：① PR 双平台 CI 全绿、② PR 已合入 `origin/main`、③ `origin/main` 干净克隆门禁复验通过）。
- **本轮预期与预计投入**：
  - 预期 `M-02/S-01` 在合入最新 `origin/main` 后通过本地 CI、创建 PR 并达成 GitHub Actions `ubuntu-latest` + `macos-latest` 双平台 `SUCCESS`、经 `--merge`（不传 `--delete-branch`）合入 `main`，随后验收者在 `origin/main` 干净克隆上全绿复验并退休 `R-03`（详见 `docs/layout-seam-and-ci-hardening/layout-seam-and-ci-hardening-acceptance.md`「下一步要达成的结果」）；
  - 预计投入：工作者 1 步（约 `4–8 min`），验收者 1 圈（约 `1–2 min`），付费 `0 美元`。
- **方法偏离**：无（工作者与此前独立评审亦无偏离）。
- **证据位置**：`docs/layout-seam-and-ci-hardening/evidence/cycle-1/acceptance-clean-clone.log`、`docs/layout-seam-and-ci-hardening/layout-seam-and-ci-hardening-acceptance.md`、`docs/layout-seam-and-ci-hardening/layout-seam-and-ci-hardening.md`。
- **用量**：无（执行环境未报告）
- **活动墙钟**：约 2 分钟
- **下一步**：`M-02/S-01`（由主 agent 派发新工作者执行）。


## cycle-2 · 主 agent（处理 `cycle 1` 验收结论并派发工作者 `M-02/S-01`）
- **模型与强度**：Gemini 4 Neon / High（主 agent -> 工作者 `Gemini 4 Neon / High`）
- **结论**：`cycle 1` 独立验收结论为 `接受`（`M-01` 已标为 `已完成`，当前里程碑切换至 `M-02`，进度量已重定义为 `merge-gates-remaining(down): 3`）。核对状态头与验收记录一致，新起工作者执行 `M-02/S-01`。
- **用量**：无
- **活动墙钟**：< 1 分钟
- **下一步**：等待工作者完成 `M-02/S-01`（PR + 双平台 CI + `--merge` 合入 `main`）并返回「工作者提案」。


## cycle-2 · 工作者（`M-02/S-01`）
- **模型与强度**：Gemini 4 Neon / High（工作者子 agent）
- **结论**：完成 `origin/main` 同步与本地 CI 全绿、创建 PR #9（`fluxionlab/layout#9`）、GitHub Actions `ubuntu-latest`（`37s`）与 `macos-latest`（首轮因托管 runner 容量未获分配被取消，重排后 `1m3s`）双平台 `SUCCESS`、经 `gh pr merge layout-seam-and-ci-hardening --merge`（未传 `--delete-branch`）合入 `origin/main`（`093ea22dbcecf29dea1cd8206c0d109011f5988f`），并在 `origin/main` 干净克隆上完成自查，将 `M-02` 标为 `待审`。
- **上一轮预期核对**：
  - 预期 1（PR `MERGED`、双平台 `SUCCESS`、`headRefOid` 为 `origin/main` 祖先、远端分支保留）：本步自查命中（待验收者独立判定；证据：`docs/layout-seam-and-ci-hardening/evidence/cycle-2/pr-view.json`）。
  - 预期 2（`origin/main` 干净克隆执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh` 退出码 `0`）：本步自查命中（待验收者独立判定；证据：`docs/layout-seam-and-ci-hardening/evidence/cycle-2/origin-main-selfcheck.log`）。
  - 预期 3（`origin/main` 相对基线 `7467dbd` 产品改动严格位于允许范围且零破坏兼容性）：本步自查命中（待验收者独立判定；仅含 10 个允许范围文件）。
- **本轮预期与预计投入**：提案由验收者在 `origin/main`（`093ea22dbcecf29dea1cd8206c0d109011f5988f`）干净克隆执行 `cycle 2` 独立终验、退休 `R-03` 并完成任务；预计验收投入 1 圈、约 1–2 分钟。
- **方法偏离**：无（`macos-latest` 首轮因 GitHub 托管 runner 容量未分配被取消后，严格按「资源等待不结束轮次」通过 `gh run rerun --failed` 重排等待直至成功，未提前结束轮次）。
- **证据位置**：`docs/layout-seam-and-ci-hardening/evidence/cycle-2/local-ci.log`、`docs/layout-seam-and-ci-hardening/evidence/cycle-2/pr-view.json`、`docs/layout-seam-and-ci-hardening/evidence/cycle-2/origin-main-selfcheck.log`、`docs/layout-seam-and-ci-hardening/layout-seam-and-ci-hardening-acceptance.md`（工作者提案段）、PR #9 merge commit `093ea22dbcecf29dea1cd8206c0d109011f5988f`（合并 `83c6b406fdfae0c5d2f05fbb0d420453085e0d5e`）。
- **用量**：无（执行环境未报告）
- **活动墙钟**：约 20 分钟（含约 16 分钟 GitHub Actions `macos-latest` 托管 runner 容量等待与重排）
- **下一步**：由主 agent 派发验收者执行 `cycle 2` 独立验收与终态核验。


## cycle-2 · 主 agent（核对工作者产出并派发验收者 `cycle 2`）
- **模型与强度**：Gemini 4 Neon / High（主 agent -> 验收者 `Gemini 4 Neon / High`）
- **结论**：已核对工作者完成 `M-02/S-01`（PR #9 双平台 `ubuntu-latest` + `macos-latest` 全绿并以 `--merge` 合入 `origin/main` 生成 `093ea22dbcecf29dea1cd8206c0d109011f5988f`，分支 `origin/layout-seam-and-ci-hardening` 保留在 `83c6b40`，已留下「工作者提案」并将 `M-02` 标为 `待审`）。现派发独立验收者执行 `cycle 2`（含最终全任务核验）。
- **用量**：无
- **活动墙钟**：< 1 分钟
- **下一步**：等待验收者完成 `cycle 2` 独立核验并返回结论。


## cycle-2 · 验收者（`M-02` 独立验收与全任务终验）
- **模型与强度**：Gemini 4 Neon / High（验收者子 agent）
- **结论**：`已完成`（`M-02` 独立复验与全任务最终核验全部通过，`M-02` 由 `待审` 标为 `已完成`，`milestones: 2/2`，`R-03` 退休且 `risks: 3/3`，`merge-gates-remaining(down)` 记 `0`，`cycle` 推进至 `2/3`，任务状态头置为 `已完成`；零新增/复发实现缺陷，零验证缺口）。
- **上一轮预期核对**：
  - 预期 1（`gh pr view` 显示 `layout-seam-and-ci-hardening` PR 状态为 `MERGED`，`statusCheckRollup` 中 `ubuntu-latest` 与 `macos-latest` 均为 `SUCCESS`，且 PR `headRefOid` 为 `origin/main` 祖先、远端分支未被删除）：**命中**（独立执行 `gh pr view` 确认 PR #9 `state: "MERGED"`、`headRefOid: 83c6b406fdfae0c5d2f05fbb0d420453085e0d5e`、`mergeCommit: 093ea22dbcecf29dea1cd8206c0d109011f5988f`（经 `git cat-file -p origin/main` 核实为 `--merge` 双父提交），`check (ubuntu-latest)` 与 `check (macos-latest)` 均为 `SUCCESS` 且 `gh run view 50022865668 --log` 证实双平台均检出 `fluxionlab/delta@7a803b7`、校验 `moonc v1.0.0-rc2+ca74ebe6d` 并三后端 `186/186` 通过含 `README.mbt.md:14`；`git merge-base --is-ancestor 83c6b40 origin/main` 通过；`git ls-remote --heads origin layout-seam-and-ci-hardening` 证实远端分支保留于 `83c6b40`）。
  - 预期 2（在 `origin/main` 的独立干净克隆上执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh` 退出码 `0`，三后端 `186/186` 含 `README.mbt.md` 真执行、`ensure-deps.sh` 4 场景自测通过、`.mbti` 零漂移、`.deps/delta` 零修改）：**命中**（从 `origin` 独立克隆 `main` 分支 `093ea22dbcecf29dea1cd8206c0d109011f5988f` 实测退出码 `0`、耗时 `4s`，三后端 `186/186` 全绿且均含 `[fluxionlab/layout] test README.mbt.md:14 (...) ok`，`bash scripts/update-mbti.sh` 保持工作树 `0` 改动，`.deps/delta` 干净且停留在 `7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e`；证据：`docs/layout-seam-and-ci-hardening/evidence/cycle-2/acceptance-origin-main-clean-clone.log`）。
  - 预期 3（`origin/main` 相对基线 `7467dbdef280e34346c05edfedc44619750ad272` 的产品改动严格位于 Task 允许范围且零破坏既有公开 API 或 8 字节 wire 编码）：**命中**（`git diff 83c6b40 origin/main --stat` 为空；`git diff 7467dbd..origin/main --stat` 仅改 10 个允许范围内文件；`.github/workflows/ci.yml` 与 `/Users/draco/Work/fluxionlab/headless/main/.github/workflows/ci.yml` 逐字节一致；`src/geom/pkg.generated.mbti` 仅增量新增 3 个 `ShapedTextId` 方法；`src/wire/`、`scripts/update-mbti.sh`、`.deps/delta` 及 `/Users/draco/Work/fluxionlab/layout/main` 主仓工作树均零改动）。
  - 预计投入核对（工作者 1 步 `4–8 min`、验收者 1 圈 `1–2 min`、付费 `0 美元`）：**部分未命中**（工作者 1 步实际活动墙钟约 `20 min`，超出 `4–8 min` 预计，系 GitHub Actions `macos-latest` 托管 arm64 runner 外部容量排队约 `16 min` 所致，本地执行与实际 CI 运行约 `3 min`；验收者 1 圈约 `2 min` 命中；付费 `0 美元` 命中）。
- **本轮预期与预计投入**：任务已达 `已完成` 终态，无后续实现或验收圈；预计主 agent 写入终态总结、提交 `docs/layout-seam-and-ci-hardening/` 并同步 `main` 后发起队列接力（约 `1–2 min`）。
- **方法偏离**：无（核对工作者在 `macos-latest` 首轮容量取消后执行 `gh run rerun --failed` 等待直至通过，符合「资源等待不结束轮次」规范）。
- **证据位置**：`docs/layout-seam-and-ci-hardening/evidence/cycle-2/acceptance-origin-main-clean-clone.log`、`docs/layout-seam-and-ci-hardening/evidence/cycle-2/pr-view.json`、`docs/layout-seam-and-ci-hardening/layout-seam-and-ci-hardening-acceptance.md`、`docs/layout-seam-and-ci-hardening/layout-seam-and-ci-hardening.md`。
- **用量**：无（执行环境未报告）
- **活动墙钟**：约 2 分钟
- **下一步**：交回主 agent 执行终态总结、文档落盘同步 `main` 与队列接力。


## 终态总结（主 agent）

- **终止状态与原因**：`已完成`。全部三条核心目标（`README.mbt.md` 文档测试真执行闭环、`ShapedTextId` 31 位正整数池索引契约与文档/测试/向后兼容、`.github/workflows/ci.yml` 版本锁定与 `scripts/ensure-deps.sh` 陈旧 `_build` 软链自愈并经 PR + 双平台 CI 合入 `main`）、全部编号要求（`REQ-01..REQ-06`）、全部验收契约（`C-01..C-03`）与全部风险（`R-01..R-03`）均已通过独立验证并在 `origin/main`（合并提交 `093ea22dbcecf29dea1cd8206c0d109011f5988f`，PR #9）干净克隆全绿闭环。
- **立项轮数、圈数与各里程碑最终状态**：
  - 立项轮数：`design-round: 0/3`（首次立项评审一次通过）。
  - 执行圈数：`cycle: 2/3`（预计总圈数 `C = 3`，实测 2 圈完成）。
  - 里程碑最终状态（`2/2`）：`M-01` = `已完成`（`cycle 1`，提交 `83c6b406fdfae0c5d2f05fbb0d420453085e0d5e`）；`M-02` = `已完成`（`cycle 2`，PR #9 merge commit `093ea22dbcecf29dea1cd8206c0d109011f5988f`）。
- **预期核对的命中情况**：
  - `d0` 独立评审：2/2 预期命中（含投入估算）。
  - `cycle 1` 验收：3/3 结果预期命中，1/1 投入估算命中。
  - `cycle 2` 验收：3/3 结果预期命中，投入估算部分未命中（`M-02/S-01` 工作者墙钟约 `20 min` 超出 `4–8 min` 预计，系 GitHub Actions `macos-latest` 托管 arm64 runner 容量排队与一次 `gh run rerun --failed` 耗时约 `16 min` 所致；验收者 `2 min` 与付费 `$0` 命中）。
- **评审账本统计**：阻塞问题 `0`；注意事项 `4`（`N-01..N-04`，全部在实现与验收阶段落实）；驳回 `0`；转换为风险 `0`；范围外发现 `0`。
- **再入次数与原因**：`reentries: 0`（无运行期复评或再设计）。
- **实现缺陷与验证缺口统计**：实现缺陷 `0`；验证缺口 `0`；逃逸类别分布：`A: 0 / B: 0 / C: 0`；机制·模块分布：无新增缺陷；结构性修改：在 `scripts/ci.sh` 建立了 `src/README.mbt.md` 软链一致性校验、三后端 `-v` 输出 `README.mbt.md` 真执行与零 `skipping path` 门禁及 `ensure-deps.sh` 4 场景临时目录回归自测（一次性根除 `[Seam-P1-5]` 与 `[Seam-P1-4]` 静默跳过/逃逸路径）。
- **进度量完整序列**：`remaining-hardening-items(down): 3, 0 || merge-gates-remaining(down): 3, 0`（`M-01` 完成后按设计第 6 节切换至 `M-02` 进度量）。
- **主干既有缺陷及登记**：无未闭环主干既有缺陷（基线暴露的 `README.mbt.md` 格式化漂移与第 104 行 `active_shaped_count` 断言漂移属于本任务 `REQ-01` 范围内义务，已在 `M-01` 提交 `83c6b40` 修复并合入 `main`）。
- **对编号要求的全部取舍、理由与证据位置**：无取舍或降级；`REQ-01..REQ-06` 100% 按原文验收达成（证据：`docs/layout-seam-and-ci-hardening/evidence/cycle-1/acceptance-clean-clone.log`、`docs/layout-seam-and-ci-hardening/evidence/cycle-2/pr-view.json`、`docs/layout-seam-and-ci-hardening/evidence/cycle-2/acceptance-origin-main-clean-clone.log`）。
- **各角色用量合计与实测单位成本**：
  - Token / 费用用量：执行环境未报告 token，付费验证 `$0`（硬预算上限 `$0`）。
  - 实测单位成本（均使用 Gemini 4 Neon / High）：
    - 主 agent：立项与调度累计约 `7 min`（立项 `4 min` + 派发与终态约 `3 min`）；
    - 独立评审：1 次（首次立项），约 `3 min`；运行期复评次数与圈数之比：`0/2 = 0.0`；
    - 工作者：2 步累计约 `24 min`（`M-01/S-01` 约 `4 min`；`M-02/S-01` 约 `20 min`，其中有效本地操作约 `3–4 min`、GitHub Actions `macos-latest` 排队等待约 `16 min`）；
    - 验收者：2 圈累计约 `4 min`（平均 `2 min/圈`，本地干净克隆全量 `bash scripts/ci.sh` 约 `4–5s`）。
- **人工介入次数**：`0`（全程无人值守闭环）。
- **对协议的改进建议**：
  1. **含远端 CI 等待的里程碑墙钟估算应区分“本地执行”与“外部 CI 排队”**：本任务 `M-02/S-01` 本地仅耗 `3–4 min`，但 GitHub Actions `macos-latest` 托管 arm64 runner 容量排队及重排占 `16 min`（证据：`docs/layout-seam-and-ci-hardening/evidence/cycle-2/pr-view.json` 与 `retro.md` `cycle-2` 记录），在估算中把外部 CI 排队单独标注范围可减少“预计投入未命中”噪声。
  2. **立项期最小实验验证软链与格式工具交互收益显著**：`d0` 在临时克隆提前实测 `src/README.mbt.md -> ../README.mbt.md` 直接暴露了被长期静默跳过的 `README.mbt.md` 格式与第 104 行断言漂移以及 `moon test ./src/README.mbt.md` canonicalize 报错（证据：`docs/layout-seam-and-ci-hardening/evidence/d0/experiments.log`），使后续实现与验收零返工。
