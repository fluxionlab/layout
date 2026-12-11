# 运行记录：layout-binary-wire

<!-- generated-by: orchestrated-task | template-sha256: 3fd969da1032 | generated-at: 2026-12-11 -->

本任务属于队列 `/Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md`。主 agent 在任何终止出口（状态头 status 为 已完成、停止尝试、不可实现 或 协议失败）向用户报告之后，使用 `/Users/draco/Work/fluxionlab/layout/main/prompt/skill/new-antigravity-session.md` 中的方法启动一个新的 chat（执行 `bash /Users/draco/Work/fluxionlab/layout/main/prompt/skill/new_antigravity_session.sh -w /Users/draco/Work/fluxionlab/layout/main --model gemini-4-neon-high "Please execute /Users/draco/Work/fluxionlab/layout/main/docs/layout/layout.md"`），只要启动并确认输出 conversationId 就可以结束，不要自己执行队列文档。主会话中断后恢复的主 agent 到终态时同样执行本条。

---

## d0 · 主 agent（首次立项）

- **模型与强度**：Gemini 4 Neon / High
- **结论**：完成需求调研、`docs/layout-binary-wire/layout-binary-wire-task.md` 生成、基线门禁实测、立项最小验证实验（退休 `R-01`、`R-02`）与七部分设计文档 `docs/layout-binary-wire/layout-binary-wire.md` 起草；通过 runner 初始化状态头（`status: 立项中`、`design-round: 0/3`、`cycle: 0/3`、`milestones: 0/2`、`risks: 2/3`、`progress: remaining-milestones(down): 2`、`reentries: 0`、`next-step: 待评审`），现派发独立评审（进入方式：首次立项的评审）。
- **上一轮预期核对**：无（首轮立项）。
- **本轮预期与预计投入**：
  - 预期 1：独立评审在亲自核验 `evidence/d0/baseline-ci.txt`、`evidence/d0/wire-primitives-exp.txt` 与 `src/geom/` 源码后，确认评审四条件成立（无未反驳阻塞问题），或指出需修订的具体阻塞项并登记到账本；
  - 预计投入：独立评审约 `2–3` 分钟。
- **偏离说明**：无（执行环境为 Antigravity，使用 `invoke_subagent` `TypeName: "self"`, `Model: "inherit"` 派发独立上下文子 agent，token/费用不向主 agent 暴露，统一记「无」）。
- **证据位置**：`docs/layout-binary-wire/layout-binary-wire-task.md`、`docs/layout-binary-wire/layout-binary-wire.md`、`docs/layout-binary-wire/evidence/d0/baseline-ci.txt`、`docs/layout-binary-wire/evidence/d0/wire-primitives-exp.txt`。
- **本轮用量**：无
- **活动墙钟**：约 4 分钟
- **下一步**：派发独立评审（进入方式：首次立项的评审）。

---

## d0 · 独立评审（首次立项的评审）

- **模型与强度**：Gemini 4 Neon / High
- **结论**：`通过`（0 项阻塞问题，登记 3 项非阻塞注意事项 `N-01..N-03`；4 项评审条件全部满足；状态头已更新为 `status: 实现中`、`next-step: M-01 / Step 1`，验收记录已初始化）。
- **上一轮预期核对**：
  - 预期 1（独立评审核验 `evidence/d0/baseline-ci.txt`、`evidence/d0/wire-primitives-exp.txt` 与 `src/geom/` 源码后确认四条件成立或登记阻塞项）：**命中**（亲自复跑 `bash scripts/ci.sh` 25/25 通过，并在临时 MoonBit 1.0 模块三后端独立复验 IEEE-754 次正规数/大坐标逐比特往返、原始 `UInt64` 非有限掩码、`Int64` 溢出、`Bytes::from_array` 独立拷贝、`priv trait ByteSource` 与 `pub suberror WireError` 只读封装；证据：`docs/layout-binary-wire/evidence/d0/review-d0-verify.txt`）。
  - 预期 2（预计投入独立评审约 `2–3` 分钟）：**命中**（实际约 3 分钟）。
