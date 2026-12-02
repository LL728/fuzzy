# AGENTS.md — LL728/fuzzy

MoonBit 的模糊匹配库。当前实现开发任务说明的功能 1、2、3（归一化打分 + Metric 调度 + Top-K
候选检索）；功能 4-7（`extract_*`、部分匹配打分、n-gram 索引、示例基准）尚未实现。API 在功能 4-7
落地前不承诺稳定。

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

## 代码约定

1. **长度一律用 `code_point_len`**（`String::to_array().length()`），禁止用
   `String::length()` 或字节索引切 UTF-8。
2. 归一化统一走 `normalize_distance(distance, max_length)`：`1 - d/max_length`，夹到 `[0,1]`，
   `max_length == 0` 返回 `1.0`。新增算法要复用这个函数，不要自己写公式。
3. `Metric::Hamming` 不等长时 `hamming_distance` 返回 `None`，`Metric::distance` 中止并给出
   具名错误信息，`Metric::distance_opt` 返回 `None`。不要改成「补位后返回一个数值」。
4. 单文件 ≤ 400 行，超出就按算法拆分（源码文件都在 150 行以内；
   `rapidfuzz_vectors_wbtest.mbt` 是生成夹具，308 行属例外）。
5. **Top-K 必须走堆，不许改成全排序**：`topk.mbt` 用容量 `k` 的最小堆，靠
   `entry_is_worse` 维护堆序（分数低更差；同分下**下标大**更差，这样输出才能按下标升序）。
   打分一律复用 `Metric::normalized_similarity_opt`，`None` 的候选跳过而不是中止整批。
6. 每个功能一个提交，提交信息写清改的是哪个功能。

## 对拍夹具

`rapidfuzz_vectors_wbtest.mbt` 是**生成物，不要手改**：

```bash
python -m pip install rapidfuzz
python tools/rapidfuzz_reference.py    # 重新生成 29 组夹具（参考版本 3.14.7）
```

`parity_wbtest.mbt` 用容差 `1e-9` 逐项比对 8 个算法的距离与相似度。改算法实现后必须重跑
`moon test --target wasm-gc`，并在提交说明里写清对拍结果。

## 不可逆操作

`git push`、`moon publish`、改仓库设置必须先拿到用户点名授权；发布前先 `--dry-run`，
成功后独立验证注册表索引（见工作区 AGENTS.md）。
