```text
status: 实现中
design-round: 0/3
cycle: 0/3
current-milestone: M-01
milestones: 0/2
risks: 2/3
progress: remaining-milestones(down): 2
reentries: 0
next-step: M-01 / Step 1
```

# 设计文档：layout-binary-wire

## 1. 背景与基线

- **任务目标**：按队列 `Q-03` 要求，在独立子包 `src/wire/`（包路径 `fluxionlab/layout/wire`，仅依赖 `src/geom`）实现面向 `--target native` 单帧单次跨 C-FFI / JNI 批量提交的 8 字节自然对齐小端扁平二进制序列化与反序列化协议、零稳态重分配可复用缓冲 `WireEncoder` 与强类型安全解码器，在三后端零警告全绿后经 PR 合入 `main`。
- **基线状态**（证据：`docs/layout-binary-wire/evidence/d0/baseline-ci.txt`）：
  - Git revision：`dda0143f0131d8c93cc484d6672a1874885a3899`（隔离分支 `layout-binary-wire`，自 `main` 切出，工作区除本任务新建的 `docs/layout-binary-wire/` 外干净）。
  - 工具链：`moon 0.1.20261207 (454d7df 2026-12-07)`，`node v26.13.0`，`gh` 可用。
  - 前置子包核实：`src/geom/` 已合入 `main` 并就绪，提供 `LayoutNodeId`（`to_u64`/`from_u64`/`invalid`/`is_valid`、`NodeIdAllocator`）、`ShapedTextId`（`none`/`is_none`/`to_u64`/`from_u64`）、`Rect`（`try_new`/`x`/`y`/`width`/`height`）、`Size`（`try_new`/`width`/`height`）、`Edges`（`try_new`/`top`/`right`/`bottom`/`left`）、`try_finite`、`LayoutFrame`（`rect`/`content_size`/`padding`/`border`/`first_baseline`/`shaped_text_id`）及 `LayoutPatch`（`Remove(node_id~, user_tag~)`、`Upsert(node_id~, user_tag~, frame~)`）。
  - 基线全量门禁：`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 `25/25` 通过、0 警告、`.mbti` 零漂移、`.deps/delta` 零改动，实测墙钟约 `2.0` 秒。
  - 立项最小验证实验（证据：`docs/layout-binary-wire/evidence/d0/wire-primitives-exp.txt`）：在独立临时 MoonBit 1.0 模块上验证了 `FixedArray::unsafe_write_uint16_le`/`unsafe_write_uint32_le`/`unsafe_write_uint64_le`、`Double::reinterpret_as_uint64`/`UInt64::reinterpret_as_double`（含最小次正规数 `5e-324`、`1.0e7 + 0.125`、`DBL_MAX`）、原始 `UInt64` 指数位掩码拦截 sNaN/qNaN/负 NaN/`±Inf`、`Int64` 长度溢出防回绕、以及 `#derive(Eq, Debug) pub suberror WireError` 黑盒模式匹配，在 `native`/`js`/`wasm-gc` 三后端 `moon check --deny-warn` 零警告且 `3/3` 测试全绿。

## 2. 目标与完成定义

