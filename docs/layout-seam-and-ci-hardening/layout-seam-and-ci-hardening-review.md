# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| N-01 | d0 | note | D-01 | moon test 将 skipping path 输出至 stderr（d0 评审实测确认），实现 scripts/ci.sh 捕获输出断言时须合并 2>&1 并保证 moon test 非零退出不被管道吞掉。 | note | |
| N-02 | d0 | note | D-05 | scripts/ci.sh 内置 ensure-deps.sh 4 场景临时目录自测中，非 DELTA_DIR 场景须以 env -u DELTA_DIR 执行，避免调用者环境中的 DELTA_DIR 干扰测试；路径断言需兼容 macOS /var 到 /private/var 解析。 | note | |
| N-03 | d0 | note | D-06 | D-06 引用的 scripts/update-mbti.sh 兼容性实验输出未落盘至 evidence/d0/；独立评审已在临时克隆复跑验证 EXIT=0、SYMLINK_INTACT=YES、FMT_CHECK_EXIT=0，结论成立。 | note | |
| N-04 | d0 | note | M-02 | M-02 验收命令 git merge-base --is-ancestor layout-seam-and-ci-hardening origin/main 若在 gh pr merge 后追加了纯文档检查点提交则会返回非零；M-02 验收应针对 PR headRefOid 或校验非 docs/layout-seam-and-ci-hardening/ 差异为空。 | note | |


## d0 · 首次立项评审结论：通过

- **评审条件核验**：
  1. **无未反驳阻塞问题**：核验 `D-01..D-06`、`R-01..R-03`、`C-01..C-03` 与 `M-01..M-02`，无阻塞问题；记录 4 条非阻塞注意事项（`N-01..N-04`）。
  2. **核心目标契约与编号要求完备**：核心目标 1、2、3 分别对应 `C-01`、`C-02`、`C-03`，字段齐全，残余容忍均为 `0`（与 Task「价值判断」一致）；`REQ-01..REQ-06` 均写明确立方式，文件修改边界严格落在 Task 允许范围内。
  3. **真实切片运行与估算**：`C-01..C-03` 均已在 `d0` 真实切片上运行并记录计数与单位成本；`C = 3` 基于实测 `bash scripts/ci.sh`（`3.84s`）及明确假设给出，硬预算（`0 美元`）与估算分离。
  4. **风险与首里程碑竖切**：`R-01`、`R-02` 已在立项期通过真实实验退休，`R-03`（远端双平台 CI）在 `M-02` 消除并有失败排查分支；`M-01` 为端到端可运行、可验收的竖切片。
- **独立评审亲自复核的实测证据**：
  - 核对仓库基线 `HEAD = 7467dbdef280e34346c05edfedc44619750ad272`、`.deps/delta -> /Users/draco/Work/fluxionlab/delta`（`7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e`）、`moonc v1.0.0-rc2+ca74ebe6d` 及 `/Users/draco/Work/fluxionlab/headless/main/.github/workflows/ci.yml` 原文，与设计陈述完全一致。
  - 在临时干净克隆独立验证：
    - `D-01`：`moon test --deny-warn` 支持 `-d/--deny-warn`；`skipping path` 输出到 `stderr`；向 `src/README.mbt.md` 注入未使用变量警告时 `moon check --deny-warn --target native ./src` 准确报错（退出码 `1`）。
    - `D-02`：改写 `README.mbt.md` 第 4 步断言（`prev_shape` 退役 + `next_shape` 活跃 + `active_shaped_count() == engine.diagnostics().active_shaped_texts`）并格式化后，`moon test --deny-warn --target native -v ./src` 运行 `README.mbt.md:14` 并 `26/26` 通过。
    - `D-03`：在 `src/geom/ids.mbt` 新增三个 `ShapedTextId` 方法后，`moon check --deny-warn` 在 `native` / `js` / `wasm-gc` 三后端全部零警告通过。
    - `D-06`：在存在 `src/README.mbt.md -> ../README.mbt.md` 软链时运行 `bash scripts/update-mbti.sh`，确认 `EXIT=0`、`SYMLINK_INTACT=YES`、`moon fmt --check ./src` 退出码 `0`。
- **状态更新**：`status` 置为 `实现中`，`next-step` 置为 `M-01/S-01`，已在验收记录写明 `M-01/S-01` 的预期、完成条件与预计投入。
