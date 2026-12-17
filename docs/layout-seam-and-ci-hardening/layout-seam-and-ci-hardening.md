```text
status: 已完成
design-round: 0/3
cycle: 2/3
current-milestone: M-02
milestones: 2/2
risks: 3/3
progress: merge-gates-remaining(down): 3, 0 || 3, 0
reentries: 0
next-step: 无（全部里程碑已完成、全部风险已退休且全任务终验通过，等待主 agent 写入终态总结、提交落盘并执行队列接力）
```

# 设计文档：补齐 README 文档测试门禁、ShapedTextId 31 位池索引契约与 CI/依赖自愈加固

## 1. 背景与基线

- **起始 Git Revision**：`7467dbdef280e34346c05edfedc44619750ad272`（隔离 worktree `/Users/draco/Work/fluxionlab/layout/layout-seam-and-ci-hardening`，分支 `layout-seam-and-ci-hardening`，从 `main` 切出，立项前工作树干净）。
- **工具链与只读上游依赖**：
  - 本地 MoonBit：`moon 0.1.20261207 (454d7df 2026-12-07)`、`moonc v1.0.0-rc2+ca74ebe6d (2026-12-04)`、`moonrun 0.1.20261207`。
  - `.deps/delta` 指向 `/Users/draco/Work/fluxionlab/delta`，其 `HEAD` 为 `7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e`（与 Q-01 要求锁定的远端 SHA 完全一致）。
  - GitHub CLI (`gh`) 已登录 `sskyy`，具备 `repo` / `read:org` / `gist` 权限。
- **基线门禁实测**（`docs/layout-seam-and-ci-hardening/evidence/d0/baseline-ci.log`）：
  - `bash scripts/ci.sh` 退出码 `0`，耗时 `3.84s`（`native` / `js` / `wasm-gc` 各 `183/183` 通过）。
  - 但在 `moon.mod` 设置 `source = "src"` 的前提下，根路径 `README.mbt.md` 被编译器静默跳过：`skipping path README.mbt.md because it is not a package in the current work context.`（`./src` 仅运行 `25` 个测试，未执行 `README.mbt.md`）。
- **立项期最小验证实验结论**（`evidence/d0/experiments.log`、`experiments-part2.log`、`experiments-part3.log`）：
  1. 在临时干净克隆中建立 `src/README.mbt.md -> ../README.mbt.md` 后，`moon test --target <t> -v ./src` 在 `native` / `js` / `wasm-gc` 均真实发现并执行了 `README.mbt.md:14`（`./src` 测试数从 `25` 增至 `26`），同时暴露出此前被静默跳过掩盖的两处真实漂移：`README.mbt.md` 第 28 行未格式化，以及第 104 行 `assert_eq(measurer.active_shaped_count(), 1)` 实测失败 `2 != 1`（Grid+Flex 对文本节点在探测与终算约束下分别缓存了 2 个新塑形句柄，旧文本句柄已退役）。经 `moon fmt ./src` 格式化并修正第 104 行断言后，`moon fmt --check ./src`、`bash scripts/update-mbti.sh` 均返回 `0` 且保留软链，三后端 `moon test --target <t> -v ./src` 均输出 `[fluxionlab/layout] test README.mbt.md:14 (...) ok` 并 `26/26` 通过。
  2. 在临时克隆的 `src/geom/ids.mbt` 新增 `from_pool_index(Int) -> ShapedTextId`、`to_pool_index(Self) -> Int?`、`is_locus_compatible(Self) -> Bool` 后，`moon info ./src/geom ./src` 在 `src/geom/pkg.generated.mbti` 生成对应 `Int32` 签名（MoonBit 1.0 中 `Int` 与 `Int32` 同一类型），根包已有 `pub using @geom { type ShapedTextId }` 自动向 `@layout.ShapedTextId` 透出全部三个方法，外部黑盒测试直接调用通过。
  3. 构造指向 `*/_build/*` 的 `.deps/delta` 陈旧软链运行现行 `scripts/ensure-deps.sh`，脚本提前早退，软链保持指向陈旧 `_build` 路径未修复，复现 `[Seam-P1-4]`。

