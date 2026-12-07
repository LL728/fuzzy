# AGENTS.md — LL728/fuzzy

MoonBit 的模糊匹配库。功能 1-16 全部实现：归一化打分 + Metric 调度 + Top-K 候选检索 +
`extract_*` 便捷接口 + 部分匹配打分 + n-gram 索引 + 组合打分与对齐 + 编辑操作序列 +
惰性提取与成对矩阵 + 前缀/后缀距离 + 记录型匹配与分组 + BK-tree / Trie + 示例与基准。
当前版本 `0.3.0`（开发中，mooncakes 上最新为 `0.2.0`；`0.1.0` 是首个可用版本），公开 API 以 `README.md` 为准。

目录结构：根包是库本体（`*.mbt` + `*_wbtest.mbt`）；`examples/basic`、`examples/cli`、
`examples/dedupe`、`examples/panel`、`bench` 是同一个模块里的可执行包
（`moon.pkg` 里 `pkgtype(kind: "executable")`），不属于公开 API，也不要被别的包 import。

## 命令

在仓库根目录执行：

```bash
moon fmt --check                          # 格式门禁
moon check --target wasm-gc --deny-warn   # 警告即失败
moon test --target wasm-gc                # 主测试后端
moon test --target js
moon info && moon fmt                     # 改完 API 后的收尾
```

## 工具链陷阱（当前 moon 0.1.20261104）

- `moon fmt` **不接受 `--target`**；写 `moon fmt --check --target wasm-gc` 会报
  `unexpected argument '--target'`。CI 里用 `moon fmt --check`。
- MoonBit **不支持 `1e-9` 这种科学计数法字面量**（`unexpected token id`），写 `0.000000001`。
- 空 Map 不能写 `let m : Map[K, V] = {}`（`ambiguous_braces` 错误），用 `Map([])`。
- `} derive(Debug, Eq, Hash)` 旧语法已弃用，改用 `#derive(Debug, Eq, Hash)` 放在声明前；
  `derive(Show)` 也已弃用。注意派生 trait 会触发 `implicit_impl_as_method` 警告
  （`--deny-warn` 下是错误），需要额外 `pub extend ... with ...::{...}` 声明。
  当前 `Metric` 刻意不派生任何 trait，靠 `Metric::name()` 输出可读名。
- `@test` 包里**没有 `assert_true`**；用 `assert_eq(cond, true)`。`Option::is_none()`
  已弃用，用 `x is None`。
- `Int` 在当前工具链中就是 `Int32`（`.mbti` 里显示 `Int32`），数组长度与下标都是 `Int32`。
- **泛型参数要写在函数名前面**：`fn[T] foo(x : T)` / `pub fn[T] top_k(...)`；写成
  `fn foo[T](...)` 会报 `Parse error, unexpected fn foo[T]`。
- `Array::new(capacity=...)` 已弃用（`--deny-warn` 下报错），用构造器写法 `Array(capacity=k)`。
- 泛型测试辅助函数里不要用 `@test.assert_eq(arr[i].0, ...)`：它对 `A` 要求 `Debug + Eq`，
  且会 raise（`fn` 签名里没有 error 就得跟着改）。用 `abort` + `Eq` 约束，或把辅助函数写成
  `-> Unit raise`。
- **`Double::from_int` 已弃用**（最新工具链报 `Use x.to_double()`，`--deny-warn` 下整片失败，
  本地旧工具链不报、所以本地绿 ≠ CI 绿）。写 `x.to_double()`。
- **`ref` 是保留字**，不能当变量名（错误码 0035）；改名即可。
- **断行写算术表达式**（行首是 `-`、`/`）会报 `Parse error, unexpected token infix`，写在同一行。
- **`String` 没有 `to_int`**，示例里手写逐位解析（见 `examples/cli`）。
- **`moon run --target js -- 参数` 拿不到参数**：`@env.args()` 只返回脚本路径；
  需要命令行参数时用 `--target wasm-gc`。
