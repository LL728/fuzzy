# LL728/fuzzy

MoonBit 的模糊匹配与候选检索库。目标是把常见的「`(a, b) -> 数值`」两两比较，升级为
「从 10 万条候选里找出最像 query 的 10 条」——后者需要归一化打分、Top-K 候选提取、
n-gram 索引三层能力，现有 MoonBit 生态只提供第一层之前的算法本体。

- 许可证：Apache-2.0
- 目标后端：`wasm-gc`（同时通过 `js` 测试）
- 对标参考：RapidFuzz（Python/C++，MIT），只做对标与对拍，不拷贝其代码

## 当前进度

| 功能 | 状态 |
|---|---|
| 1 归一化编辑距离与相似度打分 | 已完成：边界测试 + RapidFuzz 对拍 |
| 2 Metric 枚举与 8 个算法的统一调度 | 已完成：每算法 ≥3 组用例；Hamming 不等长显式 `None` |
| 3 Top-K 候选检索 | 已完成：k 大小最小堆（`O(n log k)`）、cutoff 剪枝、同分按原始下标升序；与全排序结果对拍 |
| 4 `extract_one` / `extract_all` 便捷接口 | 已完成：`top_k` 上的薄封装，无新增检索逻辑 |
| 5 部分匹配打分（`partial_ratio` / `token_sort_ratio` / `token_set_ratio`） | 已完成：`token_*` 与 RapidFuzz 逐值一致；`partial_ratio` 是 RapidFuzz 的下界 |
| 6 n-gram 倒排索引加速 | 已完成：倒排表裁剪候选 + 按度量分族的距离下界守卫（只有 Levenshtein 用 q-gram 下界），结果与 `top_k` 逐项一致 |
| 7 示例与基准（10 万条候选对比暴力法/索引法） | 已完成：`examples/basic`、`examples/cli`、`bench/` 两场景实测 |

按开发任务说明建议的「增量开发、一次一个功能」，功能 1-7 全部实现：归一化打分、8 算法调度、
Top-K 候选检索、`extract_one` / `extract_all` 便捷接口、部分匹配打分、n-gram 倒排索引、
示例与基准。
`0.1.0` 是首个可用版本，公开 API 以本文档为准；破坏性调整会升版本号并同步改这里。

## 与生态里已有包的边界

| 已有包 | 它做什么 | 本包做什么 |
|---|---|---|
| `hiroyannnn/strsim` v0.2.1 | 8 个纯算法 `(a,b)->数值` | 复用算法思路，在其之上加归一化 + 检索层 |
| `Yoorkin/fuzzy-search` v0.1.1 | 线性子序列匹配，无打分 | 打分排序 + 索引加速，是不同问题 |
| `moonbit-community/fuzzy_match` v0.2.6 | 模糊字符串匹配 | 候选集提取 + Top-K（功能 3 起） |
| `albertoforni/symspell` v0.4.2 | 拼写纠错（删除索引） | 通用检索接口，场景不同、可互操作 |

本包的增量在「归一化打分层 + process 层（Top-K）+ n-gram 索引层」，这三层生态里都不存在。
功能 1、2 落在归一化打分层，功能 3 落在 process 层；算法本体与 strsim 同类但**独立实现**
（不引入依赖）。

## RapidFuzz 公开 API 覆盖率

对标 RapidFuzz 3.14.7 的三组公开 API，逐项对照（右两列的名字都能在 `pkg.generated.mbti` 里查到签名）：

| RapidFuzz 模块 | 它的公开 API | 本包对应 | 覆盖情况 |
|---|---|---|---|
| `distance` | Levenshtein / DamerauLevenshtein / OSA / Hamming / Jaro / JaroWinkler / LCSseq / Indel | `levenshtein_distance` / `damerau_levenshtein_distance` / `osa_distance` / `hamming_distance` / `jaro_similarity` / `jaro_winkler_similarity` / `lcsseq_distance` / `indel_distance` | 8 个全覆盖 |
| `fuzz` | `ratio` / `partial_ratio` / `token_sort_ratio` / `token_set_ratio` | `partial_ratio` / `token_sort_ratio` / `token_set_ratio` | 3 个覆盖；`ratio` 由 `normalized_similarity` 承担（同一口径的归一化相似度） |
| `process` | `extractOne` / `extract` / `cdist` / `pdist` | `extract_one` / `extract_all` | 2 个覆盖；`cdist` / `pdist` 未实现，理由：本包 API 面向「一条 query 对一批候选」的检索，批量两两矩阵要先定二维返回结构和大规模分配的内存契约，暂不做 |
| `utils`（不含在本表统计内） | 各种预处理与辅助 | — | 不覆盖：大小写折叠、Unicode 规范化按「调用方先归一化输入」处理 |

