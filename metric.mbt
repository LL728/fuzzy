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
/// 带距离上限的分派入口：`d <= cutoff` 时返回**精确距离**；`d > cutoff` 时允许提前收工，
/// 此时返回一个 `> cutoff` 且 `<= d` 的**下界**。
///
/// 用途是「大规模逐对比较」：调用方只关心「是否超过阈值」时，把阈值传进来就能省掉
/// 剩余行的 DP 计算。**触发剪枝时返回值不是精确距离**，不能拿去当真实分数用——
/// 这是早停的定义决定的，要让结果与不带 cutoff 完全一致，就不要传 cutoff。
///
/// 覆盖范围（真正早停的只有前两个，其余走精确实现）：
/// - `Levenshtein` / `Indel`：行内最小值超过下限就收工；
/// - 其它算法：直接返回 [`Metric::distance`] 的精确值（返回值依然满足上面的契约）。
///
/// `Metric::Hamming` 不等长时与 `Metric::distance` 一样中止。
/// NaN 的 `cutoff` 不支持（按不剪枝处理，返回精确值）。
pub fn Metric::distance_with_cutoff(
  self : Metric,
  a : String,
  b : String,
  cutoff : Double,
) -> Double {
  if cutoff != cutoff {
    return self.distance(a, b)
  }
  let limit = cutoff.to_int()
  match self {
    Metric::Levenshtein =>
      weighted_distance_bounded(a, b, 1, 1, 1, limit).to_double()
    Metric::Indel => weighted_distance_bounded(a, b, 1, 1, 2, limit).to_double()
    _ => self.distance(a, b)
  }
}

///|
/// 内部工具：把「相似度下限」换算成 DP 的距离上限 `limit`。
///
/// 目标是**严格**的：`normalize_distance(limit, denom) >= score_cutoff` 且
/// `normalize_distance(limit + 1, denom) < score_cutoff`。这样任何 `r > limit`
/// 换算出来的相似度都严格低于 `score_cutoff`，调用方才能安全剪枝。
///
/// 直接写 `(1 - cutoff) * denom` 会在边界上失真：`cutoff = 0.9`、`denom = 10` 时
/// 乘积是 `0.9999999999999998`，取整得 0，而 `normalize_distance(1, 10)` 恰好舍入成
/// `0.9`，与 cutoff 相等却仍被判成「低于 cutoff」。因此先取近似值，再用
/// `normalize_distance` 前后各校正（最多几次，代价可忽略）。
fn similarity_distance_limit(denom : Int32, score_cutoff : Double) -> Int32 {
  let denom_d = denom.to_double()
  let raw = (1.0 - score_cutoff) * denom_d
  let mut limit = if raw >= denom_d {
    denom
  } else if raw > 0.0 {
    raw.to_int()
  } else {
    0
  }
  while limit < denom && normalize_distance(limit + 1, denom) >= score_cutoff {
    limit = limit + 1
  }
  while limit > 0 && normalize_distance(limit, denom) < score_cutoff {
    limit = limit - 1
  }
  limit
}

///|
/// 内部工具：把「相似度下限」换算成距离上限后走带界 DP，返回归一化相似度。
///
/// `denom` 必须与该 metric 的归一化分母一致（`max(len)` 或 `sum(len)`）。
fn bounded_similarity(
  a : String,
  b : String,
  ins : Int32,
  del : Int32,
  sub : Int32,
  denom : Int32,
  score_cutoff : Double,
) -> Double {
  if denom <= 0 {
    return 1.0
  }
  let limit = similarity_distance_limit(denom, score_cutoff)
  normalize_distance(
    weighted_distance_bounded(a, b, ins, del, sub, limit),
    denom,
  )
}

///|
/// 带分数下限的分派入口：`sim >= score_cutoff` 时返回**精确相似度**；
/// `sim < score_cutoff` 时允许提前收工，返回一个 `>= sim` 且 `< score_cutoff` 的**上界**。
///
/// 与 [`Metric::distance_with_cutoff`] 是同一件事的两种表达：都是「只关心是否过线」时
/// 省掉剩余计算；**触发剪枝时返回值不是精确分数**。
///
/// 真正早停的只有 `Levenshtein` / `Indel`（分母分别是 `max(len)` 与 `sum(len)`），
/// 其余算法返回精确值。`Metric::Hamming` 不等长时与 `Metric::normalized_similarity` 一样中止；
/// NaN 的 `score_cutoff` 按不剪枝处理。
pub fn Metric::normalized_similarity_with_cutoff(
  self : Metric,
  a : String,
  b : String,
  score_cutoff : Double,
) -> Double {
  if score_cutoff != score_cutoff {
    return self.normalized_similarity(a, b)
  }
  let n = code_point_len(a)
  let m = code_point_len(b)
  match self {
    Metric::Levenshtein =>
      bounded_similarity(a, b, 1, 1, 1, max_int(n, m), score_cutoff)
    Metric::Indel => bounded_similarity(a, b, 1, 1, 2, n + m, score_cutoff)
    _ => self.normalized_similarity(a, b)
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
