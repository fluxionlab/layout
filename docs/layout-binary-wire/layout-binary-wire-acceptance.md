# 验收记录：layout-binary-wire

## 未闭合缺陷

无（`d0` 首次立项评审已通过，尚未进入实现圈）。

## 根因与范围

无（尚无实现缺陷）。

## 下一步要达成的结果

- **目标步**：`M-01 / Step 1`（竖切核心：`src/wire/` 8 字节自然对齐二进制协议、`WireEncoder`、安全解码与三后端测试矩阵，退休 `R-03`）。
- **必须成立的不变量与结果**：
  1. **目录与依赖隔离**：新建 `src/wire/` 子包（`fluxionlab/layout/wire`），`src/wire/moon.pkg` 仅导入 `"fluxionlab/layout/geom"`；100% 纯 MoonBit（零 `extern "`）；通过 `bash scripts/update-mbti.sh` 生成并纳入跟踪 `src/wire/pkg.generated.mbti`；分支相对 `origin/main` 的全部改动严格限于 `src/wire/` 与 `docs/layout-binary-wire/`，不得触碰根包 `src/` 既有文件、`src/geom/`、`src/style/`、`README.mbt.md`、`moon.mod`、`scripts/` 或 `.deps/delta`。
  2. **严格 8 字节自然对齐小端二进制格式（REQ-01 / D-02）**：以单一权威常量定义 16 字节帧头（`magic = 0x574C5846U` 小端 `b'F','X','L','W'`、`version = 1`、`flags = 0`、`remove_count : Int32`、`upsert_count : Int32`）、16 字节 `Remove` 记录（`user_tag`、`node_id`）与 152 字节 `Upsert` 记录（`user_tag`、`node_id`、`shaped_text_id`、`record_flags`、`rect` 4 字段、`content_size` 2 字段、`padding` 4 字段、`border` 4 字段、`first_baseline`）；白盒与黑盒测试逐字段断言帧头、区段起始与全部 2 个 `Remove` 字段、19 个 `Upsert` 字段相对缓冲区起始地址偏移 `% 8 == 0` 且小端字节序精确匹配。
  3. **双游标单遍编码与零稳态重分配 `WireEncoder`（REQ-02 / D-03）**：共享唯一核心编码逻辑实现 `encode_patches(Array[@geom.LayoutPatch]) -> Bytes` 与可复用缓冲 `WireEncoder`（无临时 `Remove`/`Upsert` 分拣数组分配，严格保证输出所有 `Remove` 在前、`Upsert` 在后且各自保序，暴露容量/重分配计数器、零拷贝视图与不可变 `Bytes` 导出）；测试验证连续 1,000 帧稳态编码 `reallocation_count` 增量为 `0`、与 `encode_patches` 逐字节完全一致且解码等价，同时包含超出当前容量触发 `reallocation_count` 精确递增 `1` 的负对照。
  4. **强类型安全解码与零副本解码核（REQ-03 / D-04）**：通过唯一共享解码核提供 `decode_patches` / `decode_patches_view` / `decode_patches_array_view`（及 `decode_header` / `decode_header_view`、`WireHeader`），只读构造 `#derive(Eq, Debug) pub suberror WireError` 全部 10 变体精确拦截头部/记录截断、尾随脏字节、非法 `magic`/不兼容 `version`/非零帧头 `flags`/未知记录标志、负计数、`Int32` 乘法与加法长度溢出、全部 15 个 `Double` 槽位（含 `has_first_baseline == false` 时的 `first_baseline` 槽位）的 sNaN/qNaN/负 NaN/`±Inf`（原始比特掩码拦截）以及负 `rect.width`/`rect.height`/`content_size.width`/`content_size.height`，绝不越界 panic 或放行 `NaN` 污染结构。
  5. **完整逐比特无损往返与测试矩阵（REQ-04）**：白盒与黑盒测试覆盖空帧、仅 `Remove`、仅 `Upsert`、交错输入重排保序、`1.0e7 + 0.125`、`-1.0e7 - 0.375`、最小次正规数 `5.0e-324`、最小正规数、`DBL_MAX`、满 64 位高低位 `user_tag`、带高代数 `LayoutNodeId` 与无效哨兵、有无 `first_baseline`（`Some(0.0)`/`Some(-12.5)`/`None`）及非零 `ShapedTextId` 的逐比特无损往返。
  6. **交付物与检查点**：运行 `bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 三后端零警告全绿，留存输出到 `docs/layout-binary-wire/evidence/cycle-1/`，完成交付前自查，提交并推送检查点至 `origin layout-binary-wire`，标 `M-01` 为 `待审` 并在下方填写「工作者提案」。
- **下一圈（Cycle 1）可二元判定预期**：
  1. `src/wire/` 全部源码、`src/wire/pkg.generated.mbti` 与白盒/黑盒测试矩阵提交并推送至 `origin layout-binary-wire`，验收者在干净克隆上运行 `bash scripts/ci.sh` 三后端零警告 100% 通过（含既有 `25` 项零退化）；
  2. 白盒与黑盒测试满足 `M-01` 全部 5 项不变量与 4 项「量反映不了的完成条件」（含全字段 `% 8 == 0` 断言、15 浮点槽位 NaN/Inf 注入拦截、1,000 帧零重分配正负对照、无临时分拣数组且编解码各仅一核），路径变更严格限于 `src/wire/` 与 `docs/layout-binary-wire/` 且零 `extern "`；
  3. 风险 `R-03` 在三后端实测退休，里程碑 `M-01` 经 Cycle 1 独立验收达到 `已完成`。
