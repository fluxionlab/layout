# layout 项目画像

## 1. 项目定位

`fluxionlab/layout` 是 FluxionLab 全栈跨端软件栈的 **L2 纯 MoonBit 增量约束布局与文本测量缓存内核**，直接建立在 L0 增量响应式与集合代数底座 `fluxionlab/delta`（`@delta`）之上，并遵循跨仓接缝规范 [`docs/l2-architecture-and-seam-contract.md`](l2-architecture-and-seam-contract.md)。

它为所有非 DOM 原生目标——包括 L3 Desktop 桌面组（`macOS + Windows`）、L3 Mobile 移动组（`fluxionlab/basis`：`iOS + Android`）以及跨端 `fluxionlab/locus` 画布内部自动排版——提供统一、零平台宿主耦合的几何布局求解与增量变更输出。（Web 组 `fluxionlab/facet` 的常规 DOM 视图直接使用浏览器原生 CSS 引擎，不经过本库。）

本仓库的权威工程规则为 `docs/agent-project-profile.md`（本文件）、跨仓契约 `docs/l2-architecture-and-seam-contract.md` 与门禁脚本 `scripts/ci.sh`。

## 2. 功能目标

### 长期产品目标与核心概念

1. **无环布局树与 `@delta` 响应式绑定**：基于 Arena 代数句柄维护无环布局树拓扑，支持将节点样式与子节点集合直接绑定到 `@delta` 响应式读取源及 `RxList` 结构化 `ListPatch`。每个受管节点通过 `Runtime::try_create_child_scope` 挂靠显式或当前 `@delta.OwnerScope`，槽内仅记录 `ScopeId`。提前删除时先使整棵子树的代数句柄失效，再释放清理作用域和绑定。受管节点先于父作用域的 `on_cleanup` 回调清理，兄弟之间没有固定清理顺序。
2. **标准盒模型、Flexbox 与 CSS Grid 几何求解**：
   - 支持盒模型边距、尺寸约束、宽高比、显隐控制、相对/绝对定位及高分屏无裂缝像素网格对齐；
   - 支持完整的 W3C CSS Flexbox 弹性布局（单行/多行折行、弹性伸缩、间隙与包括首行基线在内的各类对齐）以及核心 CSS Grid 网格轨道布局，且支持两种容器任意深度嵌套互操作；
   - 同时求解节点自身的未滚动父相视口框与内部子内容溢出总尺寸，满足下游滚动容器与虚拟列表需求。
3. **可注入文本测量、约束缓存与塑形标识透传**：通过纯同步可注入抽象解耦操作系统字体引擎，内置测量约束缓存消除多趟协商期间的重复跨界测量，并将采纳的宿主文本塑形标识与退役通知向下游透传。同一树的测量、查询和退役使用同一资源池。探测与采纳共享树级引用计数，最后一份引用消失后登记退役，排空前重取会撤销登记。宿主应在字体环境变化时逐个调用 `invalidate_text_measurement(id)`，在无后续计算的销毁路径主动排空。资源回收时机遵循接缝规范第 3.3 节。
4. **增量重排剪枝与批量输出协议**：结合重排隔离边界截断与未脏子树约束记忆化，仅对新提交、布局帧或 `user_tag` 改变及移除的节点输出变更，并提供面向 Native 单帧单次跨 FFI 的连续扁平二进制编码能力。

### 明确的非目标（首期边界）

- 不直接链接任何操作系统排版库（CoreText / DirectWrite / HarfBuzz / StaticLayout）或浏览器 DOM API；
- 不解析 CSS 原始文本字符串或选择器级联规则；
- 不负责颜色、圆角、阴影等视觉材质、自由 2D 仿射矩阵渲染或几何指针命中测试（归属 `fluxionlab/locus`）。

## 3. 技术目标