差异注脚（不能省略）：**`partial_ratio` 是 RapidFuzz 的下界**——RapidFuzz 用半全局对齐（两侧子串都能截断），
本包只枚举长串上的全长窗口与两端截断窗口，用 `python tools/partial_ratio_probe.py 426 20261204` 复测（2026-12-02）：426 组里 6 组不一致（1.4%），本包始终不高于它。
`token_sort_ratio` / `token_set_ratio` 与 RapidFuzz 逐值一致（容差 `1e-9`）。

## 安装

已发布到 mooncakes.io（`LL728/fuzzy@0.1.0`），`moon add LL728/fuzzy` 可用。三条接入路径：

1. **从注册表安装（推荐）**：

   ```bash
   moon add LL728/fuzzy
   ```

   ```toml
   # 或在消费方 moon.mod 里手写
   import {
     "LL728/fuzzy@0.1.0",
   }
   ```

2. **直接在本仓库开发/验证**：`git clone` 后在本目录跑 `moon test`。
3. **作为本地依赖接入其他工程**：用本地工作区（workspace）把本包挂成成员，已实跑验证：

   ```bash
   # 在消费方工程根目录（若已有 moon.mod）
   moon work init                              # 生成 moon.work
   moon work use D:\path\to\fuzzy              # 把本包加入 members
   ```

   `moon.work` 里需要同时包含 `.` 和本包路径，否则工具链会提示
   「that module is not listed as a workspace member」：

   ```toml
   members = [
     ".",
     "D:\\path\\to\\fuzzy",
   ]
   ```

   然后消费方 `moon.mod` 用版本化的 import（版本号要与 `fuzzy/moon.mod` 的 `version` 一致）：

   ```toml
   import {
     "LL728/fuzzy@0.1.0",
   }
   ```

   用到它的包在 `moon.pkg` 里声明（import 只能写在 `moon.pkg`，不能写在 `.mbt` 里）：

   ```toml
   import {
     "LL728/fuzzy" @fuzzy,
   }
   ```

## 运行环境

- **MoonBit 版本**：本仓库在 `moon 0.1.20261104` 上完成全部验证（`moon fmt` / `moon check` /
  `moon test` 与 `bench`）。低于该版本的工具链里 `moon fmt` 不接受 `--target`、科学计数法字面量
  不可用等限制见 `AGENTS.md` 的「工具链陷阱」一节；CI 跑的是安装脚本给的最新版，比本地更新，
  也全绿，因此**建议用 0.1.20261104 或更新的版本**，更旧的没有验证过。
- **平台限制**：`moon test --target native` 在 Windows 本机因缺 MSVC Build Tools 跑不了，
  native 后端只由 CI 的「测试（native）」步骤（`ubuntu-latest` 自带 gcc）覆盖，当前结论 `success`
  （run `46865160002`）。本地能稳定验证的后端是 `wasm-gc`（主）与 `js`（次）。
- **输入规模上限**：`DamerauLevenshtein`（完整版）是全矩阵实现，长串会分配 `O(nm)` 内存；
  数千码点级别的文本请改用 Levenshtein 或分段处理（同见「已知限制」）。
  其余算法为 `O(nm)` 时间、`O(m)` 或 `O(n+m)` 空间，`top_k` 额外占 `O(k)` 的堆。

## 快速开始

下面是 `cmd/main` 的完整可运行代码（已在消费方工程里 `moon run cmd/main --target js` 实跑，
行尾注释与后面的输出块都是实际打印结果）：

