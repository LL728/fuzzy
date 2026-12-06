///|
/// 内部工具：按 Unicode 空白切词，丢掉空片段，与 `Python` 的 `str.split()` 对齐。
fn split_tokens(text : String) -> Array[String] {
  let chars = text.to_array()
  let n = chars.length()
  let tokens : Array[String] = []
  let mut i = 0
  while i < n {
    while i < n && chars[i].is_whitespace() {
      i = i + 1
    }
    let start = i
    while i < n && !chars[i].is_whitespace() {
      i = i + 1
    }
    if i > start {
      tokens.push(String::from_array(chars[start:i]))
    }
  }
  tokens
}

///|
/// 内部工具：用单个空格拼接词。
fn join_tokens(tokens : Array[String]) -> String {
  let mut out = ""
  for i = 0; i < tokens.length(); i = i + 1 {
    if i > 0 {
      out = out + " "
    }
    out = out + tokens[i]
  }
  out
}

///|
/// 内部工具：按码点字典序比较（`String::compare` 比的是 UTF-16 码元，
/// 增补平面字符会排在 BMP 之后，与 Python 的码点序不一致，这里自己比）。
fn code_point_compare(a : String, b : String) -> Int32 {
  let ca = a.to_array()
  let cb = b.to_array()
  let n = min_int(ca.length(), cb.length())
  let mut i = 0
  while i < n {
    let ord = Char::compare(ca[i], cb[i])
    if ord != 0 {
      return ord
    }
    i = i + 1
  }
  if ca.length() < cb.length() {
    -1
  } else if ca.length() > cb.length() {
    1
  } else {
    0
  }
}

///|
/// 内部工具：切词 → 去重 → 按码点序排序。
fn unique_sorted_tokens(text : String) -> Array[String] {
  let tokens = split_tokens(text)
  let uniq : Array[String] = []
  for i = 0; i < tokens.length(); i = i + 1 {
    let mut seen = false
    for j = 0; j < uniq.length(); j = j + 1 {
      if uniq[j] == tokens[i] {
        seen = true
      }
    }
    if !seen {
      uniq.push(tokens[i])
    }
  }
  uniq.sort_by(fn(x, y) { code_point_compare(x, y) })
  uniq
}

///|
/// 内部工具：按码点序排序（不去重）。
fn sorted_tokens(text : String) -> Array[String] {
  let tokens = split_tokens(text)
  tokens.sort_by(fn(x, y) { code_point_compare(x, y) })
  tokens
}

///|
/// 内部工具：判断 `tokens` 里是否有 `target`。
fn has_token(tokens : Array[String], target : String) -> Bool {
  let mut found = false
  for i = 0; i < tokens.length(); i = i + 1 {
    if tokens[i] == target {
      found = true
    }
  }
  found
}

///|
/// 部分匹配：以较短串长度为窗口在较长串上滑动，取窗口内 Indel 归一化相似度的最大值。
///
/// 参与比较的窗口是：长串上**长度恰为短串长度**的所有窗口，外加长串两端的截断窗口
/// （长度 `1..n-1` 的前缀与后缀，用来识别「短串贴在长串边上」的情况）。
/// 因此本函数的结果是 `RapidFuzz fuzz.partial_ratio` 的**下界**：后者允许两侧子串都截断，
/// 对齐模型更宽，具体差异见 README「部分匹配打分」一节。
///
/// - 双空 → `1.0`；单边空 → `0.0`
/// - 打分复用 `Metric::Indel`，不自己写公式
pub fn partial_ratio(a : String, b : String) -> Double {
  let la = code_point_len(a)
  let lb = code_point_len(b)
  if la == 0 && lb == 0 {
    return 1.0
  }
  if la == 0 || lb == 0 {
    return 0.0
  }
  let short = if la <= lb { a } else { b }
  let long = if la <= lb { b } else { a }
  let long_chars = long.to_array()
  let n = code_point_len(short)
  let m = long_chars.length()
  let mut best = 0.0
  // 长度恰为 n 的窗口，起点 0..m-n
  for i = 0; i <= m - n; i = i + 1 {
    let score = Metric::Indel.normalized_similarity(
      short,
      String::from_array(long_chars[i:i + n]),
    )
    if score > best {
      best = score
    }
  }
  // 两端的截断窗口，长度 1..n-1
  for len_ = 1; len_ < n; len_ = len_ + 1 {
    let head = Metric::Indel.normalized_similarity(
      short,
      String::from_array(long_chars[0:len_]),
    )
    if head > best {
      best = head
    }
    let tail = Metric::Indel.normalized_similarity(
      short,
      String::from_array(long_chars[m - len_:m]),
    )
    if tail > best {
      best = tail
    }
  }
  best
}

///|
/// 词序无关的整串相似度：按空白切词 → 按码点序排序 → 单空格拼接 → 算 Indel 归一化相似度。
///
/// 与 `RapidFuzz fuzz.token_sort_ratio` 在夹具上逐值一致（见 `fuzz_wbtest.mbt`）。
pub fn token_sort_ratio(a : String, b : String) -> Double {
  Metric::Indel.normalized_similarity(
    join_tokens(sorted_tokens(a)),
    join_tokens(sorted_tokens(b)),
  )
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
/// 词集合相似度：取交集、差集组合后分别算 Indel 归一化相似度，取最大值。
///
/// 口径与 `RapidFuzz fuzz.token_set_ratio` 一致：
/// - 任一边没有词 → `0.0`
/// - 交集非空且有一边没有差集（子集关系）→ `1.0`
/// - 否则取「差集之间」「交集 vs 交集+差集 A」「交集 vs 交集+差集 B」三个分数的最大值
pub fn token_set_ratio(a : String, b : String) -> Double {
  let ta = unique_sorted_tokens(a)
  let tb = unique_sorted_tokens(b)
  if ta.length() == 0 || tb.length() == 0 {
    return 0.0
  }
  let sect : Array[String] = []
  let diff_ab : Array[String] = []
  let diff_ba : Array[String] = []
  for i = 0; i < ta.length(); i = i + 1 {
    if has_token(tb, ta[i]) {
      sect.push(ta[i])
    } else {
      diff_ab.push(ta[i])
    }
  }
  for i = 0; i < tb.length(); i = i + 1 {
    if !has_token(ta, tb[i]) {
      diff_ba.push(tb[i])
    }
  }
  if sect.length() > 0 && (diff_ab.length() == 0 || diff_ba.length() == 0) {
    return 1.0
  }
  let sect_text = join_tokens(sect)
  let ab_text = join_tokens(diff_ab)
  let ba_text = join_tokens(diff_ba)
  let sect_len = code_point_len(sect_text)
  let ab_len = code_point_len(ab_text)
  let ba_len = code_point_len(ba_text)
  let sect_ab_len = sect_len + (if sect_len != 0 { 1 } else { 0 }) + ab_len
  let sect_ba_len = sect_len + (if sect_len != 0 { 1 } else { 0 }) + ba_len
  let lensum = sect_ab_len + sect_ba_len
  if lensum == 0 {
    return 1.0
  }
  let dist = Metric::Indel.distance(ab_text, ba_text)
  let mut result = 1.0 - dist / lensum.to_double()
  if sect_len == 0 {
    return result
  }
  let sect_ab = 1.0 -
    (1 + ab_len).to_double() / (sect_len + sect_ab_len).to_double()
  let sect_ba = 1.0 -
    (1 + ba_len).to_double() / (sect_len + sect_ba_len).to_double()
  if sect_ab > result {
    result = sect_ab
  }
  if sect_ba > result {
    result = sect_ba
  }
  result
}
