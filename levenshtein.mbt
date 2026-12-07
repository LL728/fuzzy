///|
/// 文本的码点（code point）长度。
///
/// 本包所有与长度有关的计算都用它，而不是 `String::length()`：后者返回 UTF-16
/// 码元数，遇到 emoji、增补平面字符或需要代理对的中文字符会多算。
pub fn code_point_len(a : String) -> Int32 {
  a.to_array().length()
}

///|
/// 加权 Levenshtein 编辑距离（可恢复版本）：插入、删除、替换各按 `ins` / `del` / `sub`
/// 计权，三者都必须是**正整数**，否则返回 `None`。
///
/// 递推与等权版相同，只是三项代价各自乘上权重：
/// `cur[j] = min(prev[j] + del, cur[j-1] + ins, prev[j-1] + (相同 ? 0 : sub))`；
/// 初始行 `prev[j] = j * ins`、`cur[0] = i * del`（空串变成非空串只能靠插入/删除）。
///
/// 权重不等时结果**不满足对称性**：`f(a, b) != f(b, a)`（插入与删除的代价不同）。
/// 与 RapidFuzz `Levenshtein.distance(s1, s2, weights=(ins, del, sub))` 同口径，
/// 已验证 `("", "abc")` 取 `(2, 3, 1)` 时为 `6`、反向为 `9`。
pub fn levenshtein_distance_weighted_opt(
  a : String,
  b : String,
  ins : Int32,
  del : Int32,
  sub : Int32,
) -> Int32? {
  if ins <= 0 || del <= 0 || sub <= 0 {
    return None
  }
  let x = a.to_array()
  let y = b.to_array()
  let n = x.length()
  let m = y.length()
  if n == 0 {
    return Some(m * ins)
  }
  if m == 0 {
    return Some(n * del)
  }
  // prev 是上一行，cur 是当前行；只保留两行，空间 O(m)。
  let mut prev = Array::make(m + 1, 0)
  for j = 0; j <= m; j = j + 1 {
    prev[j] = j * ins
  }
  for i = 1; i <= n; i = i + 1 {
    let cur = Array::make(m + 1, 0)
    cur[0] = i * del
    for j = 1; j <= m; j = j + 1 {
      let replace_cost = if x[i - 1] == y[j - 1] {
        prev[j - 1]
      } else {
        prev[j - 1] + sub
      }
      cur[j] = min3(prev[j] + del, cur[j - 1] + ins, replace_cost)
    }
    prev = cur
  }
  Some(prev[m])
}

///|
/// 加权 Levenshtein 编辑距离；权重非正时中止并给出具名错误信息
/// （与 `Metric::Hamming` 不等长时 `distance` 的处理风格一致，
/// 需要可恢复版本请用 [`levenshtein_distance_weighted_opt`]）。
pub fn levenshtein_distance_weighted(
  a : String,
  b : String,
  ins : Int32,
  del : Int32,
  sub : Int32,
) -> Int32 {
  match levenshtein_distance_weighted_opt(a, b, ins, del, sub) {
    Some(distance) => distance
    None =>
      abort(
        "fuzzy: Levenshtein weights must be positive integers (ins=\{ins}, del=\{del}, sub=\{sub}); use levenshtein_distance_weighted_opt if you need an Option",
      )
  }
}

///|
/// Levenshtein 编辑距离：把 `a` 变成 `b` 的最少单字符编辑次数，
/// 插入、删除、替换各计 1。
///
/// 等价于 `levenshtein_distance_weighted(a, b, 1, 1, 1)`，只是省掉一次权重校验。
/// 按码点逐个比较，时间复杂度 `O(len(a) * len(b))`，空间 `O(len(b))`。
pub fn levenshtein_distance(a : String, b : String) -> Int32 {
  levenshtein_distance_weighted(a, b, 1, 1, 1)
}

///|
/// 把绝对距离归一化到 `[0.0, 1.0]` 的打分函数。
///
/// 公式为 `1.0 - distance / max_length`，结果再夹到 `[0.0, 1.0]`
/// （DamerauLevenshtein 等算法的距离可能超过 `max_length`，夹取保证分数不越界）。
///
/// 边界：
/// - `max_length == 0`（两串都为空）返回 `1.0`；
/// - `distance == max_length`（完全不同）返回 `0.0`。
pub fn normalize_distance(distance : Int32, max_length : Int32) -> Double {
  if max_length <= 0 {
    return 1.0
  }
  let score = 1.0 - distance.to_double() / max_length.to_double()
  score.clamp(min=0.0, max=1.0)
}

///|
/// Levenshtein 归一化相似度：`1.0 - distance / max(len(a), len(b))`。
///
/// 返回值属于 `[0.0, 1.0]`，`1.0` 表示完全相同，`0.0` 表示完全不同。
/// 长度按码点数计算。
///
/// 边界（都有测试覆盖）：
/// - 两边都空 -> `1.0`
/// - 一边空、另一边非空 -> `0.0`
/// - 两边完全相同 -> `1.0`
/// - 单字符且不同 -> `0.0`
pub fn levenshtein_normalized_similarity(a : String, b : String) -> Double {
  let max_length = max_int(code_point_len(a), code_point_len(b))
  normalize_distance(levenshtein_distance(a, b), max_length)
}