```moonbit
///|
fn main {
  // 功能 1：Levenshtein 归一化相似度，范围 [0.0, 1.0]
  println(@fuzzy.levenshtein_normalized_similarity("kitten", "sitting")) // 0.5714285714285714
  println(@fuzzy.levenshtein_normalized_similarity("abc", "abc")) // 1（Double 1.0 的打印形式）
  println(@fuzzy.levenshtein_normalized_similarity("", "abc")) // 0

  // 功能 2：按算法名分派，distance 返回原始距离
  println(@fuzzy.distance("kitten", "sitting", @fuzzy.Metric::Levenshtein)) // 3
  println(@fuzzy.distance("CA", "ABC", @fuzzy.Metric::DamerauLevenshtein)) // 2（完整 DL）
  println(@fuzzy.distance("CA", "ABC", @fuzzy.Metric::OSA)) // 3（受限 DL，不支持多步对换）
  println(
    @fuzzy.normalized_similarity("MARTHA", "MARHTA", @fuzzy.Metric::JaroWinkler),
  ) // 0.9611111111111111

  // Hamming 只在等长时有定义，不等长返回 None
  match @fuzzy.hamming_distance("abc", "ab") {
    Some(d) => println("Hamming 距离=\{d}")
    None => println("长度不等，Hamming 无定义")
  }

  // 功能 3：从候选里取前 k 条（分数降序，同分按原始下标升序）
  let choices : Array[String] = ["moonshot", "moon", "month", "mars", "mood"]
  let top = @fuzzy.top_k(
    choices,
    "moon",
    3,
    0.5,
    @fuzzy.Metric::Levenshtein,
    fn(s) { s },
  )
  println("Top-3:")
  for item in top {
    println("  \{item.0} => \{item.1}")
  }
}
```

`moon run cmd/main --target js` 的实际输出（`month` 与 `moon` 的距离是 3，分数 0.4，被 cutoff 0.5 挡掉）：

```text
0.5714285714285714
1
0
3
2
3
0.9611111111111111
长度不等，Hamming 无定义
Top-3:
  moon => 1
  mood => 0.75
  moonshot => 0.5
```

## API

打分层（功能 1）：

| 函数 | 说明 |
|---|---|
| `code_point_len(a)` | 码点长度。所有长度相关计算都用它，不用 `String::length()` |
| `levenshtein_distance(a, b) -> Int` | Levenshtein 编辑距离（替换代价 1），`O(nm)` 时间、`O(m)` 空间 |
| `normalize_distance(distance, max_length) -> Double` | `1.0 - distance / max_length`，夹到 `[0,1]`；`max_length == 0` 返回 `1.0` |
| `levenshtein_normalized_similarity(a, b) -> Double` | 功能 1 的主入口 |

调度层（功能 2）：

| 接口 | 说明 |
|---|---|
| `Metric::{Levenshtein, DamerauLevenshtein, OSA, Hamming, Jaro, JaroWinkler, LCSseq, Indel}` | 8 个算法 |
| `Metric::distance(self, a, b) -> Double` | 原始距离；Hamming 不等长时中止并给出具名错误信息 |
| `Metric::distance_opt(self, a, b) -> Double?` | 同上，但 Hamming 不等长返回 `None` |
| `Metric::normalized_similarity(self, a, b) -> Double` | 归一化相似度 |
| `Metric::normalized_similarity_opt(self, a, b) -> Double?` | 同上，可恢复版本 |
| `Metric::name(self) -> String` | 算法名，便于日志与 CLI |
| `distance(a, b, metric)` / `normalized_similarity(a, b, metric)` | 自由函数形式的同一入口 |
| `Metric::Jaro` / `Metric::JaroWinkler` 的 `distance` | 定义为 `1 - 相似度`，与 RapidFuzz 一致 |

单个算法也可直接调用：`hamming_distance`、`osa_distance`、
`damerau_levenshtein_distance`、`jaro_similarity`、`jaro_winkler_similarity`、
`lcs_length`、`lcsseq_distance`、`indel_distance`。

### 检索层（功能 3）

| 函数 | 说明 |
|---|---|
| `top_k(choices, query, k, score_cutoff, metric, key) -> Array[(A, Double)]` | 从候选集里取分数最高的前 `k` 条。`key : (A) -> String` 指定候选上参与比较的文本 |

语义（都有测试覆盖）：

- 输出顺序：**分数降序**；分数相同时按候选的**原始下标升序**。
- `k <= 0` 或候选集为空 → 返回空数组；`k` 大于候选数 → 返回全部（仍按上述顺序）。
- 保留条件是 `score >= score_cutoff`，即**等于** cutoff 的候选不会被丢掉。
- 打分复用 `Metric::normalized_similarity_opt`，返回 `None` 的候选（目前只有 Hamming 遇不等长）
  **跳过该候选继续检索**，不会中止整批。
