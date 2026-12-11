# 验收记录：layout-arena-tree

## 未闭合缺陷

无（当前进入里程碑 `M-03`；前序里程碑 `M-02` 的唯一阻塞缺陷 `DEF-02` 已于提交 `7f1aec3d39037d5c8473e6e2a8d65182ed154e25` 彻底闭合并通过 Cycle 4 独立干净克隆全量复验，`M-02` 已标为 `已完成`，`R-04` 已退休）。

## 根因与范围

- **Cycle 4 独立干净克隆复验结果（提交 `7f1aec3d39037d5c8473e6e2a8d65182ed154e25`）**：
  - 核对 `git diff --name-only 7f1aec3..ecf8fe2` 确认 `HEAD` 相对最后代码提交仅含 `docs/layout-arena-tree/` 文档与证据；
  - 干净克隆上 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 `84/84` 通过、零警告、`.mbti` 零漂移；
  - 静态隔离门禁全绿：`src/tree/` 零 `extern`、`git diff --name-only ec7f8eb..7f1aec3` 与 `ec7f8eb..ecf8fe2` 严格限于 `src/tree/` 与 `docs/layout-arena-tree/`、`src/tree/moon.pkg` 仅依赖 `fluxionlab/delta` / `geom` / `style` / `text`、只读上游 `/Users/draco/Work/fluxionlab/delta` 工作区零改动；
  - 独立复核先红证据：在临时克隆检出修前提交 `6847c97` 并套用 `7f1aec3` 的 `src/tree/engine_test.mbt`，实测 `4/4` 组 `DEF-02` 新测试均以 `0 != 1` 失败（`Total tests: 30, passed: 26, failed: 4`）；
  - 独立对抗探针：在 `7f1aec3` 干净克隆新增 8 组对抗测试（`two_pass=true` 下干净外层边界被 `root` 在 `1.5x` 平移 + 深层边界标脏、`1.0 -> 1.5` 并发切缩放 + 干净中间容器下脏边界、同帧父 `AlignItems::Baseline` 令边界失格向上提升、高分屏 `1.5x` 放大切根平移与缩小时切根并发内层边界变脏、`RelayoutBoundary` 文本叶自编辑/`clear_text`/`set_text`/转容器生命周期、不相交切根丢弃旧根脏边界与切回恢复、`None` 位移后内层编辑再切 `1.5x` 零求解器调用、同干净 `mid` 下双兄弟边界并发标脏 + 外层 `1.5x` 平移），三后端 `38/38` 全部通过且冷暖逐字段一致、三重诊断归零。
  - 完整证据：`docs/layout-arena-tree/evidence/cycle-4/acceptor-verify.txt`。
- **`DEF-02` 闭合核对**：
  - 根因（`状态模型缺维度` · `src/tree`）：已将 `need_full_root_solve` 与 `dirty_roots` 统一为按深度由浅入深求解、以 `last_solved_frame` 去重跳过已被祖先穿透求解的子边界、以 `last_committed_frame` 保证每节点单帧至多发射一次 `Upsert` 并通过自顶向下 `compute_parent_origin_idx` 计算精确累积父原点；经全部 5 组原复现、扩展三层嵌套测试与 8 组独立对抗探针验证彻底闭合，无同类残留。
- **已完成里程碑非回归核验**：`M-01` 全部 14 组测试随 `bash scripts/ci.sh` 在三后端 `84/84` 中全量通过，零退化。

## 下一步要达成的结果