- **预计投入**：工作者 `M-01 / Step 1` 约 `4–6` 分钟；验收者 Cycle 1 约 `2–3` 分钟。

## 门禁

- **执行环境前提**：
  ```bash
  export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH"
  export DELTA_DIR="/Users/draco/Work/fluxionlab/delta"
  ```
- **当前应红 / 尚待建立**：`src/wire/` 尚不存在；`M-01` 完成后须新增 `src/wire/` 全套编解码实现、`.mbti` 与白盒/黑盒测试。
- **完成应绿**：
  1. `bash scripts/ci.sh`（退出码 `0`，`native`/`js`/`wasm-gc` 三后端 `--deny-warn` 零警告、`.mbti` 零漂移、`.deps/delta` 零改动、全部测试通过）
  2. `git diff --name-only origin/main...HEAD` 仅含 `src/wire/` 与 `docs/layout-binary-wire/`
  3. `! grep -rn 'extern "' src/wire/` 且 `src/wire/moon.pkg` 仅导入 `"fluxionlab/layout/geom"`
- **不得退化**：`src/geom/`（13 项测试与 `.mbti`）、`src/style/`（11 项测试与 `.mbti`）、根包 `src/`（1 项测试）与 `README.mbt.md` doctest 在三后端持续通过。

## 工作者提案

