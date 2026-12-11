# 验收记录：layout-facade-and-parity

## 未闭合缺陷

无（Cycle 2 独立验收 `M-02` 通过，0 项实现缺陷、0 项验证缺口、0 项阻塞问题）。

## 根因与范围

- **Cycle 2 验收结论**：`接受` —— `M-02` 标为 `已完成`（`milestones: 2/3`），风险 `R-04` 标为 `已退休`（`risks: 4/5`），进度量 `remaining-milestones(down)` 推进为 `3, 2, 1`，`current-milestone` 切换至 `M-03`，`cycle` 推进为 `2/4`。
- **Cycle 2 上一圈预期逐条核对**：
  1. `src/parity_stress_test.mbt`（仅使用 `@layout` + `@delta`）真实覆盖 `REQ-06`（四档缩放因子无裂缝嵌套）、`REQ-07`（`>= 5,000` 节点静态 `0` 访问 / 局部 `< 50` 访问 / 二进制往返 / `RxList` `splice`+`reorder` 且 `Remove` 先于 `Upsert`）与 `REQ-08`（`>= 2,000` 轮混合卸载三重归零），支持退休风险 `R-04`：**命中**（在代码提交 `7a1dabf` 的独立干净克隆核验：`src/parity_stress_test.mbt` 0 处子包直接引用；`REQ-06` 覆盖 `1.25x/1.5x/2.0x/3.0x` 五组视口与多层 `Grid 1fr 2fr 1fr <-> 3-way Flex` 嵌套闭合及热切换；`REQ-07` 构造 `5,201` 节点 `260` 个 `RelayoutBoundary` 面板，严格断言静态 `0` 访问/局部 `< 50` 访问/`WireEncoder` 稳态零重分配/`RxList` `splice`+`reorder` 且 `Remove` 严格先于 `Upsert`；`REQ-08` 执行 `2,048` 轮确定性种子混合卸载与周期三重归零；此外在干净克隆额外通过 3 项独立对抗探针——200 视口扫频覆盖 `1fr 1fr 1fr` Grid 与 `flex_shrink`、负累积原点像素闭合、`encode_patches` 逐比特等价与嵌套文本子树 `splice` 退役，三后端 `--release` 全部通过；证据：`docs/layout-facade-and-parity/evidence/cycle-2/acceptance-clean-clone.txt`）。
  2. `bash scripts/ci.sh` 与 `native` / `js` / `wasm-gc` 三后端 `--release` 全包测试（含 `README.mbt.md` doctest）全部退出码 `0`、零警告、`.mbti` 零漂移、0 项内部符号泄漏、0 `extern`、`.deps/delta` 与 `docs/layout/layout.md` 零改动：**命中**（在 `7a1dabf` 干净克隆实跑 `bash scripts/ci.sh` 与三后端 `--release` 均 `158/158` 通过——`native 8.82s`、`js 0.81s`、`wasm-gc 0.71s`，0 项内部符号泄漏，62 个 `.mbt` 文件 0 `extern`，`.deps/delta` 0 改动，`docs/layout/layout.md` 0 改动）。
  3. 工作者完成负向变异自查、留证于 `docs/layout-facade-and-parity/evidence/cycle-2/`、检查点推送至 `origin layout-facade-and-parity` 并将 `M-02` 标为 `待审`：**命中**（检查点 `7a1dabf` 与文档提交 `f38f987` 均已推送至 `origin/layout-facade-and-parity`，`evidence/cycle-2/self-check.txt` 三项跨目录负向探针精准变红并还原通过，`M-02` 已标 `待审`）。
- **范围与下层根因修复审查确认**：按 `D-06` 与 `REQ-09`，工作者为闭合 `REQ-06` 暴露的嵌套 `1.5x/3.0x` 半像素 ULP 悬崖 `1px` 缝隙，对 `src/flex/sizing.mbt`（单次除法消除 `flex_grow`/`flex_shrink` 双重舍入，带溢出回退）与 `src/geom/pixel_grid.mbt`（`snap_px` 相对半像素边界稳定项 `1.0e-11 * max(1, |v|)`，与 MoonBit 跨后端 `round-half-up` 正负一致）实施了最小无破坏根因修复并补齐子包回归测试 `src/flex/flex_test.mbt` 与 `src/geom/geom_test.mbt`；子包 `.mbti` 零变更，无任何兜底绕过。

## 下一步要达成的结果