| 任务目标 / 要求 | 对应交付与位置 | 确立方式 |
|---|---|---|
| 核心目标 1 / REQ-01 | `src/wire/`：16 字节固定帧头（`magic`/`version`/`flags`/`remove_count`/`upsert_count`）、16 字节 `Remove` 记录、152 字节 `Upsert` 记录及全部偏移量单一权威常量 | 白盒与黑盒测试逐字段断言帧头/区段/每条记录全部 64 位整型与 `Double` 字段相对缓冲起始偏移 `% 8 == 0` 且小端字节序精确匹配 + `bash scripts/ci.sh` |
| 核心目标 1、2 / REQ-02 | `src/wire/`：`encode_patches(Array[@geom.LayoutPatch]) -> Bytes` 与可复用缓冲 `WireEncoder`（`new`/`reserve`/`reset`/`encode`/`encode_to_bytes`/`as_view`/`to_bytes`/`length`/`capacity`/`reallocation_count`），双游标单遍写入无临时分拣数组、严格 `Remove` 在前 `Upsert` 在后 | 黑盒/白盒测试验证交错输入重排保序、`WireEncoder` 与 `encode_patches` 逐字节一致、连续 1,000 帧稳态编码 `reallocation_count` 增量为 `0` + `bash scripts/ci.sh` |
| 核心目标 1 / REQ-03 | `src/wire/`：`WireError` 10 变体强类型错误与共享核心解码器（`decode_header` / `decode_header_view` / `decode_patches` / `decode_patches_view` / `decode_patches_array_view`） | 黑盒测试穷举非法魔数、不兼容版本、非零帧头标志、未知记录标志、头部及记录截断、尾随脏字节、负计数、乘法/总长 `Int32` 溢出、逐字段注入 qNaN/sNaN/负 NaN/`+Inf`/`-Inf`（含 `has_first_baseline == false` 槽位）与负宽高，断言精确返回对应 `WireError` 变体且零 panic + `bash scripts/ci.sh` |
| 核心目标 1、2 / REQ-04 | `src/wire/wire_wbtest.mbt` 与 `src/wire/wire_test.mbt` 完整白盒与黑盒测试矩阵 | 覆盖空帧、单类/混合帧、`1.0e7 + 0.125`/`-1.0e7 - 0.375`/最小次正规数 `5e-324`/最小正规数/`DBL_MAX`/满 64 位 `user_tag`/带代数 `LayoutNodeId`/有无基线与 `ShapedTextId` 逐比特无损往返、1,000 帧稳态复用与畸形输入矩阵 + `bash scripts/ci.sh` 三后端全绿 |
| 核心目标 3 / REQ-05 | 仅新建与修改 `src/wire/` 与 `docs/layout-binary-wire/`；`src/wire/moon.pkg` 仅导入 `fluxionlab/layout/geom`；零 `extern "`；`src/wire/pkg.generated.mbti` 同步 | 路径隔离检查、`moon.pkg` 与 `extern "` 检索 + `bash scripts/ci.sh` |
| 核心目标 3 / REQ-06 | 合并最新 `origin/main`、本地 `bash scripts/ci.sh` 全绿、推送并经 GitHub PR 合入 `main`、`origin/main` 干净克隆独立核验 | `gh pr view` 确认 `MERGED` + `<merge_commit>^1..<merge_commit>` 路径边界核验 + `origin/main` 干净克隆运行 `bash scripts/ci.sh` |

**完成定义**：核心目标 1、2、3 的验收契约（`C-01..C-03`）全部通过，风险 `R-01..R-03` 全部退休，里程碑 `M-01..M-02` 全部为 `已完成`。

## 3. 决定登记

- **D-01（单向子包边界与依赖）**：在 `src/wire/` 建立子包 `fluxionlab/layout/wire`，`src/wire/moon.pkg` 仅导入 `"fluxionlab/layout/geom"`，保持 100% 纯 MoonBit（零 `extern "`）。严禁修改根包 `src/` 既有文件、`src/geom/`、`src/style/`、`README.mbt.md`、`moon.mod`、`scripts/`、主仓库队列文档或 `.deps/delta`。
  - 理由：满足 REQ-05 并行 worktree 强隔离要求，确保与并行运行的 `Q-02`（`src/text/`）及后续 `Q-04` 零合并冲突。
  - 证据：`docs/agent-project-profile.md`、`src/style/moon.pkg`、队列文档 `Q-03` 正文。
  - 被否方案：在根包 `src/` 直接导出或修改 `src/geom/`——违反并行隔离边界并会制造合并冲突。
  - 若错返工：导致并行 PR 合并冲突或破坏下游依赖边界。