- 实现是容量为 `k` 的**最小堆**，只有比堆顶更优的候选才进入堆并下沉，不做全表排序；
  最终只对堆内这 `k` 条排序，因此比较成本是 `O(n log k)` 而不是 `O(n log n)`。
- 若出现 NaN 分数，堆序不可传递，结果无定义（正常输入不会产生 NaN：所有算法都在 `[0,1]` 内）。

### 便捷接口（功能 4）

| 函数 | 说明 |
|---|---|
| `extract_one(choices, query, metric, key) -> (A, Double)?` | 取最相似的一个。等价于 `top_k(..., k=1, cutoff=0.0)` 的首元素；候选集为空（或全部被跳过）返回 `None` |
| `extract_all(choices, query, score_cutoff, metric, key) -> Array[(A, Double)]` | 取所有 `>= score_cutoff` 的候选，降序、同分按下标升序；长度 = 通过 cutoff 的候选数 |

两者都是 `top_k` 的薄封装，`k` 分别取 `1` 和 `choices.length()`，没有额外的检索逻辑，
因此与 `top_k` 的结果逐项一致（测试里按 1e-9 逐一比对）。

### 部分匹配层（功能 5）

| 函数 | 说明 |
|---|---|
| `partial_ratio(a, b) -> Double` | 以较短串长度为窗口在较长串上滑动，取窗口内 Indel 归一化相似度的最大值 |
| `token_sort_ratio(a, b) -> Double` | 切词 → 码点序排序 → 单空格拼接 → Indel 归一化相似度 |
| `token_set_ratio(a, b) -> Double` | 取交集 / 差集组合的三个分数最大值；子集关系直接 `1.0` |

口径细节：

- **`partial_ratio` 的窗口集**：长串上长度恰为短串长度的全部窗口（起点 `0..m-n`），
  外加长串两端的截断窗口（长度 `1..n-1` 的前缀与后缀）。双空返回 `1.0`、单边空返回 `0.0`。
- **与 RapidFuzz 的关系**：RapidFuzz 的 `fuzz.partial_ratio` 允许**两侧子串都截断**（半全局对齐），
  对齐集合是本包的超集，因此本包的分数是它的**下界**。47 组夹具上两者逐值相同；
  另用 `python tools/partial_ratio_probe.py` 在 426 组确定性样例（多词、空白变体、中文）上复测（2026-12-02，seed 20261204）：6 组不一致（1.4%），且本包始终不高于它；换 seed 复测为 1/426、4/426，1000 组为 10/1000，差异是稀疏长尾而非系统性偏差。
  需要完全一致的分数时得实现半全局对齐，本包不提供。
- **`token_sort_ratio` / `token_set_ratio`** 与 RapidFuzz 的 `fuzz` 同名函数在夹具上逐值一致
  （容差 `1e-9`），切词按 Unicode 空白，排序按**码点序**（不是 UTF-16 码元序，
  这样增补平面字符的顺序与 Python 一致）。
- 三个函数都不做大小写折叠与 Unicode 规范化。

### 索引层（功能 6）

| 接口 | 说明 |
|---|---|
| `Index::build(choices, n, key) -> Index[A]` | 建倒排索引：把每个候选的 `key` 文本拆成码点 n-gram，记录「gram → 候选下标」；`n` 常用 3，`< 1` 时按 1 处理 |
| `Index::search(self, query, k, score_cutoff, metric) -> Array[(A, Double)]` | 检索；结果与 `top_k(choices, query, k, score_cutoff, metric, key)` 逐项相同 |

实现与边界：

- 候选池是 query 的 n-gram 命中候选的并集，池内候选直接算精确分数；排序复用 `topk.mbt` 的同一个
  `TopKHeap`，不是第二份堆实现。