- **归属**：`M-03 Step 1`（覆盖 `REQ-09` 与核心目标 3，目标退休最终风险 `R-05` 并完成全任务交付）。
- **要成立的不变量、输入范围、判定标准与完成条件**：
  1. **普通合并最新 `origin/main`（不用 rebase）**：执行 `git fetch origin && git merge --no-edit origin/main`（严禁 `rebase`；若遇并发合入冲突按仓库规则解冲并保留并集），合并后工作区干净，`.deps/delta` 与队列文档 `docs/layout/layout.md` 保持零改动。
  2. **合入前全量门禁本地实测通过**：在合并后的分支上完整通过 `C-01`、`C-02`（`bash scripts/ci.sh` 与 `native` / `js` / `wasm-gc` 三后端 `--release` 全包 + `README.mbt.md` 测试）与 `C-03` 静态检查（0 项内部符号泄漏、0 处黑盒测试/`README.mbt.md` 子包直接引用、0 `extern`、`.deps/delta` 零改动、`docs/layout/layout.md` 零改动），留证至 `docs/layout-facade-and-parity/evidence/cycle-3/`。
  3. **推送分支并通过 GitHub PR 普通合入 `main`**：执行 `git push -u origin layout-facade-and-parity`，通过 `gh pr create --base main --head layout-facade-and-parity --fill`（若 PR 已存在则复用）与 `gh pr merge layout-facade-and-parity --merge` 正式合入 `main`，确认 `gh pr view layout-facade-and-parity --json state,mergeCommit` 状态为 `MERGED` 且 `mergeCommit` 为双父普通合并提交。
  4. **在 `origin/main` 独立临时干净克隆自查**：`git fetch origin` 后在全新临时目录克隆 `origin/main`（设置 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta`），复跑 `bash scripts/ci.sh` 与三后端 `--release` 全包测试确认退出码均为 `0` 且无警告、无 `.mbti` 漂移、无 `.deps/delta` 改动，记录日志至 `docs/layout-facade-and-parity/evidence/cycle-3/` 并清理临时克隆目录。
  5. **交付状态更新**：在设计文档将 `M-03` 标为 `待审`，在本文件末尾写明「工作者提案」，提交并推送文档与证据检查点至 `origin layout-facade-and-parity`（注意：队列文档 `docs/layout/layout.md` 不在本 worktree 改动；终态记录回推 `main` 由主 agent 在验收通过进入终态后执行）。
- **下一圈（Cycle 3）可二元判定的预期**：
  1. GitHub PR `layout-facade-and-parity` 状态为 `MERGED` 且 `mergeCommit` 为双父普通合并提交（非 rebase），`origin/main` 包含完整 Q-07 实现与全部门禁测试。
  2. 验收者在最新 `origin/main` 独立临时干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）上复跑 `C-01`、`C-02`（`bash scripts/ci.sh` 与三后端 `--release` 全包 + `README.mbt.md` 测试）与 `C-03` 全部命令退出码均为 `0`、零警告、`.mbti` 零漂移、0 内部符号泄漏、0 `extern`、`.deps/delta` 与队列文档零改动（支持退休风险 `R-05` 并将任务推进至 `已完成`）。
  3. 工作者完成 `origin/main` 干净克隆自查、留证于 `docs/layout-facade-and-parity/evidence/cycle-3/`、推送文档检查点至 `origin layout-facade-and-parity` 并将 `M-03` 标为 `待审`。
- **预计投入**：工作者约 `3–4 分钟`（1 步），验收者约 `2–3 分钟`（1 圈），硬预算消耗 `0 美元`。

## 门禁

- **当前应红**（尚未合入 `main`）：
  - `gh pr view layout-facade-and-parity --json state,mergeCommit` 尚未 `MERGED`，`origin/main` 尚未包含 Q-07 全部交付物。
- **完成应绿（`M-03` 标 `待审` 时全部通过）**：
  ```bash
  cd "/Users/draco/Work/fluxionlab/layout/layout-facade-and-parity"
  export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH"
  export DELTA_DIR="/Users/draco/Work/fluxionlab/delta"

  # 1. C-03 PR merge verification
  gh pr view layout-facade-and-parity --json state,mergeCommit

  # 2. C-01 / C-02 / C-03 Clean clone of origin/main verification
  CLONE_DIR=$(mktemp -d /tmp/layout-m03-verify-XXXXXX)
  git clone --branch main --single-branch "$(git remote get-url origin)" "$CLONE_DIR"
  cd "$CLONE_DIR"
  bash scripts/ci.sh
  PKGS=($(find ./src -name "moon.pkg" -exec dirname {} \; | sort))
  moon test --target native --release "${PKGS[@]}" README.mbt.md
  moon test --target js --release "${PKGS[@]}" README.mbt.md
  moon test --target wasm-gc --release "${PKGS[@]}" README.mbt.md
  ! grep -E '\b(NodeIdAllocator|sanitize_finite|sanitize_non_negative|try_finite|try_positive_finite|HEADER_OFFSET_|REMOVE_OFFSET_|UPSERT_OFFSET_)' src/pkg.generated.mbti
  ! grep -E '@(geom|style|text|tree|flex|grid|wire)\.' src/facade_nesting_test.mbt src/parity_stress_test.mbt README.mbt.md
  ! grep -rnE '^\s*(pub\s+)?extern\b' ./src --include='*.mbt'
  test -z "$(git -C .deps/delta status --porcelain)"
  rm -rf "$CLONE_DIR"
  ```
- **不得退化**：全部 `158/158` 测试（`M-01` + `M-02` + 下层 7 子包 + `README.mbt.md` doctest）在 `origin/main` 干净克隆的三后端 debug 与 `--release` 下零警告全绿、`.mbti` 零漂移、0 内部符号泄漏、0 `extern`、`.deps/delta` 零改动。

## 工作者提案

- **本步做了什么（`M-03 Step 1`）**：
  1. **普通合并最新 `origin/main`（无 rebase）**：执行 `git fetch origin && git merge --no-edit origin/main`，`origin/main`（`60ad0db`）已为分支基线且无并发冲突（`Already up to date.`），工作区、`.deps/delta` 与队列文档 `docs/layout/layout.md` 均零改动。
  2. **合入前全量本地门禁验证**：在分支 `a7beab8` 实跑 `bash scripts/ci.sh`（三后端均 `158/158`、`1s`）、三后端 `--release` 全包 + `README.mbt.md` 测试（`native 0.13s` / `js 0.32s` / `wasm-gc 0.17s`，均 `158/158`）与 `C-01`/`C-03` 全套静态门禁（0 项内部符号泄漏、核心符号完整、0 处黑盒/README 子包直接引用、62 `.mbt` 文件 0 `extern`、`.deps/delta` 与 `docs/layout/layout.md` 零改动），留证于 `docs/layout-facade-and-parity/evidence/cycle-3/pre-merge-ci.txt` 与 `pre-merge-release-and-static.txt`。
  3. **推送分支并经 GitHub PR 普通合入 `main`**：执行 `git push -u origin layout-facade-and-parity`、`gh pr create --base main --head layout-facade-and-parity` 创建 [PR #7](https://github.com/fluxionlab/layout/pull/7) 并执行 `gh pr merge layout-facade-and-parity --merge` 正式合入 `main`；核验 `gh pr view layout-facade-and-parity --json number,url,state,mergeCommit` 返回 `state: "MERGED"`、`mergeCommit.oid: "3dbf0b508af52fd1db133dd6d6e951f21e11f891"`，且 `git rev-list --parents -n 1 3dbf0b508af52fd1db133dd6d6e951f21e11f891` 确认其为双父普通合并提交（父提交：`60ad0db` 与 `a7beab8`），留证于 `docs/layout-facade-and-parity/evidence/cycle-3/pr-merge.txt`。
  4. **`origin/main` 独立临时干净克隆自查**：从 `origin` 克隆最新 `main`（`3dbf0b5`）至独立临时目录 `/tmp/layout-m03-verify-zB8056`（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`），完整实跑 `bash scripts/ci.sh`（`158/158` × 3 后端，`5.01s`）、三后端 `--release` 全包 + `README.mbt.md` 测试（`native 8.86s` / `js 0.83s` / `wasm-gc 0.73s`，均 `158/158`）与全部 `C-01`/`C-03` 静态检查（含 2 项负向变异探针：注入 `NodeIdAllocator` 与 `extern "js"` 均精准拦截并还原）；验证克隆目录无 `.mbti` 漂移并彻底删除临时克隆目录，留证于 `docs/layout-facade-and-parity/evidence/cycle-3/clean-clone-verify.txt`。
  5. **状态更新**：已在设计文档 `docs/layout-facade-and-parity/layout-facade-and-parity.md` 将 `M-03` 标为 `待审`，未改动 `docs/layout/layout.md` 与 `.deps/delta`，文档与证据检查点已提交并推送至 `origin layout-facade-and-parity`。
