# 验收记录：layout-binary-wire

## 未闭合缺陷

无（Cycle 1 独立验收通过：`M-01` 标记为 `已完成`，风险 `R-03` 标记为 `已退休`，实现缺陷 `0`、验证缺口 `0`）。

## 根因与范围

无（Cycle 1 对 `fbbcd07` / `2db39cb` 在干净克隆上完成 `bash scripts/ci.sh` 三后端 `34/34` 复验、隔离路径与依赖边界核验、额外对抗性边界测试、`WireError` 外部伪造封装拒绝探针及 3 组故障注入变异判别测试，未发现任何实现缺陷或验证缺口；证据：`docs/layout-binary-wire/evidence/cycle-1/acceptance-c1-verify.txt`）。

## 下一步要达成的结果

- **目标步**：`M-02 / Step 1`（合并最新 `origin/main`、PR 合入 `main` 与 `origin/main` 干净克隆终验前置准备，覆盖核心目标 3、REQ-05、REQ-06）。
- **必须成立的不变量与结果**：
  1. **分支记录收敛与同步 `origin/main`**：确保 `docs/layout-binary-wire/` 下 Cycle 1 验收记录、状态头更新与证据均已纳入提交后，在隔离分支 `layout-binary-wire` 执行 `git fetch origin && git merge --no-edit origin/main`（禁止使用 `rebase`）；若存在并发合入带来的冲突，按仓库规则解决（共享台账/清单取并集），确保最终相对 `origin/main` 的本任务净改动严格限于 `src/wire/` 与 `docs/layout-binary-wire/`。
  2. **合入前本地全量三后端零警告门禁**：在合并最新 `origin/main` 后的分支上运行 `bash scripts/ci.sh`（设置 `DELTA_DIR="/Users/draco/Work/fluxionlab/delta"`），达到三后端（`native`/`js`/`wasm-gc`）`--deny-warn` 零警告、`.mbti` 零漂移、`.deps/delta` 零改动且全量测试 100% 通过（至少包含 `src/wire` 9 项 + `src/geom` 13 项 + `src/style` 11 项 + 根包 1 项及任何 `origin/main` 同期并入测试），将输出保存至 `docs/layout-binary-wire/evidence/cycle-2/`。
  3. **推送分支并经 GitHub PR 合入 `main`**：提交包含最新 `evidence/cycle-2/` 的分支检查点并推送至 `origin layout-binary-wire`（`git push -u origin layout-binary-wire`），执行 `gh pr create --base main --head layout-binary-wire --fill` 创建 PR 并执行 `gh pr merge layout-binary-wire --merge` 合入 `main`（不阻塞等待远程云端 runner，以本地 `bash scripts/ci.sh` 全绿为准），确认 `gh pr view layout-binary-wire --json state,mergeCommit` 状态为 `MERGED` 并记录 `mergeCommit` SHA。
  4. **交付前干净克隆自查与边界核验**：在临时目录干净克隆最新 `origin/main`（设置 `DELTA_DIR="/Users/draco/Work/fluxionlab/delta"`），运行 `bash scripts/ci.sh` 全绿，并核验 `git diff --name-only <merge_commit>^1..<merge_commit>` 仅含 `src/wire/` 与 `docs/layout-binary-wire/`、`! grep -rn 'extern "' src/wire/` 与 `src/wire/moon.pkg` 仅导入 `"fluxionlab/layout/geom"`；留存核验输出到 `docs/layout-binary-wire/evidence/cycle-2/`，在本地分支标 `M-02` 为 `待审`、填写「工作者提案」并提交检查点（注意：提交仅记录本轮提案与 `evidence/cycle-2/`，合入后由主 agent 在终态统一按任务特定说明第 4 条把终态记录同步至 `main`）。
- **下一圈（Cycle 2）可二元判定预期**：
  1. `gh pr view layout-binary-wire --json state,mergeCommit` 显示 PR 已 `MERGED` 且 `origin/main` 包含 `src/wire/` 全部代码与 `.mbti`；
  2. Cycle 2 独立验收者在临时目录干净克隆 `origin/main`（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）运行 `bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 三后端零警告 100% 通过；
  3. `<merge_commit>^1..<merge_commit>` 路径隔离检查仅含 `src/wire/` 与 `docs/layout-binary-wire/`，零 `extern "`、`.deps/delta` 零改动，全部风险 `3/3` 已退休，里程碑 `M-02` 达到 `已完成` 且任务状态头转入 `已完成`。
- **预计投入**：工作者 `M-02 / Step 1` 约 `3–4` 分钟；验收者 Cycle 2 约 `2–3` 分钟。

## 门禁

- **执行环境前提**：
  ```bash
  export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH"
  export DELTA_DIR="/Users/draco/Work/fluxionlab/delta"
  ```
- **当前应红 / 尚待建立**：`origin/main` 尚未包含 `src/wire/`，且分支 `layout-binary-wire` 尚未通过 GitHub PR 合入 `main`。
- **完成应绿**：
  1. `gh pr view layout-binary-wire --json state,mergeCommit` 返回 `state: "MERGED"`
  2. 独立临时干净克隆 `origin/main` 运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 退出码 `0`（三后端 `--deny-warn` 零警告、`.mbti` 零漂移、`.deps/delta` 零改动、全量测试通过）
  3. `git diff --name-only <merge_commit>^1..<merge_commit>` 仅含 `src/wire/` 与 `docs/layout-binary-wire/`
  4. `! grep -rn 'extern "' src/wire/` 且 `src/wire/moon.pkg` 仅导入 `"fluxionlab/layout/geom"`
- **不得退化**：`src/wire/`（9 项测试与 `.mbti`）、`src/geom/`（13 项测试与 `.mbti`）、`src/style/`（11 项测试与 `.mbti`）、根包 `src/`（1 项测试）、`README.mbt.md` doctest 及 `origin/main` 上任何已有测试在三后端持续通过。

## 工作者提案

（待 `M-02 / Step 1` 工作者填写）
