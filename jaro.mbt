///|
/// Jaro 相似度，取值 `[0.0, 1.0]`。
///
/// 匹配窗口半径取 `max(len(a), len(b)) / 2 - 1`（不小于 0）。统计：
/// - `matches`：落在窗口内且双向都未被占用的相同字符数；
/// - `mismatched`：已匹配字符对里位置不一致的对数（对换数取其一半）。
///
/// `jaro = (matches/len(a) + matches/len(b) + (matches - 对换数/2)/matches) / 3`。
pub fn jaro_similarity(a : String, b : String) -> Double {
  let x = a.to_array()
  let y = b.to_array()
  let n = x.length()
  let m = y.length()
  if n == 0 && m == 0 {
    return 1.0
  }
  if n == 0 || m == 0 {
    return 0.0
  }
  let max_length = max_int(n, m)
  let range = if max_length / 2 > 0 { max_length / 2 - 1 } else { 0 }
  let x_matched = Array::make(n, false)
  let y_matched = Array::make(m, false)
  let mut matches = 0
  for i = 0; i < n; i = i + 1 {
    let low = if i > range { i - range } else { 0 }
    let high = min_int(i + range, m - 1)
    for j = low; j <= high; j = j + 1 {
      if !y_matched[j] && x[i] == y[j] {
        x_matched[i] = true
        y_matched[j] = true
        matches = matches + 1
        break
      }
    }
  }
  if matches == 0 {
    return 0.0
  }
  // 按已匹配顺序对齐两边，统计位置不一致的对数，对换数 = 不一致数 / 2。
  let mut k = 0
  let mut mismatched = 0
  for i = 0; i < n; i = i + 1 {
    if x_matched[i] {
      while k < m && !y_matched[k] {
        k = k + 1
      }
      if k < m {
        if x[i] != y[k] {
          mismatched = mismatched + 1
        }
        k = k + 1
      }
    }
  }
  let matched = Double::from_int(matches)
  let transpositions = Double::from_int(mismatched / 2)
  let first = matched / Double::from_int(n)
  let second = matched / Double::from_int(m)
  let third = (matched - transpositions) / matched
  (first + second + third) / 3.0
}

///|
/// Jaro-Winkler 相似度：在 Jaro 相似度上，对公共前缀给一点加成。
///
/// 规则与 RapidFuzz 的 `JaroWinkler.similarity` 一致：
/// - 仅当 `jaro > 0.7`（boost 阈值）时才加成；
/// - 前缀长度最多计 4 个码点，加成系数 0.1：
///   `jaro + 0.1 * prefix * (1 - jaro)`，最后夹到 `[0.0, 1.0]`。
pub fn jaro_winkler_similarity(a : String, b : String) -> Double {
  let jaro = jaro_similarity(a, b)
  if jaro <= 0.7 {
    return jaro
  }
  let x = a.to_array()
  let y = b.to_array()
  let limit = min_int(min_int(4, x.length()), y.length())
  let mut prefix = 0
  while prefix < limit && x[prefix] == y[prefix] {
    prefix = prefix + 1
  }
  let boosted = jaro + 0.1 * Double::from_int(prefix) * (1.0 - jaro)
  boosted.clamp(min=0.0, max=1.0)
}