- **本轮预期与预计投入**：
  - 预期 1：`M-01 / Step 1` 工作者交付 `src/wire/` 全部源码、`src/wire/pkg.generated.mbti` 与白盒/黑盒测试矩阵并提交推送至 `origin layout-binary-wire`，验收者在干净克隆上运行 `bash scripts/ci.sh` 三后端零警告 100% 通过；
  - 预期 2：白盒/黑盒测试覆盖 `M-01` 全部不变量与完成条件（全字段 `% 8 == 0` 断言、15 浮点槽位 NaN/Inf 拦截、1,000 帧稳态零重分配正负对照、无临时分拣数组且编解码各仅一核），路径变更严格限于 `src/wire/` 与 `docs/layout-binary-wire/` 且零 `extern "`；
  - 预期 3：风险 `R-03` 在三后端实测退休，里程碑 `M-01` 经 Cycle 1 独立验收达到 `已完成`；
  - 预计投入：工作者 `M-01 / Step 1` 约 `4–6` 分钟，验收者 Cycle 1 约 `2–3` 分钟。
- **偏离说明**：无。
- **证据位置**：`docs/layout-binary-wire/layout-binary-wire-review.md`、`docs/layout-binary-wire/layout-binary-wire-acceptance.md`、`docs/layout-binary-wire/evidence/d0/review-d0-verify.txt`。
- **本轮用量**：无
- **活动墙钟**：约 3 分钟
- **下一步**：主 agent 进入「派发一步」，派发工作者执行 `M-01 / Step 1`。

---

## Cycle 1 派发前 · 主 agent

- **模型与强度**：Gemini 4 Neon / High
- **结论**：收到 `d0` 独立评审结论 `通过`（0 项阻塞问题，状态头已为 `status: 实现中`、`next-step: M-01 / Step 1`），核对状态头与验收记录「下一步要达成的结果」完全一致，现派发工作者（模型 Gemini 4 Neon / High）执行 `M-01 / Step 1`。
- **上一轮预期核对**：`d0` 预期由独立评审核对全部命中（证据：`docs/layout-binary-wire/evidence/d0/review-d0-verify.txt`）。
- **本轮预期与预计投入**：按验收记录，预计工作者约 `4–6` 分钟完成 `M-01 / Step 1` 检查点提交、推送与提案。
- **偏离说明**：无。
- **证据位置**：`docs/layout-binary-wire/layout-binary-wire-review.md`、`docs/layout-binary-wire/layout-binary-wire-acceptance.md`。
- **本轮用量**：无
- **活动墙钟**：< 1 分钟
- **下一步**：等待工作者完成 `M-01 / Step 1`（或回复其提问）。

---

## Cycle 1 · 工作者（M-01 / Step 1）

- **模型与强度**：Gemini 4 Neon / High
- **结论**：完成 `M-01 / Step 1` 全部实现、`.mbti` 生成、白盒与黑盒测试矩阵、变异自查、全量三后端门禁与检查点推送；标 `M-01` 为 `待审`，移交 Cycle 1 独立验收者核验。
- **上一轮预期核对**：本角色为工作者，不自行裁定预期命中，留待 Cycle 1 独立验收者按干净克隆实测核对。
- **本轮预期与预计投入**：
  - 预期 1：验收者在干净克隆上复跑 `bash scripts/ci.sh` 三后端全部 `34/34` 通过且 0 警告，核验路径隔离与零 `extern "`；
  - 预期 2：验收者确认 `M-01` 全部 5 项不变量、4 项量反映不了的完成条件与风险 `R-03` 退休成立，接受提案并推进至 `M-02 / Step 1`；
  - 预计投入：验收者 Cycle 1 约 `2–3` 分钟。
- **偏离说明**：无（完整落地 `D-01..D-04`，并采纳 `d0` 评审注意事项 `N-01..N-03`：`decode_header*` 仅验 16 字节帧头并对称提供 `decode_header_array_view`、显式验证 `WireEncoder::encode_to_bytes`/`to_bytes` 快照独立性、显式验证线缆 `-0.0` 归一为 `+0.0` 且不误报 `NegativeDimension`）。
- **证据位置**：代码检查点 `2db39cbbb712a38b6cc3d86bb4209a9101eff9f4`、`docs/layout-binary-wire/evidence/cycle-1/m01-step1-ci.txt`、`docs/layout-binary-wire/layout-binary-wire-acceptance.md`（「工作者提案」段）。
- **本轮用量**：无
- **活动墙钟**：约 4 分钟
- **下一步**：提交文档记录并推送 `origin layout-binary-wire`，由主 agent 派发 Cycle 1 独立验收者。