- **D-02（严格 8 字节自然对齐小端二进制帧布局，单一偏移常量权威）**：
  - 全协议采用**小端字节序（Little-Endian）**，全部尺寸与字段偏移量作为包内公开常量集中定义（`src/wire/format.mbt`），供编码器、解码器与测试统一引用（杜绝魔数多副本漂移）：
  - **16 字节固定帧头**（`wire_header_size = 16`，起始偏移 `0`，`16 % 8 == 0`）：
    - `0..4`：`magic : UInt32` = `0x574C5846U`（小端 ASCII 字节序列 `b'F'`, `b'X'`, `b'L'`, `b'W'`）
    - `4..6`：`version : UInt16` = `1`
    - `6..8`：`flags : UInt16` = `0`（保留，当前版本非零一律拒绝）
    - `8..12`：`remove_count : Int32`（`>= 0`）
    - `12..16`：`upsert_count : Int32`（`>= 0`）
  - **定长 16 字节 `Remove` 记录**（`wire_remove_record_size = 16`，区段起始偏移 `16`，第 `i` 条起始偏移 `16 + i * 16`，均满足 `% 8 == 0`）：
    - `+0..+8`：`user_tag : UInt64`（`0 % 8 == 0`）
    - `+8..+16`：`node_id : UInt64` = `LayoutNodeId::to_u64()`（`8 % 8 == 0`）
  - **定长 152 字节 `Upsert` 记录**（`wire_upsert_record_size = 152 = 19 * 8`，区段起始偏移 `16 + remove_count * 16`，第 `j` 条起始偏移 `upsert_section_offset + j * 152`，全部 19 个 8 字节槽位相对缓冲起始偏移严格 `% 8 == 0`）：
    - `+0`：`user_tag : UInt64`
    - `+8`：`node_id : UInt64`（`LayoutNodeId::to_u64()`）
    - `+16`：`shaped_text_id : UInt64`（`ShapedTextId::to_u64()`）
    - `+24`：`record_flags : UInt64`（bit 0 = `upsert_flag_has_first_baseline = 1UL`，bits 1..63 保留且必须为 `0`）
    - `+32`：`rect.x : Double`
    - `+40`：`rect.y : Double`
    - `+48`：`rect.width : Double`
    - `+56`：`rect.height : Double`
    - `+64`：`content_size.width : Double`
    - `+72`：`content_size.height : Double`
    - `+80`：`padding.top : Double`
    - `+88`：`padding.right : Double`
    - `+96`：`padding.bottom : Double`
    - `+104`：`padding.left : Double`
    - `+112`：`border.top : Double`
    - `+120`：`border.right : Double`
    - `+128`：`border.bottom : Double`
    - `+136`：`border.left : Double`
    - `+144`：`first_baseline : Double`（当 `has_first_baseline == false` 时写 `+0.0` 即 `0UL`）
  - 理由：所有记录字段均为 8 字节自然对齐，Native 宿主 C/C++/Swift/Rust 可直接定义为全 `uint64_t` + `double` 结构体实现零填充、零拷贝映射；19 个字段无损覆盖 `LayoutPatch` 与 `LayoutFrame` 全部成员。
  - 证据：`src/geom/frame.mbt`、`docs/l2-architecture-and-seam-contract.md` 第 3.4 节、`docs/layout-binary-wire/evidence/d0/wire-primitives-exp.txt`。
  - 被否方案：使用 4 字节 `flags` 而不补齐 4 字节（破坏后续全部 `Double` 字段 8 字节对齐）；使用变长编码或压缩（违背 Native 宿主零拷贝定长结构体映射需求）。
  - 若错返工：影响 Native 宿主二进制 ABI 与全部编解码测试。
- **D-03（双游标单遍编码与零稳态重分配 `WireEncoder`）**：
  - 共享核心编码函数 `write_frame_into(dst : FixedArray[Byte], patches : Array[@geom.LayoutPatch], remove_count : Int32, upsert_count : Int32) -> Int32`：
    1. 编码前先一次只读线性扫描统计 `remove_count` 与 `upsert_count`，并在 `Int64` 中计算 `total_bytes = 16L + remove_count * 16L + upsert_count * 152L`（校验不超 `Int32::MAX`）。
    2. 写入 16 字节帧头于偏移 `0`。
    3. 设双写游标 `remove_off = 16`、`upsert_off = 16 + remove_count * 16`，单遍遍历 `patches` 直接原地写入 `dst`（`Remove` 写 `remove_off` 并 `+16`，`Upsert` 写 `upsert_off` 并 `+152`），**零临时分拣数组分配**，同时严格保证输出所有 `Remove` 在前、`Upsert` 在后且各自保序。
  - `WireEncoder` 内部持有 `priv mut buf : FixedArray[Byte]`、`priv mut len : Int32`、`priv mut realloc_count : Int32`：
    - `WireEncoder::new(initial_capacity? : Int32 = 256)` 一次性分配初始缓冲，`realloc_count = 0`（负值夹紧为 `0`）。
    - `ensure_capacity(required)` 仅在 `required > self.buf.length()` 时按 `Int64` 倍增扩容（下限 `256`、上限 `Int32::MAX`）并 `realloc_count += 1`；稳态帧（`required <= capacity`）直接原地覆写，**`realloc_count` 增量为 `0`**。
    - 提供 `encode(patches) -> ArrayView[Byte]`（零拷贝同步消费视图）、`encode_to_bytes(patches) -> Bytes`、`as_view() -> ArrayView[Byte]`、`to_bytes() -> Bytes`、`reserve(byte_capacity)`、`reset()`、`length()`、`capacity()`、`reallocation_count()`。
  - 一次性便捷函数 `encode_patches(patches : Array[@geom.LayoutPatch]) -> Bytes` 按精确 `total_bytes` 分配一次 `FixedArray[Byte]`、调用同一共享 `write_frame_into` 后返回 `Bytes::from_array(dst[0:total_bytes])`，确保与 `WireEncoder` 逐字节完全一致。
  - 理由：兼顾单次调用简洁性（供 `Q-07` 与 JS/Wasm-GC）与 Native 高频帧零稳态重分配需求，且仅保留一份编码逻辑杜绝多副本漂移。
  - 证据：`docs/layout-binary-wire/evidence/d0/wire-primitives-exp.txt`、`$HOME/.moon/lib/core/buffer/buffer.mbt`、`Q-03`/`Q-07` 正文。
  - 被否方案：先将 `patches` 拆分为 `removes : Array` 与 `upserts : Array` 再编码（每帧分配大块临时数组，违背 REQ-02）；分别实现两套编码代码（易产生多副本漂移）。
  - 若错返工：影响 `WireEncoder` 公开方法签名与稳态零分配保证。