- **所属里程碑与步**：`M-03 Step 1`（合并最新 `origin/main`、经 PR 合入 `main` 并交付干净克隆终验；退休 `R-05`）。
- **要成立的不变量**：
  1. **普通合并最新 `origin/main`（禁止 rebase）**：在分支 `layout-arena-tree` 上执行 `git fetch origin && git merge --no-edit origin/main`（若遇共享台账或清单冲突按仓库规则取并集解决；严禁 `git rebase`）。
  2. **合并后全量门禁全绿且强隔离零越界**：合并后运行 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 100% 通过、零警告、`.mbti` 零漂移；`src/tree/` 零 `extern`；只读上游 `.deps/delta` 零改动；合并提交相对其第一父提交（`<merge_commit>^1..<merge_commit>`）的变更路径严格限于 `src/tree/` 与 `docs/layout-arena-tree/`，严禁触碰根包 `src/`、其它子包（`geom`/`style`/`text`/`wire`）、`moon.mod`、`scripts/`、`README.mbt.md` 或主仓队列文件。
  3. **PR 正式合入 `main`**：推送 `origin layout-arena-tree`，执行 `gh pr create --base main --head layout-arena-tree --fill` 与 `gh pr merge layout-arena-tree --merge`（以本机 `bash scripts/ci.sh` 全绿为准，不阻塞等待远程云端 runner），确认 PR 状态为 `MERGED` 且 `origin/main` 包含完整合并提交。
  4. **独立干净克隆自查通过**：在临时干净克隆的 `origin/main`（设置 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）上自查运行 `bash scripts/ci.sh`、零 `extern` 与 `<merge_commit>^1..<merge_commit>` 路径隔离校验，确认全部通过后清理临时克隆目录。
- **输入范围**：
  - `origin/main` 最新提交、分支 `layout-arena-tree` 全部已交付成果（`src/tree/` 与 `docs/layout-arena-tree/`）、GitHub PR 合入记录与 `origin/main` 临时干净克隆。
- **判定标准与完成条件**：
  - 本地合并后 `bash scripts/ci.sh` 退出码 `0`（三后端零警告全绿），证据留存至 `docs/layout-arena-tree/evidence/cycle-5/`；
  - GitHub PR 已创建并成功合入 `main`（记录 PR 编号、URL 与 `merge_commit` SHA）；
  - 合并提交 `<merge_commit>^1..<merge_commit>` 路径隔离校验通过（仅 `src/tree/` 与 `docs/layout-arena-tree/`），`src/tree/` 零 `extern`，`.deps/delta` 零改动；
  - 将 `M-03` 标为 `待审`，更新「工作者提案」与 `retro.md` 后提交检查点并推送至 `origin layout-arena-tree`（供 Cycle 5 验收者在 `origin/main` 独立干净克隆终验 `C-03`、`R-05` 及全任务最终核验）。
- **下一圈（Cycle 5）可二元判定的预期**：
  1. **推进预期 1**：`layout-arena-tree` 普通合并最新 `origin/main` 后经 GitHub PR 正式合入 `main`（`MERGED`），合并提交 `<merge_commit>^1..<merge_commit>` 严格零越界、`src/tree/` 零 `extern`、`.deps/delta` 零改动。
  2. **推进预期 2**：Cycle 5 验收者在 `origin/main` 临时干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）独立运行 `bash scripts/ci.sh` 三后端零警告全绿通过，退休 `R-05`、将 `M-03` 标为 `已完成`（`milestones: 3/3`、`risks: 5/5`、`remaining-milestones` 归 `0`），并完成全任务最终核验进入 `status: 已完成`。
  3. **预计投入**：工作者约 `2–4 分钟`，Cycle 5 验收者 `origin/main` 干净克隆终验约 `2–3 分钟`。

## 门禁

- **当前应红（本步完成前尚未满足）**：`origin/main` 尚不包含 `src/tree/` 与本分支 PR 合并提交。
- **完成应绿（`M-03` 标 `待审` 及终验时须全绿）**：
  ```bash
  # 在合并后分支及 origin/main 临时干净克隆（DELTA_DIR=/Users/draco/Work/fluxionlab/delta）执行
  bash scripts/ci.sh
  ! grep -rnE '\bextern\b' src/tree
  git diff --name-only <merge_commit>^1..<merge_commit> | grep -vE '^(src/tree/|docs/layout-arena-tree/)' && exit 1 || true
  ```
- **不得退化**：全仓全部 `84+` 测试（含上游 `main` 可能新增的并行子包测试）在 `native` / `js` / `wasm-gc` 三后端全部零警告通过，`.deps/delta` 零改动。

## 工作者提案

