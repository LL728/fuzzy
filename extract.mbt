///|
/// 取与 `query` 最相似的那一个候选。等价于 `top_k(choices, query, 1, 0.0, metric, key)`
/// 的首元素，不做任何额外的检索逻辑。
///
/// - 候选集为空（或 `k` 截断后无结果）时返回 `None`
/// - 分数相同仍按原始下标升序，所以同样的输入必得同样的输出
/// - `Metric::Hamming` 遇到长度不等的候选得到 `None`，该候选被跳过；若全部候选都不等长，
///   同样返回 `None`（不中止）
pub fn[A] extract_one(
  choices : Array[A],
  query : String,
  metric : Metric,
  key : (A) -> String,
) -> (A, Double)? {
  let top = top_k(choices, query, 1, 0.0, metric, key)
  if top.length() == 0 {
    None
  } else {
    Some(top[0])
  }
}

///|
/// 取所有分数 `>= score_cutoff` 的候选，按分数降序、同分按原始下标升序。
///
/// 等价于 `top_k(choices, query, choices.length(), score_cutoff, metric, key)`：
/// 没有返回条数上限，长度等于通过 cutoff 的候选数（`None` 候选不计入）。
pub fn[A] extract_all(
  choices : Array[A],
  query : String,
  score_cutoff : Double,
  metric : Metric,
  key : (A) -> String,
) -> Array[(A, Double)] {
  top_k(choices, query, choices.length(), score_cutoff, metric, key)
}

///|
/// `top_k` 的预处理版本：`query` 与每个候选的 `key` 都先过一遍 `processor`，
/// 其余语义（堆、同分按下标升序、`score_cutoff` 闭区间）与 [`top_k`] 完全相同。
pub fn[A] top_k_with(
  choices : Array[A],
  query : String,
  k : Int32,
  score_cutoff : Double,
  metric : Metric,
  key : (A) -> String,
  processor : (String) -> String,
) -> Array[(A, Double)] {
  top_k(choices, processor(query), k, score_cutoff, metric, fn(c) {
    processor(key(c))
  })
}

///|
/// `extract_one` 的预处理版本，等价于 `top_k_with(..., k = 1, ...)` 取首元素。
pub fn[A] extract_one_with(
  choices : Array[A],
  query : String,
  metric : Metric,
  key : (A) -> String,
  processor : (String) -> String,
) -> (A, Double)? {
  let top = top_k_with(choices, query, 1, 0.0, metric, key, processor)
  if top.length() == 0 {
    None
  } else {
    Some(top[0])
  }
}

///|
/// `extract_all` 的预处理版本，等价于不限条数的 `top_k_with`。
pub fn[A] extract_all_with(
  choices : Array[A],
  query : String,
  score_cutoff : Double,
  metric : Metric,
  key : (A) -> String,
  processor : (String) -> String,
) -> Array[(A, Double)] {
  top_k_with(
    choices,
    query,
    choices.length(),
    score_cutoff,
    metric,
    key,
    processor,
  )
}

///|
/// `extract_iter` 的内部状态：**首次拉取时才扫描候选**，之后按堆的输出顺序逐条产出。
///
/// 用结构体持有 `mut` 字段而不是可变局部变量，是为了让 `Iter::new` 的闭包能安全捕获它。
priv struct ExtractIterState[A] {
  choices : Array[A]
  query : String
  k : Int32
  score_cutoff : Double
  metric : Metric
  key : (A) -> String
  mut items : Array[(A, Double)]
  mut ready : Bool
  mut cursor : Int32
}

///|
/// 取下一个元素；第一次调用时才真正扫描候选集。
fn[A] ExtractIterState::pull(self : ExtractIterState[A]) -> (A, Double)? {
  if !self.ready {
    self.items = if self.k <= 0 {
      []
    } else {
      top_k(
        self.choices,
        self.query,
        self.k,
        self.score_cutoff,
        self.metric,
        self.key,
      )
    }
    self.ready = true
  }
  if self.cursor >= self.items.length() {
    return None
  }
  let item = self.items[self.cursor]
  self.cursor = self.cursor + 1
  Some(item)
}

///|
/// 惰性版的 Top-K 提取：返回 `Iter[(A, Double)]`，只在**真正消费**时才扫描候选。
///
/// 语义与 `top_k(choices, query, k, score_cutoff, metric, key)` 完全一致——
/// 同样走 `TopKHeap`、同样按分数降序同分按下标升序、同样只保留 `k` 条——
/// 差别只在「什么时候算」和「内存里留几条」：
///
/// - `k <= 0` 时产出 0 条，且**一次也不调用 `key`**
/// - 首次拉取时扫描一遍全部候选，堆里始终只有 `k` 条（O(k) 内存），
///   但候选总扫描量仍是 O(n)：扫描完才产出第一条，不是「边扫边吐」
/// - 不做「堆顶低于 `score_cutoff` 就提前结束」的剪枝：候选未按分数排序，
///   堆顶低于阈值**不能**推出后续候选都低于阈值，那个判据在数学上不成立
///   （`AGENTS.md` 与本函数的 docstring 均记录这一点）

///|
/// 说明：`Iter::new` 在新版 moonbitlang/core 中已标记为弃用（`#alias(new, deprecated=...)`），
/// 新写法是 `Iter(f, size_hint=...)`。但本包需同时兼容旧工具链（无 `Iter::Iter` 构造函数），
/// 故保留 `Iter::new` 并用 `#warnings("-deprecated")` 局部抑制该告警——与上游 core 自己的
/// 迁移测试 `builtin/iterator_constructor_test.mbt` 用法一致。
#warnings("-deprecated")
pub fn[A] extract_iter(
  choices : Array[A],
  query : String,
  k : Int32,
  score_cutoff : Double,
  metric : Metric,
  key : (A) -> String,
) -> Iter[(A, Double)] {
  let state = ExtractIterState::{
    choices,
    query,
    k,
    score_cutoff,
    metric,
    key,
    items: [],
    ready: false,
    cursor: 0,
  }
  let hint = if k <= 0 { 0 } else { min_int(k, choices.length()) }
  Iter::new(fn() { state.pull() }, size_hint=hint)
}