- **D-04（强类型 `WireError`、原始比特跨后端非有限拦截与零副本共享解码核）**：
  - 定义 `#derive(Eq, Debug) pub suberror WireError`（只读构造防外部伪造含 `NaN` 的错误值，外部可完整模式匹配所有变体与字段）：
    - `InvalidMagic(UInt32)`
    - `UnsupportedVersion(UInt16)`
    - `UnsupportedFlags(UInt16)`
    - `NegativeCount(remove_count~ : Int32, upsert_count~ : Int32)`
    - `LengthOverflow(remove_count~ : Int32, upsert_count~ : Int32)`
    - `Truncated(expected~ : Int32, actual~ : Int32)`
    - `TrailingBytes(expected~ : Int32, actual~ : Int32)`
    - `InvalidRecordFlags(record_index~ : Int32, flags~ : UInt64)`
    - `NonFiniteFloat(record_index~ : Int32, field_offset~ : Int32, bits~ : UInt64)`
    - `NegativeDimension(record_index~ : Int32, field_offset~ : Int32, value~ : Double)`
  - 校验顺序与语义（零越界 panic、零 `NaN` 逃逸）：
    1. 检查 `actual_len < 16` -> `Truncated(expected=16, actual=actual_len)`；
    2. 依次校验 `magic == wire_magic` -> `InvalidMagic`、`version == wire_version` -> `UnsupportedVersion`、`flags == 0` -> `UnsupportedFlags`；
    3. 检查 `remove_count < 0 || upsert_count < 0` -> `NegativeCount`；
    4. 用 `Int64` 计算 `expected_i64 = 16L + remove_count.to_int64() * 16L + upsert_count.to_int64() * 152L`，若 `expected_i64 > 2147483647L` -> `LengthOverflow`；
    5. 比较 `actual_len` 与 `expected = expected_i64.to_int()`：`<` 抛 `Truncated`，`>` 抛 `TrailingBytes`；
    6. 解码每条 `Remove`：`user_tag = read_u64_le(...)`，`node_id = @geom.LayoutNodeId::from_u64(read_u64_le(...))`；
    7. 解码每条 `Upsert`：先验 `(record_flags & 1UL.lnot()) != 0UL` -> `InvalidRecordFlags`；随后对全部 15 个 `Double` 槽位（含 `has_first_baseline == false` 时的 `first_baseline` 槽位）先通过原始 64 位指数掩码 `(bits & 0x7ff0_0000_0000_0000UL) == 0x7ff0_0000_0000_0000UL` 拦截所有 sNaN/qNaN/负 NaN/`±Inf` -> `NonFiniteFloat`（跨 `native`/`js`/`wasm-gc` 100% 一致，不受 JS/Wasm NaN 规范化影响）；再用 `bits.reinterpret_as_double()` 还原，并对 `rect.width`、`rect.height`、`content_size.width`、`content_size.height` 检查 `< 0.0` -> `NegativeDimension`；最后经 `@geom.Rect::try_new`、`@geom.Size::try_new`、`@geom.Edges::try_new`、`@geom.try_finite` 构造 `LayoutFrame`（确保 `-0.0` 归一为 `+0.0` 且绝对无法绕过 `src/geom` 净化边界）。注：对 `padding`/`border` 按 `Edges::try_new` 允许任意有限值，保证所有合法 `LayoutFrame` 100% 无损往返。
  - 通过包内私有 `ByteSource` 抽象统一驱动 `Bytes`（经 `data[:]`）、`BytesView` 与 `ArrayView[Byte]`，只维护**唯一一份**帧头与记录解码逻辑；对外暴露 `decode_header` / `decode_header_view` / `decode_patches` / `decode_patches_view` / `decode_patches_array_view`（及只读 `WireHeader` 结构体），避免重载限制并支持零拷贝视图解码。
  - 理由：原始比特掩码拦截避免三后端 NaN 规范化差异，`Int64` 长度校验彻底封死 32 位乘法回绕漏洞，私有 `ByteSource` 杜绝 `BytesView`/`ArrayView[Byte]` 多副本解码漂移。
  - 证据：`docs/layout-binary-wire/evidence/d0/wire-primitives-exp.txt`、`src/geom/primitives.mbt`、`src/geom/frame.mbt`、`Q-03` 正文。
  - 被否方案：用 `Int32` 算总长（`0x1000_0000 * 16` 会回绕为 `0` 造成静默漏检或越界）；直接用 `Rect::new` 静默夹紧负宽高（吞掉畸形几何数据）；跳过 `has_first_baseline == false` 槽位的非有限检查（允许畸形 NaN 载荷潜入未检区域）。
  - 若错返工：影响安全解码契约与错误类型签名。
