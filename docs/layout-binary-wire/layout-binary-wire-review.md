# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| N-01 | d0 | note | D-04 | decode_header / decode_header_view 建议仅校验前 16 字节帧头（步骤 1-4：Truncated(16)/InvalidMagic/UnsupportedVersion/UnsupportedFlags/NegativeCount/LengthOverflow）而不拒绝长度超过 16 字节的完整帧，便于调用方仅检视头部并读取 expected_byte_length；也可按需对称提供 decode_header_array_view。 | note | |
| N-02 | d0 | note | D-03 | 建议在 M-01 测试中显式验证 WireEncoder::to_bytes()/encode_to_bytes() 返回的 Bytes 在后续帧原地覆写缓冲后保持不可变独立（本次独立实验已验证 Bytes::from_array(buf[0:len]) 在三后端独立拷贝），以加固 C-02。 | note | |
| N-03 | d0 | note | D-04 | 建议在 M-01 畸形与边界测试中纳入原始线缆含 -0.0（0x8000_0000_0000_0000UL）的解码用例，验证 -0.0 不被误判为 NegativeDimension 且经 src/geom 归一为 +0.0（0UL），保障三后端一致。 | note | |

## d0 首次立项评审结论：通过

- **核验范围**：按「评审条件」逐项核验 `D-01..D-05`、`R-01..R-03`、`C-01..C-03`、`REQ-01..REQ-06`、`M-01..M-02` 与估算/硬预算；亲自复读 `src/geom/{frame,primitives,ids,sanitize}.mbt`、`src/geom/pkg.generated.mbti`、`docs/l2-architecture-and-seam-contract.md`、`scripts/ci.sh` 与上一任务 `docs/layout-geom-and-style/retro.md`；亲自复跑仓库基线 `bash scripts/ci.sh`（三后端均 `25/25` 全绿，热缓存 `0.29s`），并在独立临时 MoonBit 1.0 模块上三后端（`native`/`js`/`wasm-gc`）独立复验：`FixedArray::unsafe_write_uint*_le`、IEEE-754 次正规数 `5.0e-324` / 大坐标 `1.0e7 + 0.125` / `DBL_MAX` 逐比特无损往返、原始 `UInt64` 指数位掩码 `0x7ff0_0000_0000_0000UL` 拦截 `+Inf`/`-Inf`/`±sNaN`/`±qNaN`、`Int64` 长度乘法/加法溢出防 32 位回绕、`Bytes::from_array(buf[0:len])` 拷贝独立性、私有 `ByteSource` trait 统一驱动 `BytesView`/`ArrayView[Byte]`、以及 `#derive(Eq, Debug) pub suberror WireError` 跨包模式匹配与编译器拒绝外部伪造（Error `[4036]`）（证据：`docs/layout-binary-wire/evidence/d0/review-d0-verify.txt`）。
- **四项评审条件核对**：
  - **条件 1（无未反驳阻塞问题）**：**通过**——`open` 阻塞问题为 `0`（仅登记 3 项非阻塞注意事项 `N-01..N-03`，不阻塞通过）。
  - **条件 2（每条核心目标有验收契约、字段齐全、残余容忍与 Task 一致、全称编号要求写明确立方式）**：**通过**——`C-01..C-03` 覆盖全部 3 条核心目标，人口权威来源、信任基、未知即失败、残余容忍（均为 `0`，与 Task「价值判断」一致）、资格化方式与真实切片运行记录齐全；`REQ-01..REQ-06` 均在第 2 节写明确立方式。
  - **条件 3（每份契约在真实切片上运行过一次、有计数与单位成本、未验证部分列为风险、估算引用实测并标明假设、硬预算与估算分开）**：**通过**——`baseline-ci.txt`（`25/25`，~2.0s）、`wire-primitives-exp.txt`（`3/3`）及独立复验 `review-d0-verify.txt`（`2/2` + 封装拒绝探针）三后端全绿；真实子包集成与 1,000 帧稳态复用列为 `R-03` 并给出分支方案；`C = 3` 引用 `Q-01` 实测单位成本并注明下次核对点（`Cycle 1` 验收结束），硬预算 `0 美元` 独立列出。
  - **条件 4（每条风险有消除方式、立项期义务已退休、M-01 为竖切片）**：**通过**——`R-01`、`R-02` 已在立项期实测退休并经独立复验；`R-03` 排入 `M-01 / Step 1` 且带无分配结构体替代分支；`M-01` 端到端交付 `src/wire/` 协议实现、`.mbti` 与完整白盒/黑盒测试矩阵，为合格竖切片。
- **结论**：`通过`。已通过 runner 更新状态头为 `status: 实现中`、`next-step: M-01 / Step 1`，并在 `docs/layout-binary-wire/layout-binary-wire-acceptance.md` 初始化「下一步要达成的结果」与门禁。
