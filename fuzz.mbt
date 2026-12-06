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
/// 内部工具：在 `long` 上滑动窗口，返回得分最高的窗口 `(start, end, score)`。
///
/// 窗口集合与 [`partial_ratio`] 完全相同：长度恰为 `n = len(short)` 的全部窗口，
/// 外加 `long` 两端长度 `1..n-1` 的截断窗口。下标是**码点下标**，区间左闭右开，
/// 可直接用于 `String::from_array(long.to_array()[start:end])`。
///
/// 并列时取起点更小者（起点相同取更短者以外的先到者），保证同一输入必得同一区间。
fn partial_scan(short : String, long : String) -> (Int32, Int32, Double) {
  let long_chars = long.to_array()
  let n = code_point_len(short)
  let m = long_chars.length()
  let mut best = 0.0
  let mut best_start = 0
  let mut best_end = n
  for i = 0; i <= m - n; i = i + 1 {
    let score = Metric::Indel.normalized_similarity(
      short,
      String::from_array(long_chars[i:i + n]),
    )
    if score > best || (score == best && i < best_start) {
      best = score
      best_start = i
      best_end = i + n
    }
  }
  for len_ = 1; len_ < n; len_ = len_ + 1 {
    let head_score = Metric::Indel.normalized_similarity(
      short,
      String::from_array(long_chars[0:len_]),
    )
    if head_score > best || (head_score == best && best_start > 0) {
      best = head_score
      best_start = 0
      best_end = len_
    }
    let tail_start = m - len_
    let tail_score = Metric::Indel.normalized_similarity(
      short,
      String::from_array(long_chars[tail_start:m]),
    )
    if tail_score > best || (tail_score == best && tail_start < best_start) {
      best = tail_score
      best_start = tail_start
      best_end = m
    }
  }
  (best_start, best_end, best)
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
  let (_, _, score) = partial_scan(short, long)
  score
}

///|
/// 部分匹配 + 最佳窗口：返回 `(start, end, score)`，区间是**较长的那一侧**上的码点下标
/// （左闭右开），两侧等长时指向第二个参数 `b`。
///
/// - 分数与 [`partial_ratio`] 恒等（同一个 `partial_scan`），因此同样是 RapidFuzz 的**下界**
/// - 任一侧为空 → `None`：空串没有可返回的窗口，这一点与 `partial_ratio` 的
///   「双空 `1.0`、单空 `0.0`」边界规则不同，故用 `Option` 区分
/// - 并列时取起点最小者，结果确定
///
/// RapidFuzz `partial_ratio_alignment`（`fuzz_py.py:260`）返回的是 `dest_start` / `dest_end`，
/// 其对齐模型允许两侧同时截断，因此**区间数值不保证与本包相同**；分数上本包 ≤ 它。
pub fn partial_ratio_alignment(
  a : String,
  b : String,
) -> (Int32, Int32, Double)? {
  let la = code_point_len(a)
  let lb = code_point_len(b)
  if la == 0 || lb == 0 {
    return None
  }
  let short = if la <= lb { a } else { b }
  let long = if la <= lb { b } else { a }
  let (start, end, score) = partial_scan(short, long)
  Some((start, end, score))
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
/// 注意：`partial_ratio` 是 RapidFuzz 的下界（见 [`partial_ratio`]），所以本函数在
/// `len_ratio >= 1.5` 的分支上同样是下界；`len_ratio < 1.5` 的分支只用到整串与词级的
/// 精确函数，与 RapidFuzz 逐值一致（两者都有对拍用例）。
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
/// 与 [`normalized_similarity`] 的 `Indel` 口径相同，唯一差别是**两个空串返回 `0.0`**
/// （RapidFuzz 为兼容 FuzzyWuzzy 的 issue #110 如此约定），而 `ratio("", "")` 是 `1.0`。
pub fn qratio(a : String, b : String) -> Double {
  if code_point_len(a) == 0 || code_point_len(b) == 0 {
    return 0.0
  }
  Metric::Indel.normalized_similarity(a, b)
}