---

## Cycle 1 派发验收者前 · 主 agent

- **模型与强度**：Gemini 4 Neon / High
- **结论**：核对工作者已完成 `M-01 / Step 1` 检查点提交与推送（`2db39cb`、`fbbcd07`）并写入「工作者提案」，工作区干净，现派发 Cycle 1 独立验收者（模型 Gemini 4 Neon / High）。
- **上一轮预期核对**：无（由独立验收者核对本圈预期）。
- **本轮预期与预计投入**：预计验收者在干净克隆上完成 Cycle 1 独立复验约 `2–3` 分钟。
- **偏离说明**：无。
- **证据位置**：`docs/layout-binary-wire/layout-binary-wire-acceptance.md`、`docs/layout-binary-wire/evidence/cycle-1/m01-step1-ci.txt`。
- **本轮用量**：无
- **活动墙钟**：< 1 分钟
- **下一步**：等待 Cycle 1 验收者返回结论。

---

## Cycle 1 · 验收者

- **模型与强度**：Gemini 4 Neon / High
- **结论**：`接受`（`M-01` 标记为 `已完成`，`R-03` 标记为 `已退休`，实现缺陷 `0`、验证缺口 `0`；进度量 `remaining-milestones(down)` 记为 `1`，`cycle` 推进至 `1/3`，`current-milestone` 切换为 `M-02`，`next-step` 设为 `M-02 / Step 1`）。
- **上一轮预期核对**：
  - 预期 1（`src/wire/` 源码、`.mbti` 与测试矩阵提交推送至 `origin layout-binary-wire`，干净克隆运行 `bash scripts/ci.sh` 三后端零警告 100% 通过且既有 `25` 项零退化）：**命中**（独立干净克隆 `fbbcd07` 运行 `bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 均 `34/34` 通过、0 警告、`.mbti` 零漂移、`.deps/delta` 零改动，证据：`docs/layout-binary-wire/evidence/cycle-1/acceptance-c1-verify.txt`）。
  - 预期 2（满足 `M-01` 全部 5 项不变量与 4 项量反映不了的完成条件、路径变更严格限于 `src/wire/` 与 `docs/layout-binary-wire/` 且零 `extern "`）：**命中**（经源码逐行审查、路径隔离与依赖检查、三后端额外对抗性边界测试、`WireError` 外部伪造封装拒绝探针 Error `[4036]` 及 3 组故障注入变异测试全部转红核验成立，证据：`docs/layout-binary-wire/evidence/cycle-1/acceptance-c1-verify.txt`）。
  - 预期 3（风险 `R-03` 在三后端实测退休，`M-01` 达到 `已完成`）：**命中**（`priv trait ByteSource` 零副本共享解码核与 1,000 帧稳态零重分配 `WireEncoder` 三后端实测全绿，`R-03` 退休、`risks` 达 `3/3`；估算核对：工作者实际 `4` 分钟、验收者实际约 `3` 分钟，均命中 `4–6` / `2–3` 分钟预期且 `M-01` 1 圈收敛）。
- **本轮预期与预计投入**：
  - 预期 1：`M-02 / Step 1` 同步最新 `origin/main`（`merge` 非 `rebase`）、本地全量 `bash scripts/ci.sh` 通过并经 GitHub PR 将 `layout-binary-wire` 合入 `main`（`gh pr view` 为 `MERGED`）；
  - 预期 2：Cycle 2 验收者在临时目录干净克隆 `origin/main` 运行 `bash scripts/ci.sh` 三后端零警告 100% 通过；
  - 预期 3：`<merge_commit>^1..<merge_commit>` 严格仅含 `src/wire/` 与 `docs/layout-binary-wire/`，零 `extern "`、`.deps/delta` 零改动，`M-02` 达到 `已完成` 且任务状态头转入 `已完成`；
  - 预计投入：工作者 `M-02 / Step 1` 约 `3–4` 分钟，验收者 Cycle 2 约 `2–3` 分钟。