## 2. 目标与完成定义

| Task 目标 / 要求 | 对应契约 / 里程碑 | 确立方式 |
|---|---|---|
| 核心目标 1 / `REQ-01`（承重：核心目标 1） | `C-01` / `M-01`, `M-02` | `src/README.mbt.md -> ../README.mbt.md` 入库；`README.mbt.md` 格式化与漂移修复；`scripts/ci.sh` 显式校验一致性并解析三后端 `-v` 测试输出强制断言 `README.mbt.md` 测试已运行通过且无 `skipping path` |
| 核心目标 2 / `REQ-02`, `REQ-03`（承重：核心目标 2） | `C-02` / `M-01`, `M-02` | `src/geom/ids.mbt` 新增三个无损 31 位池索引辅助方法并经根门面可调用；补齐边界单测与 8 字节 wire 兼容性验证；更新 `docs/l2-architecture-and-seam-contract.md` 与 `.mbti` |
| 核心目标 3 / `REQ-04`, `REQ-05`, `REQ-06`（承重：核心目标 3） | `C-03` / `M-01`, `M-02` | 锁定 `.github/workflows/ci.yml` 依赖 SHA、token 回退与 MoonBit 版本；升级 `scripts/ensure-deps.sh` 自愈 `*/_build/*` 软链并在 `scripts/ci.sh` 内置临时目录自测；经 PR + 双平台 CI 全绿合入 `main` 并在 `origin/main` 干净克隆复验 |

**完成定义**：`C-01`、`C-02`、`C-03` 全部通过，风险 `R-01..R-03` 全部退休，里程碑 `M-01` 与 `M-02` 均由验收者标为 `已完成`。

## 3. 决定登记

- **`D-01`：`src/README.mbt.md -> ../README.mbt.md` 符号链接 + `scripts/ci.sh` 显式 doctest 真执行门禁**
  - **结论**：提交符号链接 `src/README.mbt.md -> ../README.mbt.md`（与兄弟仓 `fluxionlab/headless` 一致）；在 `scripts/ci.sh` 中移除传给 `moon check`/`moon test` 的根 `README.mbt.md` 参数，新增校验步骤：① 断言 `src/README.mbt.md` 存在且与根 `README.mbt.md` 字节完全一致（`test -L src/README.mbt.md && test -e src/README.mbt.md && cmp -s README.mbt.md src/README.mbt.md`）；② 在 `native` / `js` / `wasm-gc` 三后端执行 `moon check --deny-warn --target <t> "${PKGS[@]}"` 与 `moon test --deny-warn --target <t> -v "${PKGS[@]}"`，将测试输出暂存并打印，断言存在匹配 `\[fluxionlab/layout\] test README\.mbt\.md:[0-9]+ .* ok` 的通过记录且不存在 `skipping path`。
  - **理由**：`source = "src"` 下只有 `src/` 内的 `README.mbt.md` 会进入根包编译与测试；符号链接保持单一真相源且经 `d0` 实验验证在格式化后与 `moon fmt --check ./src` 完全兼容。
  - **证据位置**：`docs/layout-seam-and-ci-hardening/evidence/d0/experiments-part3.log`。
  - **被否替代方案**：维护 `src/README.mbt.md` 独立副本（存在多副本漂移风险）；直接把 `./src/README.mbt.md` 传给 `moon test`（`d0` 实测 MoonBit 会 canonicalize 软链回仓库根并报错 `Cannot find package to build`）。
  - **返工后果**：若某平台（如 GitHub Actions Ubuntu）`moon test -v` 输出格式略有差异，仅需在 `M-02` 调整 `scripts/ci.sh` 匹配规则，不返工业务代码。