- **候选池为空时退回全量扫描**（query 短于 `n`、或 gram 全部未命中都会走到这里），不会返回空结果。
- **裁剪逐条判定，不整批退回**：池外候选先算上界，上界低于当前门槛（堆满时是堆顶分数，未满时是
  `score_cutoff`）就跳过、不算精确分数；上界达到或超过门槛才补算。被跳过的候选分数严格小于门槛，
  既不可能高于堆内任何一条，也不会与门槛同分，因此结果集与 `top_k` 完全一致。上界有两种：
  - 长度上界：`sim <= 1 - |Δlen| / 分母`（对 8 个算法都成立）；
  - q-gram 上界：与 query 没有任何共同 n-gram 时 `d >= (len_query - n + 1) / n`，换算成相似度上界。
    这个下界对 Levenshtein / LCSseq / Indel 成立；DamerauLevenshtein / OSA 一次对换只算 1 次编辑、
    却能破坏超过 n 个 gram，因此它们只用长度上界。
- **Jaro / JaroWinkler 没有可用的上界**（上界恒为 `1.0`），池外候选一律补算，等于线性扫描：
  正确性不受影响，只是这两个算法上没有加速。

#### 示例与基准（功能 7）

| 路径 | 说明 | 运行 |
|---|---|---|
| `examples/basic/` | 最小示例：`extract_one` 取最像的一条 + `top_k` 取前 3 名 | `moon run examples/basic --target js` |
| `examples/cli/` | 命令行检索：参数 `query [k] [metric]`，候选为内置数组 | `moon run examples/cli --target wasm-gc -- aple 4 Levenshtein` |
| `bench/` | 10 万条候选下 `top_k` 暴力法 vs `Index::search` | `moon run bench --target wasm-gc` |

`examples/basic` 的实际输出（两后端一致，已写进源码注释）：

```text
最像 aple 的候选是 apple，相似度 0.8
前 3 名（cutoff 0.4）：
  1. apple  0.8
  2. maple  0.8
  3. apple pie  0.4444444444444444
```

CLI 用 `wasm-gc` 跑是因为 `moon run --target js` 下 `@env.args()` 只拿到脚本路径、拿不到 `--` 之后的参数
（工具链行为，与本包无关）；`wasm-gc` 下参数正常传递。

基准实测（本机 AMD Ryzen 7 7435H、Windows、`moon 0.1.20261104`、debug 构建，2026-12-02 复测）：
绝对耗时取自一次代表性运行（每项 3 轮最小值），加速比取 5 次运行的中位数并给出区间——笔记本上有明显的
频率/后台噪声，单次读数会跳：

| 场景 | 候选平均长度 | query | `top_k` 暴力 | 索引建表 | `Index::search` | 单次检索加速（5 次中位数，区间） | 建表+1 次检索 vs 暴力 |
|---|---|---|---|---|---|---|---|
| 1 短候选（名字类） | 15 码点 | `moon bit fuzzy`（14） | 312.0 ms | 163.6 ms | 361.3 ms | 1.03 倍（0.84–1.08） | 1.68 倍 |
| 2 长候选（标题类） | 60 码点 | `qgram`（5） | 558.4 ms | 791.0 ms | 185.9 ms | 3.53 倍（3.37–3.63） | 1.75 倍 |

两个场景的 `Index::search` 结果都与 `top_k` 逐项相同（基准里逐条断言）。读数要点：

- 场景 2 索引快 3.5 倍左右，是因为 query 很短、候选很长，长度上界能排掉绝大多数候选；
- 场景 1 索引与暴力法基本打平（中位数 1.03 倍，区间下限还低于 1），因为长度彼此接近，
  上界几乎剪不掉东西，只多了一层判定开销；
- 建表很贵（`O(N·L)`），所以索引只在**同一候选集被检索多次**时才划算——场景 1、2 单算建表都亏。

## 归一化分母

| 算法 | `distance` 定义 | 归一化分母 |
|---|---|---|
| Levenshtein / DamerauLevenshtein / OSA / LCSseq | 见各自文档 | `max(len(a), len(b))` |
| Hamming | 逐位不同的个数 | `len(a)`（要求等长） |
| Indel | `len(a) + len(b) - 2*LCS` | `len(a) + len(b)` |
| Jaro / JaroWinkler | `1 - 相似度` | 自带归一化，不再二次换算 |

距离可能超过分母（例如 DamerauLevenshtein 的多步对换），`normalize_distance` 会把结果夹到
`[0.0, 1.0]`，不会出现负分。

## 边界与约定

1. **长度一律按码点**：`String::to_array().length()`。emoji 与增补平面字符各算 1，
   中文不会因为编码差异被多算。不用字节索引切 UTF-8。