- **D-05（隔离 worktree 合入 `main` 与干净克隆终验）**：最后一个里程碑 `M-02` 按任务特定说明第 4 条完成 `origin/main` 合并、全量 `bash scripts/ci.sh`、推送分支与 `gh pr create`/`gh pr merge`，由验收者在 `origin/main` 干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）上运行 `bash scripts/ci.sh` 并核验 `<merge_commit>^1..<merge_commit>` 路径隔离边界。
  - 理由：任务特定说明第 4 条与 REQ-06 硬性要求，并吸收 `Q-01` 复盘建议 2（合入后使用 `<merge_commit>^1..<merge_commit>` 核验边界）。
  - 证据：任务文件「任务特定说明」第 4 条、`docs/layout-geom-and-style/retro.md`。
  - 被否方案：停留在特性分支不合入 `main`——不满足核心目标 3 与下游 `Q-07` 依赖。
  - 若错返工：导致队列 `Q-07` 无法从 `main` 集成 `src/wire`。

## 4. 风险清单

| 编号 | 状态 | 不确定的量 | 依赖它的决定 | 消除方式与分支 |
|---|---|---|---|---|
| R-01 | 已退休 | MoonBit 1.0 `Double::reinterpret_as_uint64`/`UInt64::reinterpret_as_double` 与 `FixedArray::unsafe_write_uint*_le` 在 `native`/`js`/`wasm-gc` 三后端对次正规数（`5e-324`）、千万级大坐标（`1.0e7 + 0.125`）及原始 `UInt64` NaN/Inf 掩码是否逐比特一致且 `--deny-warn` 零警告 | D-02、D-03、D-04 | 立项期已通过三后端实测实验（`docs/layout-binary-wire/evidence/d0/wire-primitives-exp.txt`，`native`/`js`/`wasm-gc` 均 `--deny-warn` 零警告、`3/3` 全绿）退休。 |
| R-02 | 已退休 | `#derive(Eq, Debug) pub suberror WireError` 跨包黑盒模式匹配、`Int64` 长度溢出防 32 位回绕与 16/16/152 字节对齐公式在三后端是否零警告成立 | D-02、D-04 | 立项期已通过三后端实测实验（`docs/layout-binary-wire/evidence/d0/wire-primitives-exp.txt`）退休。 |
| R-03 | 开放 | 包内私有 `ByteSource` 共享解码核（同时支持 `BytesView` 与 `ArrayView[Byte]`）与 `WireEncoder` 1,000 帧稳态零重分配在真实 `fluxionlab/layout/wire` 子包下三后端 `--deny-warn` 编译、`update-mbti.sh` 产物与测试表现 | D-03、D-04 | 在 `M-01 / Step 1` 端到端竖切实现并运行 `bash scripts/ci.sh` 实测消除；若私有 trait 针对 `BytesView`/`ArrayView[Byte]` 触发 MoonBit 孤儿 impl 或 `--deny-warn` 限制，分支方案为使用无分配内部封装结构（`struct ByteSliceView` 枚举包装 `BytesView` / `ArrayView[Byte]`）共享唯一解码函数，仍保持零副本与零额外分配。 |