- **偏离说明**：无（核对工作者与 `d0` 独立评审记录亦无偏离）。
- **证据位置**：`docs/layout-binary-wire/evidence/cycle-1/acceptance-c1-verify.txt`、`docs/layout-binary-wire/layout-binary-wire.md`、`docs/layout-binary-wire/layout-binary-wire-acceptance.md`。
- **本轮用量**：无
- **活动墙钟**：约 3 分钟
- **下一步**：主 agent 派发新工作者执行 `M-02 / Step 1`。

---

## Cycle 2 派发前 · 主 agent

- **模型与强度**：Gemini 4 Neon / High
- **结论**：收到 Cycle 1 验收结论 `接受`（`M-01` 已完成、`R-03` 已退休、`milestones: 1/2`、`risks: 3/3`、`cycle: 1/3`、`progress: remaining-milestones(down): 2, 1`），核对状态头与验收记录「下一步要达成的结果」完全一致，现派发新工作者（模型 Gemini 4 Neon / High）执行 `M-02 / Step 1`。
- **上一轮预期核对**：Cycle 1 全部预期由独立验收者核对命中（证据：`docs/layout-binary-wire/evidence/cycle-1/acceptance-c1-verify.txt`）。
- **本轮预期与预计投入**：按验收记录，预计工作者约 `3–4` 分钟完成 `M-02 / Step 1`（合并 `origin/main`、本地全量门禁、PR 合入 `main`、干净克隆自查与检查点提交）。
- **偏离说明**：无。
- **证据位置**：`docs/layout-binary-wire/layout-binary-wire-acceptance.md`、`docs/layout-binary-wire/evidence/cycle-1/acceptance-c1-verify.txt`。
- **本轮用量**：无
- **活动墙钟**：< 1 分钟
- **下一步**：等待工作者完成 `M-02 / Step 1`（或回复其提问）。

---

## Cycle 2 · 工作者（M-02 / Step 1）

- **模型与强度**：Gemini 4 Neon / High
- **结论**：完成 `M-02 / Step 1` 全部步骤——提交 Cycle 1 验收记录（`c580ae9`）、合并最新 `origin/main`（`merge --no-edit`，无冲突）、通过合入前全量 `bash scripts/ci.sh`（三后端 `34/34`、0 警告、边界干净，提交 `256c0fc`）、推送分支并经 PR #2（`https://github.com/fluxionlab/layout/pull/2`）合入 `main`（`MERGED`，`mergeCommit`: `5abb405717341982cd42834415c4caa05e5b183b`）、完成 `origin/main` 临时干净克隆全量门禁与 `<merge_commit>^1..<merge_commit>` 边界自查；标 `M-02` 为 `待审` 并提交检查点，移交 Cycle 2 独立验收者核验。
- **上一轮预期核对**：本角色为工作者，不自行裁定预期命中，留待 Cycle 2 独立验收者按 `origin/main` 干净克隆实测核对。
- **本轮预期与预计投入**：
  - 预期 1：Cycle 2 独立验收者核验 `gh pr view layout-binary-wire --json state,mergeCommit` 为 `MERGED`（`5abb405717341982cd42834415c4caa05e5b183b`），在独立干净克隆的 `origin/main` 上运行 `bash scripts/ci.sh` 三后端 `34/34` 零警告通过；
  - 预期 2：验收者确认 `<merge_commit>^1..<merge_commit>` 仅含 `src/wire/` 与 `docs/layout-binary-wire/`、零 `extern "`、`.deps/delta` 零改动，标 `M-02` 为 `已完成` 并将任务状态头转入 `已完成`；
  - 预计投入：验收者 Cycle 2 约 `2–3` 分钟。
- **偏离说明**：无。
- **证据位置**：PR #2 `5abb405717341982cd42834415c4caa05e5b183b`、`docs/layout-binary-wire/evidence/cycle-2/m02-premerge-ci.txt`、`docs/layout-binary-wire/evidence/cycle-2/m02-clean-clone-verify.txt`、`docs/layout-binary-wire/layout-binary-wire-acceptance.md`（「工作者提案」段）。
- **本轮用量**：无
- **活动墙钟**：约 3 分钟
- **下一步**：提交本步文档与证据检查点，由主 agent 派发 Cycle 2 独立验收者。

---

## Cycle 2 派发验收者前 · 主 agent