- **`D-02`：修正 `README.mbt.md` 格式化与第 4 步 `active_shaped_count` 漂移断言**
  - **结论**：对 `README.mbt.md` 运行 `moon fmt ./src` 使其满足 `moon fmt --check ./src`；针对第 4 步因 `MeasureCache` 同时保留新文本探测与采纳塑形句柄导致的 `2 != 1` 断言漂移，改为在 `title_atom.set("更新完成 ✨")` 前记录 `prev_shape = engine.committed_frame(heading).unwrap().shaped_text_id()`，更新后断言 `!measurer.is_active(prev_shape)`（证实旧文本塑形句柄已被退役释放）、新 `next_shape != prev_shape && measurer.is_active(next_shape)` 以及 `measurer.active_shaped_count() == engine.diagnostics().active_shaped_texts`（与 `README.mbt.md` 自身「Fonts and shaped text」一节描述一致）。
  - **理由**：`README.mbt.md` 此前未曾执行，第 4 步旧断言与当前 `MeasureCache` 探测+采纳共享树级引用计数语义漂移；修正后既精准断言“旧句柄退役 + 计数自洽”，又无需篡改已验证的布局缓存架构。
  - **证据位置**：`docs/layout-seam-and-ci-hardening/evidence/d0/experiments.log`、`experiments-part3.log`。
  - **被否替代方案**：修改 `MeasureCache` 在 commit 时强行丢弃 probe 缓存项（违反既有缓存语义与单测）。
  - **返工后果**：局部限于 `README.mbt.md`，返工成本极低。

- **`D-03`：`ShapedTextId` 31 位正整数池索引辅助方法与跨层契约固化**
  - **结论**：在 `src/geom/ids.mbt` 为 `ShapedTextId` 新增三个方法（保留既有 `none` / `is_none` / `from_u64` / `to_u64` 与 `src/wire/` 8 字节编码零改动）：
    - `pub fn ShapedTextId::from_pool_index(index : Int) -> ShapedTextId`：`if index <= 0 { ShapedTextId::none() } else { { raw: index.to_uint64() } }`；
    - `pub fn ShapedTextId::to_pool_index(self : ShapedTextId) -> Int?`：`if self.raw >= 1UL && self.raw <= 2147483647UL { Some(self.raw.to_int()) } else { None }`；
    - `pub fn ShapedTextId::is_locus_compatible(self : ShapedTextId) -> Bool`：`self.raw == 0UL || self.raw <= 2147483647UL`。
    利用根包 `src/reexports.mbt` 已有的 `pub using @geom { type ShapedTextId }` 透出全部方法，并在 `src/geom/geom_test.mbt` 与 `src/layout_test.mbt` 补齐覆盖 `0`、`1`、`2147483647`、`2147483648UL`、`UInt64::MAX`、负数（`-1`、`-2147483648`）及 8 字节 wire 往返兼容性的测试；在 `src/geom/ids.mbt` 文档注释及 `docs/l2-architecture-and-seam-contract.md` 第 3.3 节明文写清跨 `@layout -> @locus` 共享句柄须位于 `1..=2147483647` 正 31 位池索引域；统一用 `bash scripts/update-mbti.sh` 更新 `.mbti`。
  - **理由**：严格对齐 Q-01 接口签名与语义，100% 向后兼容下游 `prism`/`basis`；`d0` EXP-2 已证实根门面无需重复声明即可直接调用且 `moon info` 生成精确 `Int32` 签名。
  - **证据位置**：`docs/layout-seam-and-ci-hardening/evidence/d0/experiments-part2.log`。
  - **被否替代方案**：在根包 `src/` 额外封装自由函数别名（冗余且不在 Q-01 指定签名内）；将 `ShapedTextId` 底层字段从 `UInt64` 改为 `Int32`（破坏既有 64 位 API 与 8 字节 wire 兼容性）。
  - **返工后果**：若签名不符会触发 `.mbti` 漂移或下游兼容失败，由 `C-02` 在 `M-01` 直接拦下。

