///|
/// 最长公共子序列（Longest Common Subsequence）的码点长度。
///
/// 只用两行滚动数组，时间与空间分别为 `O(len(a) * len(b))` 和 `O(len(b))`。
pub fn lcs_length(a : String, b : String) -> Int32 {
  let x = a.to_array()
  let y = b.to_array()
  let n = x.length()
  let m = y.length()
  if n == 0 || m == 0 {
    return 0
  }
  let mut prev = Array::make(m + 1, 0)
  for i = 1; i <= n; i = i + 1 {
    let cur = Array::make(m + 1, 0)
    for j = 1; j <= m; j = j + 1 {
      if x[i - 1] == y[j - 1] {
        cur[j] = prev[j - 1] + 1
      } else {
        cur[j] = max_int(prev[j], cur[j - 1])
      }
    }
    prev = cur
  }
  prev[m]
}

///|
/// LCSseq 距离，对应 RapidFuzz 的 `LCSseq.distance`：
/// `max(len(a), len(b)) - LCS 长度`。
///
/// 等价于「只允许插入和删除」的编辑距离（替换按 2 次操作计）。
pub fn lcsseq_distance(a : String, b : String) -> Int32 {
  max_int(code_point_len(a), code_point_len(b)) - lcs_length(a, b)
}

///|
/// Indel 距离，对应 RapidFuzz 的 `Indel.distance`：
/// `len(a) + len(b) - 2 * LCS 长度`。
///
/// 即只做插入/删除时的实际操作次数，与 LCSseq 距离只差一个系数 2；
/// 等价于替换代价为 2 的 Levenshtein，因此直接复用
/// `levenshtein_distance_weighted(a, b, 1, 1, 2)`（不再单独实现一份 DP）。
pub fn indel_distance(a : String, b : String) -> Int32 {
  levenshtein_distance_weighted(a, b, 1, 1, 2)
}