1. **Perceus 零泄漏保证**：严禁在树节点、缓存或响应式监听器之间建立双向对象强引用环；所有生命周期单测须同时验证本库 `RetainedDiagnostics` 与 `@delta.Runtime::diagnostics()` 严格归零。
2. 通过计数断言**增量求解的局部性**。约束稳定且对外基线不变时，隔离边界内的局部更新应复用未受影响的子树。若首行基线发生变化，须在同帧修正受影响的祖先和对齐项。单独修改标签只能处理待提交的代数 ID，不得重测或扫描全树。须断言求解缓存未命中数 `visited_nodes`、测量次数和补丁数。总成本还受祖先路径、候选排序、兄弟定位、容器协商和提交遍历影响。切根、显隐变化或缩放变化可能涉及整个可见子树，禁止通过强制全树重算掩盖局部失效缺陷。
3. **跨仓度量衡严格一致**：严格遵守 [`docs/l2-architecture-and-seam-contract.md`](l2-architecture-and-seam-contract.md) 规定的标量精度（索引 `Int32`、逻辑几何 `Double` 左上角原点、UTF-16 文本偏移）与二进制自然字节对齐要求。
4. **三后端一等公民全绿**：全部源码与测试必须在 `--target native`、`--target js`、`--target wasm-gc` 三个后端下编译零警告且测试 100% 通过。
5. **演进阶段态度**：全新构建期无历史兼容包袱，优先保证接口正交性、类型安全性与架构精简度，不保留废弃垫片。

## 4. 代码职责

为支持多模块并行演进且避免包级 `moon.pkg` 与 `pkg.generated.mbti` 冲突，源码在 `src/` 下按单向无环子包分层组织（具体内部模块细节在各实施任务设计方案中演进，严禁反向跨层依赖或循环依赖）：

- 基础几何与增量变更契约层（坐标、尺寸、帧结果与像素网格对齐）；
- 布局样式描述层（盒模型、Flexbox 与 Grid 轨道/定位样式类型，置于具体求解器下层以供统一节点树持有）；
- 文本测量接口与测量缓存层（同步测量/释放契约、UTF-16 文本几何查询契约及确定性虚拟测量测试桩）；
- Arena 布局树、响应式同步、脏传播与开放子项求解分派底座；
- Flexbox 与 CSS Grid 约束求解层（通过下层开放分派接口实现无环嵌套互操作）；
- 扁平二进制帧序列化层（面向 Native FFI 批量传输）；
- `src/`（根包 `fluxionlab/layout`）：轻量统一门面（Facade）。

## 5. 编码与修改原则

1. **根因修复原则**：遇到几何偏差、像素裂缝、缓存错位或销毁残留时，必须在约束求解状态机与生命周期所有权层面定位根因，不得用“兜底全树强制重算”掩盖增量缺陷。
2. **生成文件纪律**：所有 `pkg.generated.mbti` 由 `bash scripts/update-mbti.sh` 自动生成并纳入 Git 跟踪，严禁手工编辑，亦严禁不带路径裸跑 `moon info` 触碰 `.deps/delta`。
3. **MoonBit 类型与内存铁律**：公开函数写明完整类型签名；内部句柄优先使用 `#valtype` 代数整型且不对外暴露裸下标伪造入口；带 `Eq` 的结构严禁混入 `NaN`。
4. **外部仓库只读纪律**：上游 `fluxionlab/delta`（工作区软链 `.deps/delta`）对本仓库严格只读，严禁修改本仓库之外的任何文件。

## 6. 调研入口

- **本仓与跨仓权威规范**：`docs/agent-project-profile.md`、`docs/l2-architecture-and-seam-contract.md`、`AGENTS.md`、`scripts/ci.sh`。
- **上游 `@delta` 接口契约（严格只读）**：`.deps/delta/src/pkg.generated.mbti` 及 `.deps/delta/src/{core,patch,list}/pkg.generated.mbti`（运行 `bash scripts/ensure-deps.sh` 后自动就绪；留意 `Runtime::try_create_child_scope` 的显式和环境作用域语义、`autorun_with_options` 调度器注入及 `Atom`/`Computed` 类型分离特性）。
- **外部算法行为参考**：W3C CSS Flexible Box Layout / CSS Grid Layout 规范，以及业界 Taffy / Yoga 的标准几何一致性用例语义。

## 7. 测试与运行环境

- **标准门禁命令（A 类可执行验收契约）**：
  ```bash
  bash scripts/ci.sh
  ```
  依次强制检查：`.deps/delta` 工作区链接、`moon fmt --check`、全子包 `.mbti` 接口零漂移且无未跟踪残留、三后端（`native` / `js` / `wasm-gc`）`moon check --deny-warn` 与 `moon test` 全量通过，以及上游 `.deps/delta` 零改动。
- **外部资源与并发说明**：全部测试均为纯内存确定性计算（使用确定性虚拟文本测量桩），无需 OS 窗口、字体文件或图形上下文，支持多个 Git worktree 完全并行独立执行 `bash scripts/ci.sh`。