- **`D-04`：`.github/workflows/ci.yml` 锁定上游 SHA、token 回退与 MoonBit 版本**
  - **结论**：对齐 `/Users/draco/Work/fluxionlab/headless/main/.github/workflows/ci.yml`：保留 `push (main)` 与 `pull_request` 触发并补充 `workflow_dispatch.inputs.upstream_main`（默认 `false`）；`fluxionlab/delta` checkout 的 `ref` 固定为 `${{ inputs.upstream_main && 'main' || '7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e' }}` 且配置 `token: ${{ secrets.FLUXIONLAB_READ_TOKEN || github.token }}`；MoonBit 安装步骤设 `shell: bash`、`env: MOONBIT_INSTALL_VERSION: '1.0.0-rc2+ca74ebe6d'`，安装后校验 `"$HOME/.moon/bin/moon" version --all | grep -F "moonc v$MOONBIT_INSTALL_VERSION "`。
  - **理由**：与 Q-01 要求及兄弟仓 `fluxionlab/headless` 写法完全一致，消除浮动工具链与上游主干漂移带来的非确定性 CI 风险。
  - **证据位置**：`/Users/draco/Work/fluxionlab/headless/main/.github/workflows/ci.yml`。
  - **被否替代方案**：仅硬编码 `ref: '7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e'` 而不加 `workflow_dispatch` 与 `moonc` 版本校验（与参考文件 `headless` 不一致且缺少安装版本实测门禁）。
  - **返工后果**：在 `M-02` 远端双平台 CI 实测验证，若权限或安装脚本异常可直接调整 workflow。

- **`D-05`：`scripts/ensure-deps.sh` 陈旧 `*/_build/*` 软链自愈与 `scripts/ci.sh` 内置隔离自测**
  - **结论**：在 `scripts/ensure-deps.sh` 中处理 `name="delta"`（`DEP_PATH="$TARGET_ROOT/.deps/$name"`）：
    - 当 `DELTA_DIR` 显式设置时，保持校验 `${DELTA_DIR}/moon.mod` 并重链；
    - 当 `DELTA_DIR` 未设置时：若 `-L "$DEP_PATH"`，先读 `LINK_TARGET="$(readlink "$DEP_PATH")"`, 若 `[[ "$LINK_TARGET" == */_build/* ]]` 则不早退，继续沿 `CANDIDATES` 解析并执行 `ln -sfn "$DELTA_SRC" "$DEP_PATH"`；否则仅当 `-d "$DEP_PATH" && -f "$DEP_PATH/moon.mod"` 时早退（既保留正常软链，也对 CI `actions/checkout` 检出的非软链真实目录保持原样不动）。
    - 在 `scripts/ci.sh` 中增加轻量的临时目录子函数校验（`mktemp -d` + `trap` 清理，不触碰仓库状态，不新增 Q-01 边界外脚本文件），每次运行 `scripts/ci.sh` 自动验证 4 条分支：① 指向 `*/_build/*` 的陈旧软链自愈重链至同级 `delta`；② 指向非 `_build` 有效目录的正常软链保持原目标不变；③ 真实目录 `.deps/delta`（非软链）保持为真实目录且内容不被替换；④ `DELTA_DIR` 显式覆盖生效。
  - **理由**：完整满足 Q-01 行为语义、严格遵守文件修改边界，并让自愈逻辑成为本地与双平台远端 CI 的常驻 A 类回归门禁。
  - **证据位置**：`docs/layout-seam-and-ci-hardening/evidence/d0/experiments-part2.log`（EXP-3 复现现行脚本漏检）。
  - **被否替代方案**：新增独立测试脚本文件 `scripts/test-ensure-deps.sh`（超出 Q-01 边界列举的文件集合）；只做一次性手工测试而不纳入 `scripts/ci.sh`（缺少持续回归防护）。
  - **返工后果**：若 `mktemp -d` 或 `readlink` 在 Linux/macOS 行为存在细微差异，在 `M-02` 双平台 CI 立即暴露并修复。