## 5. 验收契约

本任务整体属 **A 类（已有外部可执行判定器）**，无需要 B/C 类抽样或未知归类树的开放人口主张。以下逐条列出每条核心目标的验收契约及立项期真实切片基线运行数据。

### C-01（对应核心目标 1：8 字节自然对齐帧协议与安全解码）

- **人口权威来源**：`src/geom/frame.mbt` 定义的 `LayoutPatch`（`Remove`/`Upsert`）与 `LayoutFrame` 全部字段集合（封闭有限集：帧头 5 字段、`Remove` 2 字段、`Upsert` 19 字段），以及 `D-04` 定义的 `WireError` 全部 10 个错误变体与畸形输入类别。
- **信任基**：MoonBit 1.0 编译器及三后端运行时（`native` / `js` / `wasm-gc`）、仓库既定门禁 `bash scripts/ci.sh` 与已合入 `main` 的 `src/geom/`。
- **未知即失败**：任何未通过断言、编译警告、`.mbti` 漂移、越界 panic 或未归类的异常均直接导致 `bash scripts/ci.sh` 非零退出判失败。
- **残余容忍**：`0`（抄自 Task「价值判断」：字节未对齐、精度/比特损失、畸形字节流漏检、越界 panic 与 `NaN` 逃逸容忍均为 `0`）。
- **资格化方式**：
  1. 正向验证：白盒/黑盒测试验证全部偏移量 `% 8 == 0`、全字段 IEEE-754 逐比特无损往返（含大坐标 `1.0e7 + 0.125`、极小次正规数 `5e-324`、满 64 位 `user_tag`、带代数 `LayoutNodeId`、有无 `first_baseline` 与 `ShapedTextId`）及 `Remove` 在前 `Upsert` 在后保序；
  2. 负向对照：逐一篡改合法编码字节流的 `magic`、`version`、`flags`、计数（负值与 `Int32` 溢出值）、截断长度、追加尾随字节、篡改 `Upsert` 保留标志位、逐字段注入 qNaN/sNaN/负 NaN/`+Inf`/`-Inf`（覆盖全部 15 个 `Double` 槽位）、注入负宽高，断言全部被精确拒绝并抛出对应 `WireError` 变体。
- **立项切片运行**：
  - 真实切片 1（仓库基线）：`bash scripts/ci.sh` -> 通过 `25/25`、失败 `0`、未知 `0`（证据：`docs/layout-binary-wire/evidence/d0/baseline-ci.txt`），单次全量 CI 墙钟约 `2.0` 秒；
  - 真实切片 2（协议原语与溢出/非有限拦截三后端验证）：`moon check --deny-warn` + `moon test`（`native`/`js`/`wasm-gc`）-> 通过 `3/3`、失败 `0`、未知 `0`（证据：`docs/layout-binary-wire/evidence/d0/wire-primitives-exp.txt`）。

### C-02（对应核心目标 2：稳态零重分配 `WireEncoder`）

- **人口权威来源**：`WireEncoder` 全部公开方法与稳态连续 1,000 帧编码测试序列（覆盖空帧、纯 `Remove`、纯 `Upsert`、混合交错帧与满载帧）。
- **信任基**：MoonBit 1.0 三后端运行时、`WireEncoder::reallocation_count()` 诊断计数与 `bash scripts/ci.sh`。
- **未知即失败**：`reallocation_count` 稳态增量 `!= 0`、与 `encode_patches` 任意单字节不匹配、或任一后端测试失败均直接判失败。
- **残余容忍**：`0`（抄自 Task「价值判断」：稳态重分配与逐字节不一致容忍均为 `0`）。
- **资格化方式**：正向验证预分配/预热后连续 1,000 帧编码 `reallocation_count` 增量为 `0`、`as_view()` 与 `to_bytes()` 和 `encode_patches` 逐字节完全一致且解码等价；负向对照验证故意编码超出当前容量的更大帧时 `reallocation_count` 精确递增 `1`（证明计数器真实观测到扩容而非恒零假桩）。
- **立项切片运行**：共享基线 `bash scripts/ci.sh`（通过 `25/25`，失败 `0`，未知 `0`，证据：`docs/layout-binary-wire/evidence/d0/baseline-ci.txt`），待 `M-01` 实现后由真实 1,000 帧测试套件实测。

