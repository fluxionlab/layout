# 验收记录：layout-seam-and-ci-hardening

## 未闭合缺陷

无（`M-01`、`M-02` 及全任务终验均已在 `origin/main` 合并提交 `093ea22dbcecf29dea1cd8206c0d109011f5988f` 的独立干净克隆上验收通过，零实现缺陷、零验证缺口）。

## 根因与范围

- **`cycle 2` 独立验收与全任务终验结论（`M-02` -> `已完成`，`R-03` -> `已退休`，任务状态 -> `已完成`）**：
  - **PR 与 GitHub Actions 双平台独立核验**：执行 `gh pr view layout-seam-and-ci-hardening --json number,state,baseRefName,headRefName,headRefOid,mergeCommit,mergedAt,statusCheckRollup` 与 `gh run view 50022865668 --log` 证实：PR #9 状态为 `MERGED`（`headRefOid = 83c6b406fdfae0c5d2f05fbb0d420453085e0d5e`，`mergeCommit = 093ea22dbcecf29dea1cd8206c0d109011f5988f`，经 `git cat-file -p origin/main` 确认具备双父提交 `7467dbd` 与 `83c6b40`，即 `--merge` 合入）；`check (ubuntu-latest)` 与 `check (macos-latest)` 均 `SUCCESS`，且双平台运行日志均证实检出 `fluxionlab/delta@7a803b7`、安装并校验 `moonc v1.0.0-rc2+ca74ebe6d`、三后端全部执行 `[fluxionlab/layout] test README.mbt.md:14 (...) ok` 并 `186/186` 通过且 `==> All CI gates passed.`。
  - **祖先关系与分支保留核验**：`git fetch origin && git merge-base --is-ancestor 83c6b406fdfae0c5d2f05fbb0d420453085e0d5e origin/main` 返回 `0`；`git ls-remote --heads origin layout-seam-and-ci-hardening main` 证实远端分支 `refs/heads/layout-seam-and-ci-hardening` 仍保留于 `83c6b406fdfae0c5d2f05fbb0d420453085e0d5e`（未传 `--delete-branch`），`refs/heads/main` 位于 `093ea22dbcecf29dea1cd8206c0d109011f5988f`。
  - **`origin/main` 独立干净克隆终验**：直接从 `origin` 克隆 `main` 分支（`HEAD = 093ea22dbcecf29dea1cd8206c0d109011f5988f`）执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh`，退出码 `0`（耗时 `4s`），`src/README.mbt.md` 指向 `../README.mbt.md`，`native` / `js` / `wasm-gc` 三后端 `--deny-warn` 均 `186/186` 通过（含 `README.mbt.md:14` 真执行、无 `skipping path`），`ensure-deps.sh` 4 场景内置自测通过，`.mbti` 零漂移且 `bash scripts/update-mbti.sh` 保持工作树零改动，`.deps/delta` 保持干净且位于 `7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e`。证据位置：`docs/layout-seam-and-ci-hardening/evidence/cycle-2/acceptance-origin-main-clean-clone.log`。
  - **全量范围、契约与向后兼容审计**：`git diff 83c6b406fdfae0c5d2f05fbb0d420453085e0d5e origin/main --stat` 为空（合并树与 `M-01` 已验负向对照的 `83c6b40` 完全一致）；`git diff 7467dbdef280e34346c05edfedc44619750ad272..origin/main --stat` 仅改 10 个 Task 允许范围内文件（`.github/workflows/ci.yml` 与 `/Users/draco/Work/fluxionlab/headless/main/.github/workflows/ci.yml` 逐字节一致，`src/geom/pkg.generated.mbti` 仅增量新增 3 个 `ShapedTextId` 辅助方法，`src/wire/`、`scripts/update-mbti.sh`、`.deps/delta` 及 `/Users/draco/Work/fluxionlab/layout/main` 主仓工作树均零改动）。核心目标 1/2/3、`REQ-01..REQ-06`、`C-01..C-03`、`R-01..R-03`、`M-01..M-02` 全部满足且零残余。
- **当前剩余风险**：无（`R-01`、`R-02`、`R-03` 已全部退休）。

## 下一步要达成的结果

- 无剩余实现或验收步；全部核心目标（1、2、3）、编号要求（`REQ-01..REQ-06`）、验收契约（`C-01..C-03`）、风险（`R-01..R-03`）与里程碑（`M-01`、`M-02`）已验收通过并置为 `已完成`。
- 后续由主 agent 按协议写入终态总结、向用户报告、提交落盘 `docs/layout-seam-and-ci-hardening/` 并同步至 `main` 后执行队列接力。

## 门禁

- **当前应红 / 未满足**：无。
- **已完成并全绿（终态已验证）**：
  - `gh pr view layout-seam-and-ci-hardening --json number,state,baseRefName,headRefName,headRefOid,mergeCommit,mergedAt,statusCheckRollup`（PR #9 `MERGED`，`check (ubuntu-latest)` 与 `check (macos-latest)` 均 `SUCCESS`）；
  - `git fetch origin && git merge-base --is-ancestor 83c6b406fdfae0c5d2f05fbb0d420453085e0d5e origin/main`（退出码 `0`）且 `origin/layout-seam-and-ci-hardening` 保留；
  - `origin/main`（`093ea22dbcecf29dea1cd8206c0d109011f5988f`）独立干净克隆运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh`（退出码 `0`，三后端 `186/186` 含 `README.mbt.md:14` 真执行、`.mbti` 零漂移、`ensure-deps.sh` 4 场景自测通过、`.deps/delta` 零修改）。
- **不得退化**：
  - `C-01`（`src/README.mbt.md` 软链一致性与三后端 doctest 真执行门禁）、`C-02`（`ShapedTextId` 31 位池索引辅助 API 及既有符号/8 字节 wire 编码向后兼容）、`C-03`（CI 锁版、`ensure-deps.sh` 自愈与 `origin/main` 干净克隆全绿）。

## 工作者提案

（任务已验收完成，无待处理提案；上一圈 `M-02/S-01` 提案已由 `cycle 2` 验收者核验并接受。）