- **`D-06`：不修改 `scripts/update-mbti.sh`**
  - **结论**：保持 `scripts/update-mbti.sh` 原样。
  - **理由**：`d0` 实验证实当 `src/README.mbt.md -> ../README.mbt.md` 存在时 `bash scripts/update-mbti.sh` 退出码 `0`、保留软链且输出通过 `moon fmt --check ./src`，无需触碰 Q-01 边界外文件。
  - **证据位置**：立项期 `scripts/update-mbti.sh` 兼容性实验（`UPDATE_MBTI_EXIT=0`, `SYMLINK_INTACT=YES`, `FMT_CHECK_EXIT=0`）。
  - **被否替代方案**：改写 `scripts/update-mbti.sh` 移除 `README.mbt.md` 参数（超出 Q-01 明确文件边界且非必需）。
  - **返工后果**：无。

## 4. 风险清单

| 编号 | 不确定的量 | 依赖它的决定 | 状态 | 消除方式与分支 |
|---|---|---|---|---|
| `R-01` | `src/README.mbt.md -> ../README.mbt.md` 软链在 `moon fmt --check ./src`、`scripts/update-mbti.sh` 与三后端 `moon test` 下的真实行为及 `README.mbt.md` 是否存在既有漂移 | `D-01`, `D-02`, `D-06` | `已退休`（`d0`） | 立项期已在临时克隆完成三后端实测，确认软链兼容格式化与 `.mbti` 脚本，并提前定位了 `README.mbt.md` 的格式与第 104 行断言漂移。 |
| `R-02` | `ShapedTextId` 新增 `Int` 方法在 `moon info` 生成的 `.mbti` 签名与根门面 `pub using @geom { type ShapedTextId }` 透出可见性 | `D-03` | `已退休`（`d0`） | 立项期 EXP-2 实测确认生成 `Int32` 签名且 `@layout.ShapedTextId` 直接可调用，零破坏既有接口。 |
| `R-03` | GitHub Actions 远端双平台（`ubuntu-latest` + `macos-latest`）拉取固定 `fluxionlab/delta` SHA、安装 `1.0.0-rc2+ca74ebe6d` 工具链及执行新增 bash 校验逻辑的跨平台兼容性 | `D-01`, `D-04`, `D-05` | `已退休`（`cycle 2`） | 在 `M-02` 提交 PR #9 并经 GitHub Actions run `50022865668` 实测 `check (ubuntu-latest)` 与 `check (macos-latest)` 双平台全绿（均拉取 `fluxionlab/delta@7a803b7`、校验 `moonc v1.0.0-rc2+ca74ebe6d` 并通过三后端 `186/186` 含 `README.mbt.md:14` 与 `ensure-deps.sh` 4 场景自测），已以 `--merge` 合入 `origin/main`（`093ea22dbcecf29dea1cd8206c0d109011f5988f`）。 |

## 5. 验收契约

### `C-01`（对应核心目标 1 / `REQ-01`：`README.mbt.md` 文档测试真执行闭环）
- **适用条件与应有结果**：在仓库任意干净检出执行 `bash scripts/ci.sh` 时，必须确认 `src/README.mbt.md` 为指向 `../README.mbt.md` 的有效符号链接且与根 `README.mbt.md` 内容完全一致，并在 `native`、`js`、`wasm-gc` 三后端 `--deny-warn` 下真实编译并执行 `README.mbt.md` 中的测试块，无 `skipping path` 警告。
- **结束依据**：`bash scripts/ci.sh` 退出码 `0`，且负向对照（破坏 `README.mbt.md` 内断言或移除 `src/README.mbt.md`）均导致 `scripts/ci.sh` 非零失败。
- **人口的权威来源**：仓库根 `README.mbt.md` 内全部 `mbt check` 测试块及三后端集合 `{native, js, wasm-gc}`。
- **信任基**：MoonBit 1.0 工具链（`moonc v1.0.0-rc2+ca74ebe6d`）的 `moon fmt`、`moon check --deny-warn`、`moon test -v` 语义与 POSIX `cmp`/`grep`。
- **未知即失败**：若测试输出中未捕获到 `README.mbt.md` 测试通过记录或出现 `skipping path`，门禁显式判失败退出 `1`。
- **残余容忍**：`0`（抄自 Task 价值判断）。
- **资格化方式**：正向运行 `bash scripts/ci.sh` 全绿；在临时克隆做两次负向对照（破坏 `README.mbt.md` 断言、删除 `src/README.mbt.md`）验证门禁均以非零退出拒绝。
- **一次真实切片上的运行**：基线 `d0` 运行 `scripts/ci.sh` 耗时 `3.84s`（`183/183` 通过但 `README.mbt.md` 执行数为 `0`）；临时克隆加软链切片运行 3 个后端，修正前 `0/1` 通过（精准捕获第 104 行 `2 != 1` 失败），修正后 `1/1` 通过（总测试 `184/184`），未知 `0`，清单见 `docs/layout-seam-and-ci-hardening/evidence/d0/experiments-part3.log`；单后端全套测试约 `1.2s`。

