# 验收记录：layout-geom-and-style

## 未闭合缺陷

无（Cycle 2 独立验收通过，`M-02` 已标为 `已完成`，`R-03` 已退休，无阻塞实现缺陷与验证缺口）。

## 根因与范围

无（Cycle 2 零实现缺陷）。

## 下一步要达成的结果

- **所属里程碑与步**：`M-03 / Step 1`（边界总检、合入 `main` 与准备 `origin/main` 干净克隆终验，覆盖核心目标 3 / REQ-08 / D-09）。
- **要成立的不变量与输入范围**：
  1. **目录与依赖隔离边界（D-01 / REQ-08）**：分支相对 `origin/main` 的全部改动严格限定在 `src/geom/`、`src/style/` 与 `docs/layout-geom-and-style/`；未触碰根包 `src/` 既有文件、`README.mbt.md`、`moon.mod`、`scripts/`、其它子包、队列文档及只读 `.deps/delta`；`src/geom/moon.pkg` 为空、`src/style/moon.pkg` 仅导入 `"fluxionlab/layout/geom"`；`src/geom/` 与 `src/style/` 源码 100% 纯 MoonBit（零 `extern "`）。
  2. **合并同步与本地门禁（D-09 / 任务特定说明第 4 条）**：分支已通过非 rebase 方式合并最新 `origin/main`；合并后本地全量 `bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 三后端编译零警告、`.mbti` 零漂移、`.deps/delta` 零改动且全部测试 100% 通过。
  3. **PR 合入 `main`（核心目标 3 / D-09）**：分支已推送至 `origin layout-geom-and-style`，通过 GitHub PR（`base: main`, `head: layout-geom-and-style`）合入 `main`（以本地 `bash scripts/ci.sh` 全绿为准，不阻塞等待远程云端 runner），PR 状态为 `MERGED`，且远程 `origin/main` 已包含完整的 `src/geom/` 与 `src/style/` 全部源码、测试与 `.mbti` 文件。
- **完成条件**：
  1. 已完成最新 `origin/main` 合并与本地全量 `bash scripts/ci.sh` 验证，输出与边界检查结果保存至 `docs/layout-geom-and-style/evidence/cycle-3/`；
  2. GitHub PR 已创建并合入 `main`（状态 `MERGED`），PR 编号/链接与合入提交 SHA 记录于 `docs/layout-geom-and-style/evidence/cycle-3/` 与「工作者提案」；
  3. `origin/main` 上存在完整 `src/geom/`、`src/style/` 交付且相对合并前基线仅变更 `src/geom/`、`src/style/` 与 `docs/layout-geom-and-style/`；
  4. 设计文档中 `M-03` 标为 `待审`，本文件末尾写入「工作者提案」，检查点提交并推送至 `origin layout-geom-and-style`（工作区干净）。
- **下一圈（Cycle 3）可二元判定的预期**：
  1. GitHub PR（`layout-geom-and-style -> main`）状态为 `MERGED`，且 `origin/main` 的合入变更路径严格限于 `src/geom/`、`src/style/` 与 `docs/layout-geom-and-style/`（零越界、零 `extern "`、`.deps/delta` 零改动）；
  2. 验收者在 `origin/main` 的临时干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）上独立执行 `bash scripts/ci.sh`，三后端（`native`/`js`/`wasm-gc`）编译零警告、`.mbti` 零漂移且全部测试 100% 通过；
  3. 里程碑 `M-03` 达到 `已完成`，全部里程碑 `3/3` 完成且全部风险 `3/3` 退休，任务以 `status: 已完成` 终结。
- **预计投入**：工作者 `M-03 / Step 1` 约 2–4 分钟，验收者 Cycle 3（含 `origin/main` 干净克隆终验）约 1–2 分钟。

## 门禁

- **执行环境前提**：
  ```bash
  export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH"
  export DELTA_DIR="/Users/draco/Work/fluxionlab/delta"
  ```
- **当前应红 / 尚待建立**：`origin/main` 尚未包含 `src/geom/` 与 `src/style/` 交付，尚无已合入的 GitHub PR。
- **完成应绿**：
  1. 本地分支合并 `origin/main` 后 `bash scripts/ci.sh` 退出码 0（三后端零警告、`.mbti` 零漂移、`.deps/delta` 零改动）
  2. `gh pr view <pr> --json state,mergeCommit` 显示 `state == "MERGED"`
  3. 在 `origin/main` 临时干净克隆上运行 `bash scripts/ci.sh` 退出码 0，且相对合并前基线仅含 `src/geom/`、`src/style/` 与 `docs/layout-geom-and-style/`
- **不得退化**：已完成里程碑 `M-01`（`src/geom/` 13 项测试与 `.mbti`）、`M-02`（`src/style/` 11 项测试与 `.mbti`）、根包 `src/` 既有测试与 `README.mbt.md` doctest 在三后端持续通过。

## 工作者提案

（待 `M-03 / Step 1` 工作者填写）