- **本步做了什么（`M-03 Step 1`）**：
  1. 提交 Cycle 4 验收与 Cycle 5 派发落盘文档（`e9a77dcfcbdf91ad59946932efa56ec6a5b35770`），随后执行 `git fetch origin && git merge --no-edit origin/main`（`origin/main` 为 `ec7f8eb6e86c79c781b907deb2768cb17307bcc0`，普通合并无冲突、无 rebase）。
  2. 在合并后的分支运行全量本地门禁 `bash scripts/ci.sh`（`native` / `js` / `wasm-gc` 三后端全部 `84/84` 通过、零警告、`.mbti` 零漂移）及静态边界检查（`src/tree/` 零 `extern`、`origin/main..HEAD` 严格限于 `src/tree/` 与 `docs/layout-arena-tree/`、`src/tree/moon.pkg` 仅依赖 4 个允许包、只读上游 `/Users/draco/Work/fluxionlab/delta` 零改动），记录证据至 `docs/layout-arena-tree/evidence/cycle-5/{ci.txt,static-checks.txt}` 并提交检查点（`cf150b02e5f06dcc0bb653ce41d3eb22b5f773ea`）。
  3. 推送 `origin layout-arena-tree`，执行 `gh pr create --base main --head layout-arena-tree --fill` 与 `gh pr merge layout-arena-tree --merge`，PR `#4`（`https://github.com/fluxionlab/layout/pull/4`）已正式合入 `main`（状态 `MERGED`，`mergeCommit`: `81682cdd67f30470cf544bef50aac2f3c5f5b82c`，双父提交为 `ec7f8eb6e86c79c781b907deb2768cb17307bcc0` 与 `cf150b02e5f06dcc0bb653ce41d3eb22b5f773ea`）。
  4. 执行 `git fetch origin` 确认 `origin/main` 指向 `81682cdd67f30470cf544bef50aac2f3c5f5b82c`，在独立临时干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）上自查运行 `bash scripts/ci.sh`（三后端 `84/84` 全绿零警告）、`! grep -rnE '\bextern\b' src/tree`（`0` 处）、`git diff --name-only 81682cdd67f30470cf544bef50aac2f3c5f5b82c^1..81682cdd67f30470cf544bef50aac2f3c5f5b82c`（严格限于 `src/tree/` 与 `docs/layout-arena-tree/`）及 `.deps/delta` 零改动校验，全部通过并已清理临时克隆目录；完整自查输出留存至 `docs/layout-arena-tree/evidence/cycle-5/pr-merge-verify.txt`。
  5. 将 `M-03` 标为 `待审`，提交检查点并推送至 `origin layout-arena-tree`。
- **实际投入**：活动墙钟约 `2.5 分钟`，付费验证用量 `0 美元`（执行环境不报告 token/费用，记为「无」）。
- **对照预期的完成情况**：
  - 不变量 1（普通合并最新 `origin/main`，禁止 rebase）：已完成，无冲突无 rebase；
  - 不变量 2（合并后全量门禁全绿且强隔离零越界）：`bash scripts/ci.sh` 三后端 `84/84` 零警告通过、`src/tree/` 零 `extern`、`.deps/delta` 零改动、合并提交 `<merge_commit>^1..<merge_commit>` 严格限于 `src/tree/` 与 `docs/layout-arena-tree/`；
  - 不变量 3（PR 正式合入 `main`）：PR `#4`（`https://github.com/fluxionlab/layout/pull/4`）状态 `MERGED`，`mergeCommit` 为 `81682cdd67f30470cf544bef50aac2f3c5f5b82c`；
  - 不变量 4（独立干净克隆自查通过并清理）：已在临时干净克隆的 `origin/main` 全部通过并已清理临时目录。
  - 注：最终判定由 Cycle 5 独立验收者作出。
- **进度量的本步值及来源**：`remaining-milestones(down)` 当前仍为 `1`（状态头待 Cycle 5 验收者终验 `M-03` 后更新；若验收通过将归 `0`），来源：`docs/layout-arena-tree/layout-arena-tree.md` 状态头及 `docs/layout-arena-tree/evidence/cycle-5/pr-merge-verify.txt`。
- **下一步提案及理由**：建议 Cycle 5 验收者在 `origin/main`（`81682cdd67f30470cf544bef50aac2f3c5f5b82c`）临时干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）独立复验 `bash scripts/ci.sh`、零 `extern`、合并提交路径隔离与 `.deps/delta` 零改动；若全部通过，退休 `R-05`、将 `M-03` 标为 `已完成`（`milestones: 3/3`、`risks: 5/5`、`remaining-milestones` 归 `0`）并按全任务终验进入 `status: 已完成`。
- **复评或换量提案**：无。
- **向主 agent 提过的问题及得到的回答**：无。