### `C-02`（对应核心目标 2 / `REQ-02`, `REQ-03`：`ShapedTextId` 31 位正整数池索引契约与向后兼容）
- **适用条件与应有结果**：`ShapedTextId` 新增 `from_pool_index(Int) -> ShapedTextId`、`to_pool_index(Self) -> Int?`、`is_locus_compatible(Self) -> Bool` 经 `@geom` 与根包 `@layout` 均可直接调用；覆盖 `0`、`1`、`2147483647`、`2147483648UL`、`UInt64::MAX`、负数（`-1`、`-2147483648`）及 8 字节 wire 编码往返；既有公开符号与 `.mbti` 仅增量新增上述三个方法、无任何破坏性删改；`src/geom/ids.mbt` 与 `docs/l2-architecture-and-seam-contract.md` 明确写清 `1..=2147483647` 跨层契约。
- **结束依据**：`bash scripts/ci.sh` 在三后端 `--deny-warn` 下全量通过（含 `.mbti` 零漂移校验），且 `git diff` 核实既有 `ShapedTextId` 公开方法与 `src/wire/` 零破坏变更。
- **人口的权威来源**：`src/geom/pkg.generated.mbti`、`src/pkg.generated.mbti` 全量公开符号集、`src/geom/geom_test.mbt` 与 `src/layout_test.mbt` 及 `src/wire/wire_test.mbt` 全量单测集。
- **信任基**：`moon info`、`moon check --deny-warn`、`moon test` 与 `git diff --exit-code`。
- **未知即失败**：任何 `.mbti` 漂移、未跟踪 `.mbti` 或编译警告均触发 `scripts/ci.sh` 非零失败。
- **残余容忍**：`0`（抄自 Task 价值判断）。
- **资格化方式**：正向运行三后端全量测试 + `git diff` 核对 `.mbti` 仅含三个新增方法；负向对照（临时破坏某边界用例预期或未同步 `.mbti`）确认 `scripts/ci.sh` 失败。
- **一次真实切片上的运行**：`d0` EXP-2 在临时克隆验证 `moon info` 生成 3 个新增签名且根黑盒测试 `2/2` 通过、未知 `0`，输出见 `docs/layout-seam-and-ci-hardening/evidence/d0/experiments-part2.log`，耗时 `< 1.5s`。

