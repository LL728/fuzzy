///|
/// 最长公共前缀的长度（按码点计）。
fn common_prefix_len(a : String, b : String) -> Int32 {
  let ca = a.to_array()
  let cb = b.to_array()
  let n = min_int(ca.length(), cb.length())
  let mut i = 0
  while i < n && ca[i] == cb[i] {
    i = i + 1
  }
  i
}

///|
/// 最长公共后缀的长度（按码点计）。
fn common_suffix_len(a : String, b : String) -> Int32 {
  let ca = a.to_array()
  let cb = b.to_array()
  let n = min_int(ca.length(), cb.length())
  let mut i = 0
  while i < n && ca[ca.length() - 1 - i] == cb[cb.length() - 1 - i] {
    i = i + 1
  }
  i
}

///|
/// 前缀距离：`max(len(a), len(b)) - 最长公共前缀长度`。
///
/// 与 `RapidFuzz distance.Prefix.distance` 同义（已用 29 组夹具逐值对拍）：
/// 公共前缀越长距离越小，两串完全相同为 `0`，首字符就不同则为 `max(len)`。
///
/// 注意：`rapidfuzz/distance/Prefix_py.py` 的 `distance()` 返回的是**公共前缀长度**
/// （注释写 `len1 - distance`），与编译版绑定的语义相反；本包按编译版与
/// `docs/Usage/distance/Prefix.rst` 的定义实现。
pub fn prefix_distance(a : String, b : String) -> Int32 {
  let maximum = max_int(code_point_len(a), code_point_len(b))
  maximum - common_prefix_len(a, b)
}

///|
/// 后缀距离：`max(len(a), len(b)) - 最长公共后缀长度`，与 [`prefix_distance`] 对称。
pub fn postfix_distance(a : String, b : String) -> Int32 {
  let maximum = max_int(code_point_len(a), code_point_len(b))
  maximum - common_suffix_len(a, b)
}

///|
/// 前缀归一化相似度：`最长公共前缀长度 / max(len(a), len(b))`，双空为 `1.0`。
///
/// 即 `normalize_distance(prefix_distance(a, b), max_len)`，与
/// `RapidFuzz distance.Prefix.normalized_similarity` 在夹具上逐值一致。
pub fn prefix_normalized_similarity(a : String, b : String) -> Double {
  let maximum = max_int(code_point_len(a), code_point_len(b))
  normalize_distance(prefix_distance(a, b), maximum)
}

///|
/// 后缀归一化相似度：`最长公共后缀长度 / max(len(a), len(b))`，双空为 `1.0`。
pub fn postfix_normalized_similarity(a : String, b : String) -> Double {
  let maximum = max_int(code_point_len(a), code_point_len(b))
  normalize_distance(postfix_distance(a, b), maximum)
}