- **模型与强度**：Gemini 4 Neon / High
- **结论**：核对工作者已完成 `M-02 / Step 1` 检查点提交与推送（`c580ae9`、`256c0fc`、`17feba9`）、PR #2 合入 `main`（`5abb405717341982cd42834415c4caa05e5b183b`）并写入「工作者提案」，工作区干净，现派发 Cycle 2 独立验收者（模型 Gemini 4 Neon / High）。
- **上一轮预期核对**：无（由独立验收者核对本圈预期）。
- **本轮预期与预计投入**：预计验收者在 `origin/main` 干净克隆上完成 Cycle 2 独立终验约 `2–3` 分钟。
- **偏离说明**：无。
- **证据位置**：`docs/layout-binary-wire/layout-binary-wire-acceptance.md`、`docs/layout-binary-wire/evidence/cycle-2/`。
- **本轮用量**：无
- **活动墙钟**：< 1 分钟
- **下一步**：等待 Cycle 2 验收者返回最终结论。

---

## Cycle 2 · 验收者

- **模型与强度**：Gemini 4 Neon / High
- **结论**：`已完成`（`M-02` 标记为 `已完成`，`milestones: 2/2`，`risks: 3/3`，实现缺陷 `0`、验证缺口 `0`；进度量 `remaining-milestones(down)` 记为 `0`，`cycle` 推进至 `2/3`，`status` 设为 `已完成`，`next-step` 设为 `无（任务已完成）`）。
- **上一轮预期核对**：
  - 预期 1（`gh pr view layout-binary-wire --json state,mergeCommit` 显示 PR 已 `MERGED` 且 `origin/main` 包含 `src/wire/` 全部代码与 `.mbti`）：**命中**（独立查询确认 PR #2 `https://github.com/fluxionlab/layout/pull/2` 状态为 `MERGED`，`mergeCommit`: `5abb405717341982cd42834415c4caa05e5b183b`，双亲本合并提交 `dda0143` + `256c0fc`；干净克隆 `origin/main` 与当前分支 `src/wire/` 经 `diff -ru` 逐字节完全一致，含全部源码、测试与 `pkg.generated.mbti`；证据：`docs/layout-binary-wire/evidence/cycle-2/acceptance-c2-verify.txt`）。
  - 预期 2（Cycle 2 独立验收者在临时目录干净克隆 `origin/main` 运行 `bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 三后端零警告 100% 通过）：**命中**（独立临时干净克隆 `origin/main` 运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 退出码 `0`，`moon fmt --check` 通过、`.mbti` 零漂移、`moon check --deny-warn` 三后端 0 警告、`native`/`js`/`wasm-gc` 全量 `34/34` 通过，且 `moon test -v src/wire` 三后端均 `9/9` 通过；证据：`docs/layout-binary-wire/evidence/cycle-2/acceptance-c2-verify.txt`）。
  - 预期 3（`<merge_commit>^1..<merge_commit>` 路径隔离检查仅含 `src/wire/` 与 `docs/layout-binary-wire/`，零 `extern "`、`.deps/delta` 零改动，全部风险 `3/3` 已退休，`M-02` 达到 `已完成` 且任务状态头转入 `已完成`）：**命中**（`git diff --name-only 5abb405^1..5abb405` 全部 19 个文件均在 `src/wire/` 与 `docs/layout-binary-wire/` 内，`grep -rn 'extern "' src/wire/` 为 0 匹配，`src/wire/moon.pkg` 仅导入 `"fluxionlab/layout/geom"`，上游 `/Users/draco/Work/fluxionlab/delta` 工作区干净，`origin/main..HEAD` 仅含 4 个 `docs/layout-binary-wire/` 文档/证据文件；终态全量核验覆盖全部核心目标 1–3、契约 `C-01..C-03`、编号要求 `REQ-01..REQ-06` 与风险 `R-01..R-03` 全部通过；估算核对：工作者实际约 `3` 分钟命中 `3–4` 分钟，验收者实际约 `2` 分钟命中 `2–3` 分钟）。
- **本轮预期与预计投入**：无（任务已达到 `已完成` 终态）。
- **偏离说明**：无（核对 Cycle 2 工作者记录亦无偏离）。
- **证据位置**：`docs/layout-binary-wire/evidence/cycle-2/acceptance-c2-verify.txt`、`docs/layout-binary-wire/layout-binary-wire.md`、`docs/layout-binary-wire/layout-binary-wire-acceptance.md`。
- **本轮用量**：无
- **活动墙钟**：约 2 分钟
- **下一步**：交回主 agent 补充 `retro.md` 终止总结、提交并同步 `docs/layout-binary-wire/` 终态记录至 `main`、向用户报告并触发队列接力。

