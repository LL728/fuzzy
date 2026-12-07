///|
/// 内部工具：两个 `Double` 的较大值。
fn max_double(a : Double, b : Double) -> Double {
  if a > b {
    a
  } else {
    b
  }
}

///|
/// 内部工具：`a` 的词集里去掉在 `b` 中出现过的词，结果保持码点序。
fn token_difference(a : String, b : String) -> Array[String] {
  let ta = unique_sorted_tokens(a)
  let tb = unique_sorted_tokens(b)
  let out : Array[String] = []
  for i = 0; i < ta.length(); i = i + 1 {
    if !has_token(tb, ta[i]) {
      out.push(ta[i])
    }
  }
  out
}

///|
/// 词级组合：取 `token_sort_ratio` 与 `token_set_ratio` 的较大者。
///
/// 与 `RapidFuzz fuzz.token_ratio` 同义（它本身也只是这两个函数的 `max`，
/// 见 `fuzz_py.py:509`），差别仅在于本包不复用 `score_cutoff` 剪枝，因此
/// 在夹具上逐值一致（见 `fuzz_wbtest.mbt`）。
pub fn token_ratio(a : String, b : String) -> Double {
  let sorted = token_sort_ratio(a, b)
  let set = token_set_ratio(a, b)
  if sorted > set {
    sorted
  } else {
    set
  }
}

///|
/// 词级部分匹配的组合：`max(partial_token_sort_ratio, partial_token_set_ratio)`。
///
/// 口径按 `RapidFuzz fuzz.partial_token_ratio`（`fuzz_py.py:668`）：
/// - 两侧有共同词 → `1.0`
/// - 否则先算「排序后整串」的 `partial_ratio`；若两侧的分词数恰好等于各自差集大小
///   （即两侧没有共同词、算第二遍是同一件事），直接返回
/// - 否则再与「两边差集之间」的 `partial_ratio` 取大
///
/// 私有：只被 [`wratio`] 使用，RapidFuzz 的公开 API 里它也只是 `WRatio` 的内部依赖。
fn partial_token_ratio(a : String, b : String) -> Double {
  let split_a = split_tokens(a)
  let split_b = split_tokens(b)
  let set_a = unique_sorted_tokens(a)
  let set_b = unique_sorted_tokens(b)
  let mut common = false
  for i = 0; i < set_a.length(); i = i + 1 {
    if has_token(set_b, set_a[i]) {
      common = true
    }
  }
  if common {
    return 1.0
  }
  let diff_ab = token_difference(a, b)
  let diff_ba = token_difference(b, a)
  let first = partial_ratio(
    join_tokens(sorted_tokens(a)),
    join_tokens(sorted_tokens(b)),
  )
  if split_a.length() == diff_ab.length() &&
    split_b.length() == diff_ba.length() {
    return first
  }
  max_double(first, partial_ratio(join_tokens(diff_ab), join_tokens(diff_ba)))
}

///|
/// 加权组合打分，对应 `RapidFuzz fuzz.WRatio`（`fuzz_py.py:751`）。
///
/// 口径（`UNBASE_SCALE = 0.95`）：
/// - 任一侧为空 → `0.0`（RapidFuzz 为兼容 FuzzyWuzzy 显式返回 0，两个空串也是 0）
/// - `len_ratio = max(len) / min(len)`（按码点计）
/// - `len_ratio < 1.5`：`max(ratio, token_ratio * 0.95)`
/// - 否则 `PARTIAL_SCALE = 0.9`（`len_ratio <= 8.0`）或 `0.6`，
///   结果 `max(ratio, partial_ratio * PARTIAL_SCALE, partial_token_ratio * 0.95 * PARTIAL_SCALE)`
///
/// 注意：`partial_ratio` 是 RapidFuzz 的下界（见 `fuzz.mbt` 的 [`partial_ratio`]），
/// 所以本函数在 `len_ratio >= 1.5` 的分支上同样是下界；`len_ratio < 1.5` 的分支只用到
/// 整串与词级的精确函数，与 RapidFuzz 逐值一致（两者都有对拍用例）。
pub fn wratio(a : String, b : String) -> Double {
  let la = code_point_len(a)
  let lb = code_point_len(b)
  if la == 0 || lb == 0 {
    return 0.0
  }
  let len_ratio = if la > lb {
    la.to_double() / lb.to_double()
  } else {
    lb.to_double() / la.to_double()
  }
  let end_ratio = Metric::Indel.normalized_similarity(a, b)
  if len_ratio < 1.5 {
    return max_double(end_ratio, token_ratio(a, b) * 0.95)
  }
  let partial_scale = if len_ratio <= 8.0 { 0.9 } else { 0.6 }
  let with_partial = max_double(end_ratio, partial_ratio(a, b) * partial_scale)
  max_double(with_partial, partial_token_ratio(a, b) * 0.95 * partial_scale)
}

///|
/// 快速组合打分，对应 `RapidFuzz fuzz.QRatio`（`fuzz_py.py:828`）。
///
/// 与 `normalized_similarity(..., Metric::Indel)` 口径相同，唯一差别是
/// **两个空串返回 `0.0`**（RapidFuzz 为兼容 FuzzyWuzzy 的 issue #110 如此约定），
/// 而 `ratio("", "")` 是 `1.0`。
pub fn qratio(a : String, b : String) -> Double {
  if code_point_len(a) == 0 || code_point_len(b) == 0 {
    return 0.0
  }
  Metric::Indel.normalized_similarity(a, b)
}