2. **两边都空**：`levenshtein_normalized_similarity("", "") == 1.0`，各算法的 `normalized_similarity`
   同样返回 `1.0`。
3. **一边空、一边非空**：返回 `0.0`（Hamming 除外，返回 `None`）。
4. **Hamming 不等长**：`hamming_distance` 返回 `None`；`Metric::Hamming.distance` 中止并报
   `fuzzy: Hamming distance is undefined for strings of different code point lengths (...)`。
   本包**不**采用 RapidFuzz 3.x 的 `pad=True` 默认语义（补长到等长再比较），因为补位会把
   「长度不同」折算成一个数值，调用方无法区分。需要那种行为请显式改用 Levenshtein。
5. **Jaro-Winkler boost 阈值**：仅当 `jaro > 0.7` 时加成，前缀最多计 4 个码点，系数 0.1，
   与 RapidFuzz 的 `JaroWinkler.similarity` 一致（`abcdefgh` vs `abcdwxyz` 不加成）。
6. 打分层不做大小写折叠、不做 Unicode 规范化；需要时由调用方先归一化输入。
7. **Top-K 的取舍边界**（`top_k`）：`k <= 0` 与空候选集都返回 `[]`；`score_cutoff` 是闭区间的下界
   （`>=` 保留）；同分严格按候选原始下标升序，不依赖堆内顺序的稳定性；`None` 候选静默跳过。
8. **部分匹配的边界**（功能 5）：`partial_ratio` 双空 `1.0`、单边空 `0.0`；`token_sort_ratio` 遇全空白
   输入退化成空串比较（双空 `1.0`）；`token_set_ratio` 任一边没有词就返回 `0.0`，交集非空且有一边
   没有差集（子集关系）返回 `1.0`。切词只按 Unicode 空白，不做标点/大小写处理。

## 复杂度

| 算法 | 时间 | 空间 |
|---|---|---|
| Levenshtein | `O(nm)` | `O(m)` |
| OSA | `O(nm)` | `O(nm)` |
| DamerauLevenshtein（完整） | `O(nm)` | `O(nm)` |
| LCSseq / Indel | `O(nm)` | `O(m)` |
| Jaro / JaroWinkler | `O(nm)` 最坏（匹配窗口扫描） | `O(n+m)` |
| Hamming | `O(n)` | `O(n+m)`（码点数组） |
| `top_k`（功能 3） | `O(n log k)` 次堆比较 + 每个候选一次打分 | `O(k)`（堆）+ 单个候选的码点数组 |
| `partial_ratio` | 约 `m+n` 个窗口 × 每个窗口一次 Indel，`O((m+n)·n²)` | `O(n+m)` |
| `token_sort_ratio` | 切词排序 `O(k log k)` + 一次 Indel `O(nm)` | `O(n+m)` |
| `token_set_ratio` | 3 次 Indel 量级，`O(nm)` | `O(n+m)` |
| `Index::build` | `O(N·L)`（N 条候选、平均 L 码点） | `O(N·L)`（倒排表 + 缓存文本） |
| `Index::search` | `O(N)` 次上界判定 + 未被剪掉的候选各一次打分 | `O(k + N)` |

## 正确性验证

三道门禁（CI 跑同样的命令）：

```bash
moon fmt --check
moon check --target wasm-gc --deny-warn
moon test --target wasm-gc
```

> 任务说明里写的是 `moon fmt --check --target wasm-gc`，但当前工具链（`moon 0.1.20261104`）
> 的 `fmt` 子命令不接受 `--target`，会报 `unexpected argument`。因此这里用 `moon fmt --check`。

对拍 RapidFuzz：

- 夹具在 `rapidfuzz_vectors_wbtest.mbt`，共 29 组用例 × 8 个算法，断言 `|diff| <= 1e-9`；
- 夹具由 `tools/rapidfuzz_reference.py` 生成（`pip install rapidfuzz` 后
  `python tools/rapidfuzz_reference.py`），参考版本 RapidFuzz 3.14.7；
- 开发期另用 240 组随机用例（含中文与 emoji）在本地跑同一套对拍，全部通过；这 240 组未提交进
  仓库，脚本可用同一生成器复现。