---

## 终态总结 · 主 agent

- **终止状态与原因**：`已完成`——核心目标 1–3、`REQ-01..REQ-06`、验收契约 `C-01..C-03`、风险 `R-01..R-03`（`3/3`）与里程碑 `M-01..M-02`（`2/2`）全部经独立验收通过；PR #2（`https://github.com/fluxionlab/layout/pull/2`，合入提交 `5abb405717341982cd42834415c4caa05e5b183b`）已合入 `main`，且 Cycle 2 独立验收者在 `origin/main` 临时干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）上实测 `bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 三后端全部 `34/34` 通过、0 警告、`.mbti` 零漂移、零越界、`.deps/delta` 零改动。
- **立项轮数、圈数与各里程碑最终状态**：
  - 立项轮数：`design-round: 0/3`（`d0` 首次立项评审一次 `通过`）。
  - 实现圈数：`cycle: 2/3`（预计 `C = 3`，实测 2 圈收敛）。
  - 里程碑最终状态：`M-01` 已完成、`M-02` 已完成。
- **预期核对命中情况**：`d0`（2/2）、Cycle 1（3/3）、Cycle 2（3/3）及各轮投入估算预期全部**命中**（命中率 100%）。
- **账本统计**：阻塞问题 `0` 项；注意事项 `3` 项（`N-01..N-03`，均已在 `M-01 / Step 1` 主动采纳并覆盖测试）；驳回 `0` 项；转换为风险 `0` 项。
- **再入次数与原因**：`0` 次（`reentries: 0`）。
- **实现缺陷与验证缺口**：实现缺陷 `0`、验证缺口 `0`、逃逸类别分布：无、复发「机制·模块」与结构性修改：`0`。
- **进度量完整序列**：`remaining-milestones(down): 2, 1, 0`。
- **主干既有缺陷及登记**：无（基线 `dda0143` 三后端 `25/25` 全绿）。
- **编号要求取舍与证据**：无任何核心目标或编号要求放宽或删减，`REQ-01..REQ-06` 全部按原口径达成。注：依据 `D-04`（与 Task 降级分支约定），针对 MoonBit 静态类型系统无函数重载特性，解码入口具名提供 `decode_patches(Bytes)`、`decode_patches_view(BytesView)` 与 `decode_patches_array_view(ArrayView[Byte])`（及对应 `decode_header*`），底层通过私有 `ByteSource` trait 共享唯一解码核（证据：`src/wire/decode.mbt`、`src/wire/pkg.generated.mbti`）。
- **各角色用量合计与实测单位成本**：
  - token / 费用：执行环境不向主 agent 暴露，统一记「无」；付费验证已用量：`0 美元`（硬预算 `0 美元`）。
  - 实测单位墙钟（可供下游任务 `Q-04..Q-07` 估算引用）：
    - 主 agent：首次立项约 `4` 分钟，派发/核对/终态汇总约 `2` 分钟；
    - 独立评审（首次立项 1 次：`d0`）：约 `3` 分钟；
    - 工作者（2 步：`M-01` ~4 分钟、`M-02` ~3 分钟）：**平均每步约 `3.5` 分钟**；
    - 验收者（2 圈：Cycle 1 ~3 分钟、Cycle 2 ~2 分钟）：**平均每圈约 `2.5` 分钟**；
    - 运行期复评次数与圈数之比：`0 / 2 = 0.0`。
- **人工介入次数**：`0` 次。
- **对协议的改进建议**：
  1. 对于独立的二进制协议/数据编码子包，立项期在 `/tmp` 临时独立 MoonBit 模块中验证关键跨后端原语（如 IEEE-754 位模式、错误可见性与 `--deny-warn` 行为）可在一轮内一次性退休主要技术风险，实现 `d0` 一次通过与后续 0 缺陷收敛（证据：`docs/layout-binary-wire/evidence/d0/wire-primitives-exp.txt`、`evidence/d0/review-d0-verify.txt`）。
