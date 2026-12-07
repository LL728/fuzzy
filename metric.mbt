///|
/// 支持的相似度 / 距离算法。
///
/// | 变体 | 语义（`distance`） | 归一化分母 |
/// |---|---|---|
/// | `Levenshtein` | 插入/删除/替换各 1 | `max(len(a), len(b))` |
/// | `DamerauLevenshtein` | 再加任意间距对换（完整 DL） | `max(len(a), len(b))` |
/// | `OSA` | 再加相邻对换（受限 DL） | `max(len(a), len(b))` |
/// | `Hamming` | 等长时逐位不同的个数 | `len(a)`（要求等长） |
/// | `Jaro` | `1 - Jaro 相似度` | 无（自带归一化） |
/// | `JaroWinkler` | `1 - Jaro-Winkler 相似度` | 无（自带归一化） |
/// | `LCSseq` | `max(len(a), len(b)) - LCS` | `max(len(a), len(b))` |
/// | `Indel` | `len(a) + len(b) - 2 * LCS` | `len(a) + len(b)` |
/// | `Prefix` | `max(len(a), len(b)) - 公共前缀码点数` | `max(len(a), len(b))` |
/// | `Postfix` | `max(len(a), len(b)) - 公共后缀码点数` | `max(len(a), len(b))` |
pub(all) enum Metric {
  Levenshtein
  DamerauLevenshtein
  OSA
  Hamming
  Jaro
  JaroWinkler
  LCSseq
  Indel
  Prefix
  Postfix
}

///|
/// 算法名，便于日志与 CLI 输出。
pub fn Metric::name(self : Metric) -> String {
  match self {
    Metric::Levenshtein => "Levenshtein"
    Metric::DamerauLevenshtein => "DamerauLevenshtein"
    Metric::OSA => "OSA"
    Metric::Hamming => "Hamming"
    Metric::Jaro => "Jaro"
    Metric::JaroWinkler => "JaroWinkler"
    Metric::LCSseq => "LCSseq"
    Metric::Indel => "Indel"
    Metric::Prefix => "Prefix"
    Metric::Postfix => "Postfix"
  }
}

///|
/// 按算法分派，返回原始距离（不是相似度）。
///
/// 只有 `Metric::Hamming` 可能无定义：两串码点长度不等时返回 `None`。
/// 其余算法对任意两串都有定义。
pub fn Metric::distance_opt(self : Metric, a : String, b : String) -> Double? {
  match self {
    Metric::Levenshtein => Some(levenshtein_distance(a, b).to_double())
    Metric::DamerauLevenshtein =>
      Some(damerau_levenshtein_distance(a, b).to_double())
    Metric::OSA => Some(osa_distance(a, b).to_double())
    Metric::Hamming =>
      match hamming_distance(a, b) {
        Some(different) => Some(different.to_double())
        None => None
      }
    Metric::Jaro => Some(1.0 - jaro_similarity(a, b))
    Metric::JaroWinkler => Some(1.0 - jaro_winkler_similarity(a, b))
    Metric::LCSseq => Some(lcsseq_distance(a, b).to_double())
    Metric::Indel => Some(indel_distance(a, b).to_double())
    Metric::Prefix => Some(prefix_distance(a, b).to_double())
    Metric::Postfix => Some(postfix_distance(a, b).to_double())
  }
}

///|
/// 按算法分派，返回原始距离。
///
/// 与 [`Metric::distance_opt`] 相同，但遇到 Hamming 不等长时直接中止并给出
/// 具名错误信息，而不是静默返回一个数值。需要可恢复的调用方请用
/// `distance_opt`。
pub fn Metric::distance(self : Metric, a : String, b : String) -> Double {
  match self.distance_opt(a, b) {
    Some(distance) => distance
    None =>
      abort(
        "fuzzy: Hamming distance is undefined for strings of different code point lengths (\{code_point_len(a)} vs \{code_point_len(b)}); use Metric::distance_opt if you need an Option",
      )
  }
}

///|
/// 按算法分派，返回归一化相似度，属于 `[0.0, 1.0]`。
///
/// 只有 `Metric::Hamming` 可能无定义（两串码点长度不等 -> `None`）。
/// 每个算法的归一化分母见 [`Metric`] 的表格。
pub fn Metric::normalized_similarity_opt(
  self : Metric,
  a : String,
  b : String,
) -> Double? {
  let n = code_point_len(a)
  let m = code_point_len(b)
  let max_length = max_int(n, m)
  match self {
    Metric::Levenshtein =>
      Some(normalize_distance(levenshtein_distance(a, b), max_length))
    Metric::DamerauLevenshtein =>
      Some(normalize_distance(damerau_levenshtein_distance(a, b), max_length))
    Metric::OSA => Some(normalize_distance(osa_distance(a, b), max_length))
    Metric::Hamming =>
      match hamming_distance(a, b) {
        Some(different) => Some(normalize_distance(different, n))
        None => None
      }
    Metric::Jaro => Some(jaro_similarity(a, b))
    Metric::JaroWinkler => Some(jaro_winkler_similarity(a, b))
    Metric::LCSseq =>
      Some(normalize_distance(max_length - lcs_length(a, b), max_length))
    Metric::Indel =>
      Some(normalize_distance(n + m - 2 * lcs_length(a, b), n + m))
    Metric::Prefix =>
      Some(normalize_distance(prefix_distance(a, b), max_length))
    Metric::Postfix =>
      Some(normalize_distance(postfix_distance(a, b), max_length))
  }
}

///|
/// 按算法分派，返回归一化相似度；Hamming 不等长时中止并给出具名错误信息。
pub fn Metric::normalized_similarity(
  self : Metric,
  a : String,
  b : String,
) -> Double {
  match self.normalized_similarity_opt(a, b) {
    Some(score) => score
    None =>
      abort(
        "fuzzy: Hamming normalized similarity is undefined for strings of different code point lengths (\{code_point_len(a)} vs \{code_point_len(b)}); use Metric::normalized_similarity_opt if you need an Option",
      )
  }
}

///|
/// 自由函数形式的分派入口：`distance(a, b, metric)`。
pub fn distance(a : String, b : String, metric : Metric) -> Double {
  metric.distance(a, b)
}

///|
/// 自由函数形式的分派入口：`normalized_similarity(a, b, metric)`。
pub fn normalized_similarity(a : String, b : String, metric : Metric) -> Double {
  metric.normalized_similarity(a, b)
}