- `moon run --target native` 需要 MSVC Build Tools；未安装时跳过，native 以 CI 结果为准。
- 可执行包在同一模块里时，`moon.pkg` 要写 `pkgtype(kind: "executable")`；包名不能与
  `moonbitlang/core/bench` 之类重名，否则触发 `Duplicate alias` 警告（`--deny-warn` 下即失败），
  用 `@别名` 解决：`"moonbitlang/core/bench" @bench_core`。

## 代码约定

1. **长度一律用 `code_point_len`**（`String::to_array().length()`），禁止用
   `String::length()` 或字节索引切 UTF-8。
2. 归一化统一走 `normalize_distance(distance, max_length)`：`1 - d/max_length`，夹到 `[0,1]`，
   `max_length == 0` 返回 `1.0`。新增算法要复用这个函数，不要自己写公式。
3. `Metric::Hamming` 不等长时 `hamming_distance` 返回 `None`，`Metric::distance` 中止并给出
   具名错误信息，`Metric::distance_opt` 返回 `None`。不要改成「补位后返回一个数值」。
4. 单文件 ≤ 400 行，超出就按算法拆分（源码文件都在 150 行以内；
   `rapidfuzz_vectors_wbtest.mbt` 是生成夹具，378 行属例外）。
5. **Top-K 必须走堆，不许改成全排序**：`topk.mbt` 里的 `TopKHeap`（`offer` / `is_full` /
   `worst_score` / `into_result`）是**唯一**堆实现，`top_k` 与 `Index::search` 共用它；
   堆序在 `entry_is_worse`（分数低更差；同分下**下标大**更差，这样输出才能按下标升序）。
   打分一律复用 `Metric::normalized_similarity_opt`，`None` 的候选跳过而不是中止整批。
   不要为了索引再造第二份堆。
6. **索引只裁剪候选，不改变结果集**：`Index::search` 与 `top_k` 必须逐项相同，靠
   「池外候选算上界、上界低于当前门槛才跳过」保证。上界改动必须先在随机数据上验证
   不违反（历史上 `max(|G1|,|G2|)/q` 形式的 q-gram 界就被证伪过），再改 `index.mbt`。
   q-gram 下界**只对 Levenshtein 成立**；`LCSseq`（`max_len - LCS`）与 `Indel`
   （`len_a + len_b - 2*LCS`）不是编辑距离、与 Levenshtein 无单调关系，`DamerauLevenshtein` /
   `OSA` 因一次对换只花 1 次编辑却破坏超过 n 个 gram——这五个都只能用长度差下界。
   反例与推导见 `docs/index-precision.md`（`query="beac"`、候选 `"bcec"`：LCSseq 距离 1 < q-gram 下界 1.5）。
7. 每个功能一个提交，提交信息写清改的是哪个功能。
8. **示例与基准不得挪进 CI 必跑步骤**（`bench` 跑一次要几秒），CI 只跑六步门禁。

## 对拍夹具

`rapidfuzz_vectors_wbtest.mbt`（距离与相似度，8 个算法）、`fuzz_vectors_wbtest.mbt`
（`partial_ratio` / `token_sort_ratio` / `token_set_ratio`）、`records_vectors_wbtest.mbt`
（`match_records` 的多字段加权）与 `weighted_vectors_wbtest.mbt`
（加权 Levenshtein，29 组 × 6 组权重）都是**生成物，不要手改**：

```bash
python -m pip install rapidfuzz
python tools/rapidfuzz_reference.py    # 一次重新生成上面四个夹具（参考版本 3.14.7）
```

`parity_wbtest.mbt` 用容差 `1e-9` 逐项比对 8 个算法的距离与相似度。改算法实现后必须重跑
`moon test --target wasm-gc`，并在提交说明里写清对拍结果。

## 不可逆操作

`git push`、`moon publish`、改仓库设置必须先拿到用户点名授权；发布前先 `--dry-run`，
成功后独立验证注册表索引（见工作区 AGENTS.md）。