- **实际投入**：墙钟约 `3 分钟`（符合预计 `3–4 分钟`），硬预算消耗 `0 美元`。
- **对照预期的完成情况**：
  - 预期 1（PR `layout-facade-and-parity` 状态为 `MERGED` 且 `mergeCommit` 为双父普通合并提交，`origin/main` 包含完整 Q-07 实现与全部门禁测试）：**已达成**（PR #7 已 `MERGED`，`mergeCommit` `3dbf0b508af52fd1db133dd6d6e951f21e11f891` 为双父提交 `60ad0db` + `a7beab8`）。
  - 预期 2（`origin/main` 独立临时干净克隆全量 debug、`--release` 与静态检查全绿）：**自查已全部通过**，待 Cycle 3 验收者独立复验并退休 `R-05`。
  - 预期 3（完成 `origin/main` 干净克隆自查、留证于 `docs/layout-facade-and-parity/evidence/cycle-3/`、推送检查点并将 `M-03` 标为 `待审`）：**已达成**。
- **进度量的本步值及来源**：`remaining-milestones(down)` 当前仍为 `1`（来源于状态头；`M-03` 已标 `待审`，待 Cycle 3 验收者独立复验后推进为 `0` 并置终态 `已完成`）。
- **下一步提案及理由**：交由 Cycle 3 独立验收者在最新 `origin/main`（`3dbf0b5`）全新临时干净克隆上独立执行 `C-01`、`C-02`（debug 与三后端 `--release`）与 `C-03` 全量终验；若全部通过，则退休 `R-05`、将 `M-03` 标为 `已完成` 并将任务置为 `已完成` 交主 agent 执行终态记录合入与队列接力。
- **复评或换量提案**：无。
- **向主 agent 提过的问题及得到的回答**：无。
