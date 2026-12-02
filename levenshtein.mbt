///|
/// 文本的码点（code point）长度。
///
/// 本包所有与长度有关的计算都用它，而不是 `String::length()`：后者返回 UTF-16
/// 码元数，遇到 emoji、增补平面字符或需要代理对的中文字符会多算。
pub fn code_point_len(a : String) -> Int32 {
  a.to_array().length()
}

///|
/// Levenshtein 编辑距离：把 `a` 变成 `b` 的最少单字符编辑次数，
/// 插入、删除、替换各计 1。
///
/// 按码点逐个比较，时间复杂度 `O(len(a) * len(b))`，空间 `O(len(b))`。
pub fn levenshtein_distance(a : String, b : String) -> Int32 {
  let x = a.to_array()
  let y = b.to_array()
  let n = x.length()
  let m = y.length()
  if n == 0 {
    return m
  }
  if m == 0 {
    return n
  }
  // prev 是上一行，cur 是当前行；只保留两行，空间 O(m)。
  let mut prev = Array::make(m + 1, 0)
  for j = 0; j <= m; j = j + 1 {
    prev[j] = j
  }
  for i = 1; i <= n; i = i + 1 {
    let cur = Array::make(m + 1, 0)
    cur[0] = i
    for j = 1; j <= m; j = j + 1 {
      let cost = if x[i - 1] == y[j - 1] { 0 } else { 1 }
      let delete_cost = prev[j] + 1
      let insert_cost = cur[j - 1] + 1
      let replace_cost = prev[j - 1] + cost
      cur[j] = min3(delete_cost, insert_cost, replace_cost)
    }
    prev = cur
  }
  prev[m]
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
  let score = 1.0 - Double::from_int(distance) / Double::from_int(max_length)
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