### C-03（对应核心目标 3：强隔离边界、三后端零警告与 `main` 合入）

- **人口权威来源**：仓库全部受 Git 跟踪文件、`src/wire/moon.pkg`、`src/wire/*.mbt`、`src/wire/pkg.generated.mbti`、`.deps/delta` 及 `origin/main` 合入提交。
- **信任基**：Git、`gh` CLI、仓库门禁 `bash scripts/ci.sh` 与独立临时干净克隆目录。
- **未知即失败**：任一越界改动路径、出现 `extern "`、`.mbti` 漂移/未跟踪、`.deps/delta` 改动、PR 未 `MERGED` 或干净克隆 `bash scripts/ci.sh` 非零退出均判失败。
- **残余容忍**：`0`（抄自 Task「价值判断」：越界改动、编译警告与三后端差异容忍均为 `0`）。
- **验收命令清单**：
  1. `bash scripts/ci.sh`（三后端 `check --deny-warn`、`test`、`fmt --check`、`.mbti` 零漂移、`.deps/delta` 零改动）；
  2. 目录边界检查：分支阶段核验 `git diff --name-only origin/main...HEAD`（合入后核验 `git diff --name-only <merge_commit>^1..<merge_commit>`）仅含 `src/wire/` 与 `docs/layout-binary-wire/`；
  3. 纯 MoonBit 与依赖检查：`! grep -rn 'extern "' src/wire/`，核对 `src/wire/moon.pkg` 仅导入 `"fluxionlab/layout/geom"`；
  4. `M-02` 合入后由验收者在 `origin/main` 独立临时干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）运行 `bash scripts/ci.sh`。
- **立项切片运行**：`bash scripts/ci.sh` 基线通过 `25/25`、耗时约 `2.0` 秒（证据：`docs/layout-binary-wire/evidence/d0/baseline-ci.txt`）。

## 6. 圈计划

### M-01（竖切核心：`src/wire/` 8 字节自然对齐二进制协议、`WireEncoder`、安全解码与三后端测试矩阵）

- **状态**：`待审`
- **前置里程碑**：无
- **覆盖要求**：核心目标 1、核心目标 2、核心目标 3（分支验证部分）、REQ-01、REQ-02、REQ-03、REQ-04、REQ-05
- **可观察结果**：
  1. 新建 `src/wire/moon.pkg`（仅导入 `"fluxionlab/layout/geom"`）、实现协议格式常量与 `WireHeader`（`format.mbt`）、强类型 `WireError`（`error.mbt`）、双游标共享编码核与 `WireEncoder`/`encode_patches`（`encode.mbt`）、共享安全解码核（`decode.mbt`），运行 `bash scripts/update-mbti.sh` 生成 `src/wire/pkg.generated.mbti`。
  2. 新建 `src/wire/wire_wbtest.mbt` 与 `src/wire/wire_test.mbt`，完整覆盖全部偏移量 `% 8 == 0` 断言、小端字节序核验、空帧/交错保序/大坐标/最小次正规数/满 64 位 `user_tag`/带代数 `LayoutNodeId`/有无基线与 `ShapedTextId` 逐比特无损往返、1,000 帧稳态 `WireEncoder` 零重分配（含扩容正负对照）、全类别畸形字节流与 15 个浮点槽位逐个注入 sNaN/qNaN/负 NaN/`±Inf` 及负宽高错误拦截。
  3. 仅改动 `src/wire/` 与 `docs/layout-binary-wire/`，零 `extern "`，`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端零警告全绿，提交并推送至 `origin layout-binary-wire`。
- **验收命令**：
  - `bash scripts/ci.sh`
  - `git diff --name-only origin/main...HEAD` 仅含 `src/wire/` 与 `docs/layout-binary-wire/`
  - `! grep -rn 'extern "' src/wire/` 且 `src/wire/moon.pkg` 仅导入 `"fluxionlab/layout/geom"`
- **退休风险**：`R-03`
- **进度量**：`remaining-milestones(down)`（初值 `2`；完成 `M-01` 后记 `1`）
- **量反映不了的完成条件**：
  1. 逐字段偏移量 `% 8 == 0` 断言覆盖 `Remove` 全部 2 个字段与 `Upsert` 全部 19 个字段；
  2. 15 个 `Double` 槽位均验证了 NaN/Inf 注入拦截（包括 `has_first_baseline == false` 时的 `first_baseline` 槽位）；
  3. `WireEncoder` 连续 1,000 帧稳态零重分配测试同时包含超出容量触发 `reallocation_count` 递增的负对照；
  4. 代码无任何临时 `Array[LayoutPatch]` 分拣分配且仅有一份共享编码核与一份共享解码核。
- **估算圈数及依据**：预计 `1` 圈完成（缓冲 `+1` 圈）；依据本仓库 `Q-01`（`docs/layout-geom-and-style/retro.md`）实测单位成本：每步工作者平均 `4.0` 分钟、每圈验收者平均 `2.3` 分钟、`src/wire/` 体积小于 `src/geom/` 与 `src/style/` 任一单包。
- **初始步划分**：
  - `M-01 / Step 1`：一次性完整实现 `src/wire/` 源码、生成 `.mbti`、编写白盒/黑盒测试矩阵、执行自查与 `bash scripts/ci.sh` 三后端全绿并推送检查点标 `待审`。

### M-02（合并 `origin/main`、PR 合入 `main` 与 `origin/main` 干净克隆终验）

- **状态**：`开放`
- **前置里程碑**：`M-01`
- **覆盖要求**：核心目标 3、REQ-05、REQ-06
- **可观察结果**：
  1. 在隔离分支 `layout-binary-wire` 执行 `git fetch origin && git merge --no-edit origin/main`（不用 rebase），本地 `bash scripts/ci.sh` 三后端全绿且边界无越界；
  2. 推送分支并执行 `gh pr create --base main --head layout-binary-wire --fill` 与 `gh pr merge layout-binary-wire --merge`，PR 状态为 `MERGED`；
  3. 独立验收者在 `origin/main` 的临时干净克隆（`DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）上运行 `bash scripts/ci.sh` 三后端零警告全绿，并核验 `<merge_commit>^1..<merge_commit>` 仅含 `src/wire/` 与 `docs/layout-binary-wire/`。