### `C-03`（对应核心目标 3 / `REQ-04`, `REQ-05`, `REQ-06`：CI 锁版、`ensure-deps.sh` 自愈与 PR+CI 合入 `main`）
- **适用条件与应有结果**：`.github/workflows/ci.yml` 锁定 `fluxionlab/delta` SHA `7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e`（配 `token: ${{ secrets.FLUXIONLAB_READ_TOKEN || github.token }}` 与 `workflow_dispatch`）与 `MOONBIT_INSTALL_VERSION: '1.0.0-rc2+ca74ebe6d'`；`scripts/ensure-deps.sh` 对 `*/_build/*` 陈旧软链自动重链、对非软链真实目录保持原样不动、对正常软链与 `DELTA_DIR` 覆盖保持正确；PR 经 `ubuntu-latest` + `macos-latest` 全绿后 `--merge` 合入 `main`，且 `origin/main` 干净克隆通过 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh`。
- **结束依据**：本地 `bash scripts/ci.sh`（含 `ensure-deps.sh` 4 场景自测）全绿；`gh pr view` 显示 `MERGED` 且 `ubuntu-latest` / `macos-latest` 检查均 `SUCCESS`；`origin/main` 干净克隆执行上述门禁退出 `0` 且 `.deps/delta` 零修改。
- **人口的权威来源**：`scripts/ensure-deps.sh` 的 4 类输入分支矩阵（`*/_build/*` 软链、有效非 `_build` 软链、真实目录、`DELTA_DIR` 覆盖）以及 GitHub Actions CI 矩阵 `{ubuntu-latest, macos-latest}`。
- **信任基**：Git、GitHub Actions 双平台运行环境与本地 POSIX bash。
- **未知即失败**：任一分支断言未命中、PR 检查缺失或非 `SUCCESS`、干净克隆门禁失败均判失败。
- **残余容忍**：`0`（抄自 Task 价值判断）。
- **资格化方式**：基线 EXP-3 已证明修复前 `ensure-deps.sh` 无法自愈 `*/_build/*` 软链（先红）；实现后 4 分支自测在本地及双平台 CI 全绿（后绿），最后在 `origin/main` 干净克隆端到端复验。
- **一次真实切片上的运行**：`d0` EXP-3 在临时目录复现了 `*/_build/*` 软链未自愈（`0/1` 通过，未知 `0`，耗时 `< 0.1s`），输出见 `docs/layout-seam-and-ci-hardening/evidence/d0/experiments-part2.log`。

## 6. 圈计划

### `M-01`：核心代码、文档测试门禁、31 位句柄契约与 CI/依赖自愈加固（状态：`已完成`）
- **可观察结果**：本地分支 `layout-seam-and-ci-hardening` 完成 `src/README.mbt.md` 软链与 `README.mbt.md` 漂移修复、`scripts/ci.sh` 闭环 doctest 门禁与 `ensure-deps.sh` 4 场景自测、`src/geom/ids.mbt` 新增 3 个 `ShapedTextId` 辅助方法与完整边界/门面单测、`docs/l2-architecture-and-seam-contract.md` 契约补充、`.mbti` 零漂移更新、`.github/workflows/ci.yml` 版本与 token 锁定以及 `scripts/ensure-deps.sh` 自愈升级；全量 `bash scripts/ci.sh` 三后端零警告全绿且 `.deps/delta` 零修改。
- **覆盖的 Task 要求**：`REQ-01`、`REQ-02`、`REQ-03`、`REQ-04`、`REQ-05`。
- **前置里程碑**：无（首个竖切片里程碑）。
- **验收命令**：
  - `bash scripts/ci.sh`（验证格式化、`.mbti` 零漂移、`src/README.mbt.md` 一致性、`ensure-deps.sh` 4 分支自测、三后端 `--deny-warn` 编译与全量单测含 `README.mbt.md` 真执行、`.deps/delta` 零修改）
  - 临时克隆负向对照：破坏 `README.mbt.md` 断言与删除 `src/README.mbt.md` 时 `scripts/ci.sh` 必须非零失败
  - `git diff --stat` 与 `.mbti` 变更审计（确认仅修改 Q-01 允许范围内的文件且未破坏任何既有公开签名或 8 字节 wire 格式）
- **退休的风险**：无新增未退休本地风险（`R-01`、`R-02` 已在 `d0` 退休）。
- **进度量**：`remaining-hardening-items(down)`（初值 `3`，分别对应 ① README doctest 闭环、② `ShapedTextId` 31 位池索引契约+测试+文档、③ `ci.yml` 锁版与 `ensure-deps.sh` 自愈）。
- **量反映不了的完成条件**：
  - `src/geom/ids.mbt` 与 `docs/l2-architecture-and-seam-contract.md` 均清晰写明 `1..=2147483647` 正 31 位池索引跨层契约；
  - `.github/workflows/ci.yml` 与 `/Users/draco/Work/fluxionlab/headless/main/.github/workflows/ci.yml` 写法一致（`FLUXIONLAB_READ_TOKEN || github.token`、delta SHA `7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e`、`MOONBIT_INSTALL_VERSION: '1.0.0-rc2+ca74ebe6d'`）；
  - 修改范围严格落在 Q-01 边界内，`.deps/delta` 与主仓队列文档零改动；
  - 检查点提交已推送至 `origin layout-seam-and-ci-hardening`。
- **估算圈数及依据**：`1` 圈。总改动面约 8 个小文件（~150 行有效改动），全量 `bash scripts/ci.sh` 仅需 `3.84s`，单次工作会话可完整实现、自测并提交检查点。
- **初始步划分**：
  - `M-01/S-01`：一次性实现 `REQ-01..REQ-05` 全部改动，运行 `bash scripts/update-mbti.sh` 与 `bash scripts/ci.sh`，在临时克隆完成 `README.mbt.md` 门禁负向对照与 `ensure-deps.sh` 4 场景验证，提交检查点并推送 `origin layout-seam-and-ci-hardening`，在满足全部验收命令后将 `M-01` 标为 `待审`。

### `M-02`：PR + GitHub Actions 双平台全绿并合入 `main`（状态：`已完成`）
- **可观察结果**：分支 `layout-seam-and-ci-hardening` 合并最新 `origin/main` 并通过本地 `bash scripts/ci.sh`，推送并创建 PR，GitHub Actions `ubuntu-latest` 与 `macos-latest` 均全绿，经 `gh pr merge layout-seam-and-ci-hardening --merge` 合入 `main`，且在 `origin/main` 的干净克隆上通过 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh`。
- **覆盖的 Task 要求**：`REQ-06`（及核心目标 1、2、3 在 `origin/main` 终态成立）。
- **前置里程碑**：`M-01`。
- **验收命令**：
  - `gh pr view layout-seam-and-ci-hardening --json state,mergeCommit,statusCheckRollup`（确认 `state == "MERGED"` 且 `ubuntu-latest` / `macos-latest` 全部 `SUCCESS`）
  - `git fetch origin && git merge-base --is-ancestor layout-seam-and-ci-hardening origin/main`（仅验证代码提交已合入 `origin/main`）
  - 在 `origin/main` 干净克隆上运行：`DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh`
- **退休的风险**：`R-03`。
- **进度量**：进入 `M-02` 时重定义为 `merge-gates-remaining(down)`（初值 `3`：① PR 双平台 CI 全绿、② PR 已合入 `origin/main`、③ `origin/main` 干净克隆门禁复验通过）。
- **量反映不了的完成条件**：合并方式为 `--merge` 且未传 `--delete-branch`（保留分支供队列调度者收尾）。
- **估算圈数及依据**：`1` 圈（若远端双平台出现 OS 差异则额外最多 1 圈缓冲）。
- **初始步划分**：
  - `M-02/S-01`：执行 `git fetch origin && git merge --no-edit origin/main`，运行 `bash scripts/ci.sh`，推送 `git push -u origin layout-seam-and-ci-hardening`，创建 PR，轮询检查注册并 `gh pr checks layout-seam-and-ci-hardening --watch` 至双平台全绿后执行 `gh pr merge layout-seam-and-ci-hardening --merge`（不传 `--delete-branch`），记录证据并将 `M-02` 标为 `待审`。

## 7. 估算与硬预算

- **预计总圈数 `C`**：`3`（`M-01` 预计 1 圈 + `M-02` 预计 1 圈 + 远端双平台 CI 潜在修正缓冲 1 圈）。
- **单位成本与假设**：
  - 实测本地全量 `bash scripts/ci.sh` 耗时：`3.84s`（`d0` 实测）；
  - 假设 `M-01/S-01` 工作者墙钟约 `3–5 min`，验收者干净克隆核验约 `1–2 min`；
  - 假设 `M-02/S-01` 含 GitHub Actions 双平台运行约 `4–8 min`，验收者 `origin/main` 干净克隆复验约 `1–2 min`；
  - 下一次估算核对点：`M-01` 验收结束时核对实测墙钟与圈数。
- **用户硬预算**：
  - **付费验证上限**：`0 美元`（来源：Task「价值判断」），当前已用量：`0 美元`。
