# 验收记录：layout-text-and-cache

> 更新来源：Cycle 2 验收者独立核验通过（结论：`接受`；`M-02` 已转为 `已完成`，`R-03` 已退休，`milestones: 2/3`，`risks: 3/4`，`cycle: 2/5`，`progress: remaining-milestones(down): 3, 2, 1`，进入 `M-03 Step 1`）。

## 未闭合缺陷

无（Cycle 2 在代码检查点 `290cb92f8c409192e54be04cbd7146b480e4a551` / 文档检查点 `77dadabadf83fa1d65842a4865a0ec5f17ad1bb9` 的独立临时干净克隆上完成全量三后端门禁与 4 组独立对抗性探针核验，未检出阻塞实现缺陷或验证缺口）。

## 根因与范围

无（`M-01` 与 `M-02` 均零缺陷卡片、零逃逸；当前里程碑 `M-03` 尚未出现缺陷卡片）。

## 下一步要达成的结果

- **所属里程碑与步**：`M-03 Step 1`（合并最新 `origin/main`、本地全量三后端门禁全绿、推送分支并创建/合入 PR 至 `main`，准备由 Cycle 3 验收者在 `origin/main` 干净克隆独立终验并退休 `R-04`；覆盖 `REQ-01`、`REQ-08`、`D-01`、`D-08`）。
- **要成立的不变量**：
  1. **分支合并与历史不变量（REQ-08 / D-08 / 任务特定说明）**：分支 `layout-text-and-cache` 以普通合并（`git fetch origin && git merge --no-edit origin/main`，禁用 rebase）纳入最新 `origin/main`；如存在与并行任务（如 `Q-03` `src/wire/`）的并发合入，须保持零源码与零 `.mbti` 冲突，共享台账与清单按仓库规则取并集。
  2. **包边界与纯 MoonBit 不变量（REQ-01 / D-01）**：相对主干合入基线（`<merge_commit>^1..<merge_commit>`）全部改动严格限于 `src/text/` 与 `docs/layout-text-and-cache/`；`src/text/moon.pkg` 仅依赖 `fluxionlab/layout/geom` 与 `fluxionlab/layout/style`；`src/text/` 零 `extern` 声明；严禁修改 `src/geom/`、`src/style/`、根包 `src/*`、`scripts/`、`moon.mod`、`.deps/delta` 或队列文档。
  3. **三后端全绿与 PR 合入不变量（REQ-08 / C-03 / R-04）**：合并 `origin/main` 后本地全量门禁 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 100% 通过、0 警告、`.mbti` 零漂移、`.deps/delta` 零改动；分支推送至 `origin layout-text-and-cache`，创建并合入 PR 至 `main`（`gh pr view` 状态为 `MERGED`，记录 PR 编号、URL 与 `<merge_commit>` SHA）。
- **输入范围与判定标准**：
  - 合并最新 `origin/main` 后运行 `bash scripts/ci.sh` 与静态隔离检查，留存输出至 `docs/layout-text-and-cache/evidence/cycle-3/`；
  - 推送分支并执行 PR 创建与合入（本地研发阶段以本机 `bash scripts/ci.sh` 全绿为合入条件，不阻塞等待远程云端 runner），记录 `gh pr view` 状态、PR 编号及合并提交 SHA；
  - 核实 `<merge_commit>^1..<merge_commit>` 路径集合严格限于 `src/text/` 与 `docs/layout-text-and-cache/`，工作区提交检查点、写明「工作者提案」并将设计文档中 `M-03` 标为 `待审`。
- **完成条件**：最新 `origin/main` 已合入分支（无 rebase）、本地全量 `bash scripts/ci.sh` 三后端全绿、PR 已成功 `MERGED` 至 `main`、合并提交零越界修改、证据写入 `evidence/cycle-3/`、提交检查点并将 `M-03` 标为 `待审`。
- **下一圈（Cycle 3）可二元判定的预期**：
  1. `M-03 Step 1` 完成 `origin/main` 合并、本地全量三后端 `bash scripts/ci.sh` 全绿与 PR 合入 `main`（`MERGED`），无源码/接口冲突且提交证据与提案完整；
  2. Cycle 3 验收者在临时干净克隆的 `origin/main`（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）独立运行 `bash scripts/ci.sh` 三后端零警告全绿，并核实 `<merge_commit>^1..<merge_commit>` 严格限于 `src/text/` 与 `docs/layout-text-and-cache/`、零 `extern`、`.deps/delta` 零改动；
  3. `M-03` 在 Cycle 3 验收通过转为 `已完成`，`R-04` 退休（`risks: 4/4`、`milestones: 3/3`），进度量 `remaining-milestones(down)` 归 `0`，任务状态转为 `已完成`。
- **预计投入**：工作者约 `2–4 分钟`（1 步）+ 验收者约 `2–3 分钟`（Cycle 3 `origin/main` 干净克隆独立终验）。

## 门禁

- **当前应红（开始前缺失）**：`layout-text-and-cache` 尚未与最新 `origin/main` 合并及通过 PR 合入 `main`（`origin/main` 尚无 `src/text/`）。
- **完成应绿**：
  ```bash
  bash scripts/ci.sh
  ! grep -rnE '\bextern\b' src/text
  gh pr view layout-text-and-cache --json state,mergeCommit,url
  git diff --name-only <merge_commit>^1..<merge_commit> | grep -vE '^(src/text/|docs/layout-text-and-cache/)' | (! grep .)
  ```
- **不得退化**：全仓全部既有包（`src/geom/`、`src/style/` 及 `origin/main` 上并发合入的其它子包）与本任务交付的 `src/text/` 全部测试在 `native` / `js` / `wasm-gc` 三后端 100% 通过且零警告，`.deps/delta` 零改动。

## 工作者提案

（待 `M-03 Step 1` 工作者填写）
