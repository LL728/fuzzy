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