- **本步完成了什么**（`M-01 / Step 1`，代码检查点提交 `2db39cbbb712a38b6cc3d86bb4209a9101eff9f4`）：
  1. **隔离纯 MoonBit 子包**：新建 `src/wire/moon.pkg`（仅导入 `"fluxionlab/layout/geom"`，零 `extern "`），通过 `bash scripts/update-mbti.sh` 生成并纳入 Git 跟踪 `src/wire/pkg.generated.mbti`；分支相对 `origin/main` 全部改动严格限于 `src/wire/` 与 `docs/layout-binary-wire/`。
  2. **严格 8 字节自然对齐小端二进制格式（`src/wire/format.mbt`）**：集中定义 `WIRE_MAGIC`（`0x574C5846U`，LE `"FXLW"`）、`WIRE_VERSION = 1`、`WIRE_HEADER_FLAGS_NONE = 0`、`WIRE_HEADER_SIZE = 16`、`WIRE_REMOVE_RECORD_SIZE = 16`、`WIRE_UPSERT_RECORD_SIZE = 152`、全部帧头/`Remove`（2 字段）/`Upsert`（19 字段）偏移单一权威常量、`checked_frame_byte_length`（`Int64` 防溢出）及只读 `WireHeader`（含 `remove_section_offset`/`upsert_section_offset`/`expected_byte_length`）。
  3. **强类型只读错误与唯一共享解码核（`src/wire/error.mbt`、`src/wire/decode.mbt`）**：定义 `#derive(Eq, Debug) pub suberror WireError` 全部 10 变体；以包内私有 `ByteSource` trait 统一驱动 `BytesView` 与 `ArrayView[Byte]` 共享唯一 `decode_header_from`/`decode_patches_from` 核，暴露 `decode_header` / `decode_header_view` / `decode_header_array_view`（按 `N-01` 仅校验 16 字节帧头不拒绝完整帧）与 `decode_patches` / `decode_patches_view` / `decode_patches_array_view`；全部 15 个 `Double` 槽位（含 `has_first_baseline == false` 时的 `first_baseline` 槽位）均先以原始 64 位指数掩码 `0x7FF0_0000_0000_0000UL` 拦截 `+Inf`/`-Inf`/`±qNaN`/`±sNaN` 并经 `@geom.try_finite` 归一 `-0.0 -> +0.0`（覆盖 `N-03`），再校验负维度并经 `Rect::try_new`/`Size::try_new`/`Edges::try_new` 构造。
  4. **双游标单遍编码与零稳态重分配 `WireEncoder`（`src/wire/encode.mbt`）**：唯一共享 `write_frame_into` 通过 `remove_off`/`upsert_off` 双写游标单遍直接写入目标 `FixedArray[Byte]`（零临时分拣数组分配，严格 `Remove` 在前、`Upsert` 在后且各自保序），供 `WireEncoder` 与 `encode_patches` 共同复用；`WireEncoder` 提供 `new`/`reserve`/`reset`/`encode`/`encode_to_bytes`/`as_view`/`to_bytes`/`length`/`capacity`/`reallocation_count`。
  5. **白盒与黑盒测试矩阵（`src/wire/wire_wbtest.mbt`、`src/wire/wire_test.mbt`）**：新增 9 组完整测试，覆盖全部偏移 `% 8 == 0` 与小端字节核验、空帧/单类/交错保序/`1.0e7 + 0.125`/`-1.0e7 - 0.375`/最小次正规数 `5.0e-324`/最小正规数/`DBL_MAX`/满 64 位 `user_tag`/高代数 `LayoutNodeId`/有无基线与 `ShapedTextId`/非零子切片视图解码、1,000 帧稳态 `WireEncoder` 零重分配 + 扩容递增负对照 + `Bytes` 快照独立性（`N-02`）、全 10 类 `WireError` 畸形输入矩阵（含全部 15 个 `Double` 槽位注入 6 种 NaN/Inf 及 `-0.0` 归一化）。
  6. **交付前自查与全量门禁**：执行变异自查（临时跳过 `has_first_baseline == false` 时 `first_baseline` 非有限检查，`moon test` 立即在对应测试标红失败，还原后转绿）；运行 `bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 三后端全部 `34/34` 通过、0 警告、`.mbti` 零漂移、`.deps/delta` 零改动（证据：`docs/layout-binary-wire/evidence/cycle-1/m01-step1-ci.txt`）。已将 `M-01` 标为 `待审`。
- **实际投入**：约 `4` 分钟（落在预计 `4–6` 分钟内）；付费验证 `0 美元`。
- **对照预期的完成情况**：
  - 验收记录「下一步要达成的结果」全部 6 项要求与 `M-01` 全部 4 项量反映不了的完成条件均已实现并取得本地三后端全绿与自查证据；风险 `R-03`（`priv trait ByteSource` 与 1,000 帧 `WireEncoder` 在真实子包三后端零警告运行）已实测通过，待验收者独立复验确认退休。
- **进度量的本步值及来源**：`remaining-milestones(down)` 当前仍待验收者复验确认（若 `M-01` 验收通过将由 `2` 降至 `1`；来源：`docs/layout-binary-wire/evidence/cycle-1/m01-step1-ci.txt`）。
- **下一步提案及理由**：待 Cycle 1 独立验收通过 `M-01` 并退休 `R-03` 后，推进至 `M-02 / Step 1`（合并最新 `origin/main`、本地全量 `bash scripts/ci.sh`、推送并经 GitHub PR 合入 `main`、在 `origin/main` 干净克隆独立终验），以达成核心目标 3 与 `REQ-06`。
- **复评或换量提案**：无（进度量与估算准确，无阻塞或方案证伪）。
- **向主 agent 提过的问题及得到的回答**：无（设计 `D-01..D-05` 与任务契约清晰完备，未遇歧义）。