- **验收命令**：
  - `gh pr view layout-binary-wire --json state,mergeCommit`（确认 `MERGED`）
  - 干净克隆 `origin/main` 运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`
  - `git diff --name-only <merge_commit>^1..<merge_commit>` 边界检查与 `.deps/delta` 零改动检查
- **退休风险**：无新增风险（最终确认全部风险 `3/3` 已退休）
- **进度量**：`remaining-milestones(down)`（完成 `M-02` 后记 `0`）
- **量反映不了的完成条件**：PR 在 GitHub 远端处于 `MERGED` 状态、`origin/main` 干净克隆实测全绿、且 `origin/main` 对应合入提交严格遵守目录与依赖隔离。
- **估算圈数及依据**：预计 `1` 圈完成；依据 `Q-01` `M-03` 实测（工作者 `3` 分钟、验收者 `2` 分钟）。
- **初始步划分**：
  - `M-02 / Step 1`：同步 `origin/main`、运行本地全量 `bash scripts/ci.sh` 与边界检查、推送分支、创建并合并 PR 至 `main`、执行 `origin/main` 临时克隆自查并提交检查点标 `待审`。

## 7. 估算与硬预算

- **预计总圈数 `C`**：`3`（`M-01` 预计 `1` 圈 + `M-02` 预计 `1` 圈 + `1` 圈纠偏缓冲）。
- **单位成本依据**（引用本项目上一任务 `docs/layout-geom-and-style/retro.md` 终止总结实测值）：
  - 工作者平均每步墙钟：约 `4.0` 分钟（`Q-01` 实测 `4 / 5 / 3` 分钟）；
  - 验收者平均每圈墙钟：约 `2.3` 分钟（`Q-01` 实测 `3 / 2 / 2` 分钟）；
  - 独立评审单次墙钟：约 `3.0` 分钟；
  - 运行期复评频率：`0 / 3 = 0.0`；
  - 本机 `bash scripts/ci.sh` 全量门禁：约 `2.0` 秒（热缓存）。
- **下一次估算核对点**：`Cycle 1` 验收结束时核对 `M-01` 实际墙钟与是否 `1` 圈收敛。
- **硬预算**：
  - 付费验证上限：`0 美元`（来源：Task「价值判断」与队列文档「各项共同约定」）；已用量：`0 美元`。
  - 时间 / 圈数硬限额：无用户指定硬限额（`C = 3` 为估算，不触发硬停止）。