Top-K 的验证方式（功能 3）：把同样一批候选用**全排序**独立实现一遍（`topk_wbtest.mbt` 里的
`brute_force_top_k`），在 7 种 metric × `k ∈ {1,3,5,100}` × `cutoff ∈ {0, 0.5, 1}` 共 84 种组合上
逐条比对候选与分数（容差 `1e-9`），另加 k=0、k 大于候选数、cutoff=1、同分下标升序、
Hamming 不等长跳过、`key` 取字段等用例。

当前 `moon test --target wasm-gc` 与 `--target js` 均为 78 个用例全绿。

部分匹配的对拍夹具在 `fuzz_vectors_wbtest.mbt`（同样由 `tools/rapidfuzz_reference.py` 生成，
47 组用例）：`token_sort_ratio` / `token_set_ratio` 与 RapidFuzz 逐值比对；
`partial_ratio` 比对两列，一列是按本包口径算出的参考值（逐值一致），一列是 RapidFuzz 的值
（断言本包不高于它）。

探针脚本 `tools/partial_ratio_probe.py` 用于复测 `partial_ratio` 与 RapidFuzz 的差异率（本文档中
「426 组里 6 组不一致」即由它产出），它需要 `rapidfuzz` 才能运行：`pip install rapidfuzz` 后
`python tools/partial_ratio_probe.py 426 20261204`。

若所在环境装不上 `rapidfuzz`（例如 PyPI 连接被重置、或所用镜像未收录该包），**验证不受影响**：
`moon test` 比对的是已提交的夹具文件 `rapidfuzz_vectors_wbtest.mbt` 与 `fuzz_vectors_wbtest.mbt`，
运行期不需要这个包；只有「重新生成夹具」或「复测差异率」两个动作才需要。

## 已知限制

- **码点粒度，不是字素簇**：`e` + 组合重音（两个码点）与 `é`（一个码点）视为不同长度。
  需要字素簇语义时请在调用前自行规范化。
- **索引的实际能力与边界**：`Index` 用码点 n-gram 倒排表裁剪候选，池外候选若被距离下界换算出的
  相似度上界判定为「不可能进前 k」就跳过。加速幅度取决于候选与 query 的长度关系：query 很短、
  候选很长时长度上界能排掉绝大多数候选（实测 3.5 倍左右）；长度彼此接近时上界几乎剪不掉东西，
  索引与暴力法打平甚至更慢（实测中位数 1.03 倍，区间 0.84–1.08）。Jaro / JaroWinkler 恒无加速。
- **索引精确性的适用范围**：索引**不改变结果集**——`Index::search` 与 `top_k` 的候选与分数逐项相同，
  对全部 8 个 metric 都成立。这一点由两类测试保证：一是 `index_wbtest.mbt` 的逐项一致性断言
  （8 metric × 多 k × 多 cutoff × 多候选集），二是**相似度上界不小于真实相似度**的直接断言
  （遍历成对样本，比较「上界 vs 真实值」）。
  距离下界按度量分族给出，**只有 Levenshtein 能用 q-gram 下界**（`(len_query - n + 1)/n`）；
  `LCSseq`（`max_len - LCS`）、`Indel`（`len_a + len_b - 2*LCS`）不是编辑距离，与 Levenshtein
  没有单调关系，因此只用长度差下界；`DamerauLevenshtein` / `OSA` 因一次对换只花 1 次编辑却破坏
  超过 n 个 gram，同样只用长度差下界；`Jaro` / `JaroWinkler` 无可用下界，恒为全量扫描。
  逐条对照、代表性输入与结果对照见 [`docs/index-precision.md`](docs/index-precision.md)。
- **`partial_ratio` 是 RapidFuzz 的下界**：RapidFuzz 用半全局对齐（两侧子串都能截断），
  本包只枚举长串上的全长窗口与两端截断窗口，因此分数可能更低（复测 426 组里 6 组不一致，1.4%）。
  `token_*` 两个函数与 RapidFuzz 逐值一致。
- **DamerauLevenshtein 是全矩阵实现**：长串（数千码点）会分配 `O(nm)` 内存，
  对超长文本请先用 Levenshtein 或分段。

## 许可证

Apache-2.0，见 `LICENSE`。

本项目的作者同意主办方在**保留作者署名**的前提下，将本项目用于赛事宣传、官网展示、社区文章、
技术分享和生态推广（依据《MoonBit 黑客松大赛章程》第七章「开源与成果提交要求」第 10 条）。
