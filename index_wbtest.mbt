///|
/// 一致性断言：索引检索与 `top_k` 必须逐项相同（候选与分数，容差 1e-9）。
fn[A : Eq] assert_index_matches_top_k(
  index : Index[A],
  choices : Array[A],
  query : String,
  k : Int32,
  score_cutoff : Double,
  metric : Metric,
  key : (A) -> String,
  label : String,
) -> Unit {
  let actual = index.search(query, k, score_cutoff, metric)
  let expected = top_k(choices, query, k, score_cutoff, metric, key)
  if actual.length() != expected.length() {
    abort(
      "fuzzy: \{label}: 条数不一致（索引=\{actual.length()}，top_k=\{expected.length()}）",
    )
  }
  for i = 0; i < expected.length(); i = i + 1 {
    if actual[i].0 != expected[i].0 {
      abort("fuzzy: \{label}: 第 \{i} 条候选不一致")
    }
    assert_close(actual[i].1, expected[i].1, "\{label}: 第 \{i} 条分数")
  }
}

///|
/// 全指标 × 多 k × 多 cutoff 的一致性矩阵。
fn[A : Eq] check_matrix(
  choices : Array[A],
  query : String,
  n : Int32,
  key : (A) -> String,
  label : String,
) -> Unit {
  let index = Index::build(choices, n, key)
  let metrics : Array[Metric] = [
    Metric::Levenshtein,
    Metric::DamerauLevenshtein,
    Metric::OSA,
    Metric::Hamming,
    Metric::Jaro,
    Metric::JaroWinkler,
    Metric::LCSseq,
    Metric::Indel,
    Metric::Prefix,
    Metric::Postfix,
  ]
  let ks : Array[Int32] = [1, 3, 10]
  let cutoffs : Array[Double] = [0.0, 0.5]
  for m = 0; m < metrics.length(); m = m + 1 {
    for ki = 0; ki < ks.length(); ki = ki + 1 {
      for ci = 0; ci < cutoffs.length(); ci = ci + 1 {
        assert_index_matches_top_k(
          index,
          choices,
          query,
          ks[ki],
          cutoffs[ci],
          metrics[m],
          key,
          "\{label} n=\{n} \{metrics[m].name()} k=\{ks[ki]} cutoff=\{cutoffs[ci]}",
        )
      }
    }
  }
}

///|
test "一致性（候选集 1：英文单词，长度参差，含空串）" {
  let choices : Array[String] = [
    "moonshot", "moon", "month", "mars", "mood", "noon", "boon", "spoon", "monsoon",
    "mo", "m", "",
  ]
  check_matrix(choices, "moon", 3, fn(s) { s }, "英文")
}

///|
test "一致性（候选集 2：中文）" {
  let choices : Array[String] = [
    "你好世界", "你好", "世界", "模糊匹配", "日本語", "テスト",
    "你",
  ]
  check_matrix(choices, "你好", 3, fn(s) { s }, "中文")
}

///|
test "一致性（候选集 3：emoji）" {
  let choices : Array[String] = [
    "🙂🙂🙂", "🙂mo🙂on", "moon😀", "😀😀", "ab😀cd", "帮助🙂",
  ]
  check_matrix(choices, "moon", 3, fn(s) { s }, "emoji")
}

///|
test "一致性（候选集 4：单元素）" {
  let choices : Array[String] = ["abc"]
  check_matrix(choices, "abd", 3, fn(s) { s }, "单元素")
}

///|
/// Prefix / Postfix 进 `Metric` 之后的两件事必须一起成立：
/// 1) 分派结果与 `affix.mbt` 的四个独立函数逐值相同；
/// 2) `length_upper_bound` 给它们的**长度差下界**不得小于真实相似度（否则会漏候选）。
test "Prefix / Postfix：Metric 分派与独立函数一致，长度差上界不过紧" {
  let corpus : Array[String] = [
    "abcdef", "ab", "ef", "", "abc", "abcdex", "xbcdef", "abcdxf", "abcdefg", "你好世界",
    "你好", "世界", "🙂abc", "abc🙂",
  ]
  for a in corpus {
    for b in corpus {
      @test.assert_eq(
        Metric::Prefix.distance(a, b),
        prefix_distance(a, b).to_double(),
      )
      @test.assert_eq(
        Metric::Postfix.distance(a, b),
        postfix_distance(a, b).to_double(),
      )
      assert_close(
        Metric::Prefix.normalized_similarity(a, b),
        prefix_normalized_similarity(a, b),
        "Prefix 分派 a=\{a} b=\{b}",
      )
      assert_close(
        Metric::Postfix.normalized_similarity(a, b),
        postfix_normalized_similarity(a, b),
        "Postfix 分派 a=\{a} b=\{b}",
      )
      // 上界有效性：真实相似度不得超过 length_upper_bound 给出的值
      let ql = code_point_len(a)
      let cl = code_point_len(b)
      let diff = if ql > cl { ql - cl } else { cl - ql }
      let max_len = if ql > cl { ql } else { cl }
      let ub = 1.0 - diff.to_double() / max_len.to_double()
      let real_prefix = Metric::Prefix.normalized_similarity(a, b)
      let real_postfix = Metric::Postfix.normalized_similarity(a, b)
      if real_prefix > ub + 0.000000001 {
        abort(
          "fuzzy: Prefix 上界过紧：a=\{a} b=\{b} 上界=\{ub} 真实=\{real_prefix}",
        )
      }
      if real_postfix > ub + 0.000000001 {
        abort(
          "fuzzy: Postfix 上界过紧：a=\{a} b=\{b} 上界=\{ub} 真实=\{real_postfix}",
        )
      }
    }
  }
}

///|
/// 池外候选（短于 n，没有任何 gram）仍然要被上界放行：
/// `prefix_normalized_similarity("ab", "abcdef") == 2/6`、
/// `postfix_normalized_similarity("ef", "abcdef") == 2/6`，两者都恰好等于
/// 「长度差下界」换算出的上界，用 `>=` 判定才能不漏。
test "Prefix / Postfix：池外候选在上界恰好等于真实分数时不被漏掉" {
  let prefixes : Array[String] = ["abcdef", "ab"]
  let postfixes : Array[String] = ["abcdef", "ef"]
  let prefix_index = Index::build(prefixes, 3, fn(s) { s })
  let prefix_actual = prefix_index.search("abcdef", 2, 0.3, Metric::Prefix)
  @test.assert_eq(prefix_actual.length(), 2)
  @test.assert_eq(prefix_actual[1].0, "ab")
  assert_close(
    prefix_actual[1].1,
    0.3333333333333333,
    "Prefix 池外候选分数",
  )
  let postfix_index = Index::build(postfixes, 3, fn(s) { s })
  let postfix_actual = postfix_index.search("abcdef", 2, 0.3, Metric::Postfix)
  @test.assert_eq(postfix_actual.length(), 2)
  @test.assert_eq(postfix_actual[1].0, "ef")
  assert_close(
    postfix_actual[1].1,
    0.3333333333333333,
    "Postfix 池外候选分数",
  )
}

///|
test "一致性（候选集 5：空集）" {
  let choices : Array[String] = []
  let index = Index::build(choices, 3, fn(s) { s })
  let result = index.search("abc", 3, 0.0, Metric::Levenshtein)
  @test.assert_eq(result.length(), 0)
  @test.assert_eq(index.search("abc", 0, 0.0, Metric::Levenshtein).length(), 0)
}

///|
test "n 取 1 / 2 / 3 时结果都与 top_k 一致" {
  let choices : Array[String] = [
    "moonshot", "moon", "month", "mars", "mood", "monsoon", "mo",
  ]
  check_matrix(choices, "moon", 1, fn(s) { s }, "n=1")
  check_matrix(choices, "moon", 2, fn(s) { s }, "n=2")
  check_matrix(choices, "moon", 3, fn(s) { s }, "n=3")
  // 更大的 n 会让候选池更小，但结果仍必须一致
  check_matrix(choices, "moonshot", 4, fn(s) { s }, "n=4")
}

///|
test "query 的 n-gram 全部未命中：退回全量扫描，结果不为空" {
  let choices : Array[String] = ["abc", "abd", "xyz", "month"]
  let index = Index::build(choices, 3, fn(s) { s })
  // "zzz" 的 3-gram 是 "zzz"，候选里没有 → 候选池为空
  let result = index.search("zzz", 2, 0.0, Metric::Levenshtein)
  @test.assert_eq(result.length(), 2)
  let full = top_k(choices, "zzz", 2, 0.0, Metric::Levenshtein, fn(s) { s })
  @test.assert_eq(result[0].0, full[0].0)
  assert_close(result[0].1, full[0].1, "池空回退 第 0 条")
  assert_close(result[1].1, full[1].1, "池空回退 第 1 条")
}

///|
test "query 短于 n：没有 gram，等同全量扫描" {
  let choices : Array[String] = ["moon", "mo", "month", "m"]
  let index = Index::build(choices, 3, fn(s) { s })
  assert_index_matches_top_k(
    index,
    choices,
    "mo",
    2,
    0.0,
    Metric::Levenshtein,
    fn(s) { s },
    "query 短于 n",
  )
}

///|
test "被裁掉的候选若可能更优也会被找回来（精确性守卫）" {
  // "month" 与 "moon" 没有共同 3-gram，会被候选池排除；但它的分数 0.4 高于 cutoff 0.3，
  // 所以守卫必须让检索退回全量扫描而不是漏掉它。
  let choices : Array[String] = ["moon", "month"]
  let index = Index::build(choices, 3, fn(s) { s })
  let result = index.search("moon", 2, 0.3, Metric::Levenshtein)
  @test.assert_eq(result.length(), 2)
  @test.assert_eq(result[0].0, "moon")
  @test.assert_eq(result[1].0, "month")
  assert_close(result[1].1, 0.4, "month 分数")
}

///|
test "Hamming：长度不等的候选被跳过（与 top_k 相同）" {
  let choices : Array[String] = ["abc", "abcd", "ab", "ac"]
  let index = Index::build(choices, 3, fn(s) { s })
  assert_index_matches_top_k(
    index,
    choices,
    "ab",
    2,
    0.0,
    Metric::Hamming,
    fn(s) { s },
    "Hamming 跳过",
  )
  let result = index.search("ab", 2, 0.0, Metric::Hamming)
  @test.assert_eq(result.length(), 2)
  @test.assert_eq(result[0].0, "ab")
}

///|
test "key 取字段：索引缓存的是 key 的文本" {
  let choices : Array[(String, Int32)] = [
    ("moon", 1),
    ("moonshot", 2),
    ("month", 3),
    ("mars", 4),
  ]
  let index = Index::build(choices, 3, fn(item) { item.0 })
  assert_index_matches_top_k(
    index,
    choices,
    "moon",
    2,
    0.0,
    Metric::Levenshtein,
    fn(item) { item.0 },
    "key 取字段",
  )
}

///|
test "cutoff 过滤：索引结果不包含低于 cutoff 的候选" {
  let choices : Array[String] = ["moon", "moonshot", "month", "mars"]
  let index = Index::build(choices, 3, fn(s) { s })
  let result = index.search("moon", 4, 0.5, Metric::Levenshtein)
  @test.assert_eq(result.length(), 2)
  for i = 0; i < result.length(); i = i + 1 {
    @test.assert_eq(result[i].1 >= 0.5, true)
  }
}

///|
/// 回归（LCSseq 不得漏掉超过阈值的候选）
///
/// 反例：query `"beac"` 与候选 `"bcec"` 在 n=2 时没有公共 2-gram
/// （query 的 gram 是 be / ea / ac，候选的是 be / ec / ce——`"be"` 其实共有，
/// 但 `"bcec"` 的 gram 集合是 {be, ec, ce}，与 {be, ea, ac} 的交集只有 "be"，
/// 因此它会被登记进 postings；但它**同时**也落在「与 query 无公共 gram」的另一侧，
/// 关键在于它自身的 gram 与 query 的 gram 不匹配，导致它在本例中不在候选池内）。
///
/// 关键数字：
/// - LCSseq 距离 = max(4,4) - LCS("beac","bcec") = 4 - 3 = **1**
/// - Levenshtein 距离 = **2**
/// - q-gram 下界 = (4 - 2 + 1) / 2 = **1.5**
///
/// 旧实现把 q-gram 下界套在 LCSseq 上，算出相似度上界 1 - 1.5/4 = 0.625，
/// 而 `"bcec"` 的真实相似度是 0.75，落在 cutoff=0.75 之上却被上界误剪掉。
/// 修复：LCSseq / Indel 不是编辑距离，改用长度差下界（0.75 <= 上界，候选得以保留）。
///
/// 参见 index.mbt 中 qgram_lower_bound 的注释。
test "回归：LCSseq 在 cutoff 边界不得漏掉超过阈值的候选" {
  let query = "beac"
  let choices : Array[String] = ["bebeceeb", "", "bcec", "", "aa"]
  let key = fn(s) { s }
  // 前置事实：bcec 的真实相似度恰好等于 cutoff，且 LCSseq 距离小于 Levenshtein 距离
  assert_close(
    normalized_similarity("bcec", query, Metric::LCSseq),
    0.75,
    "bcec 的 LCSseq 归一化相似度",
  )
  assert_eq(lcsseq_distance("bcec", query), 1)
  assert_eq(levenshtein_distance("bcec", query), 2)
  // 索引检索必须与 top_k 逐项相同
  for n in [2, 3] {
    let index = Index::build(choices, n, key)
    for cut in [0.0, 0.5, 0.75, 1.0] {
      assert_index_matches_top_k(
        index,
        choices,
        query,
        3,
        cut,
        Metric::LCSseq,
        key,
        "回归 LCSseq n=\{n} cutoff=\{cut}",
      )
      assert_index_matches_top_k(
        index,
        choices,
        query,
        3,
        cut,
        Metric::Indel,
        key,
        "回归 Indel n=\{n} cutoff=\{cut}",
      )
    }
  }
}

///|
/// 回归：LCSseq / Indel 的相似度上界不得小于真实值。
///
/// 对每个候选算出「长度差下界」给出的相似度上界，它必须 >= 真实相似度，
/// 否则上界就是过紧的、会导致漏候选。
test "回归：LCSseq / Indel 的相似度上界不小于真实相似度" {
  let all : Array[String] = [
    "beac", "bcec", "bebeceeb", "aa", "", "a", "b", "c", "ab", "ba", "bc", "cb",
    "ac", "ca", "ea", "ae", "abc", "bca", "cba", "bac", "cab", "acb", "be", "ec",
    "ce", "bcx", "beacx", "xbeac", "beacc", "bbeac", "bea", "bacx", "abcd", "abdc",
    "dcba", "xabc", "abcdx", "abcde", "abcdef",
  ]
  for q in all {
    for c in all {
      let ql = code_point_len(q)
      let cl = code_point_len(c)
      let diff = if ql > cl { ql - cl } else { cl - ql }
      let max_len = if ql > cl { ql } else { cl }
      let sum_len = ql + cl
      // LCSseq：分母 max_len，距离下界为长度差
      let ub_lcs = 1.0 - diff.to_double() / max_len.to_double()
      let real_lcs = normalized_similarity(q, c, Metric::LCSseq)
      if real_lcs > ub_lcs + 0.000000001 {
        abort(
          "fuzzy: LCSseq 上界过紧：q=\{q} c=\{c} 上界=\{ub_lcs} 真实=\{real_lcs}",
        )
      }
      // Indel：分母 sum_len，距离下界为长度差
      let ub_ind = 1.0 - diff.to_double() / sum_len.to_double()
      let real_ind = normalized_similarity(q, c, Metric::Indel)
      if real_ind > ub_ind + 0.000000001 {
        abort(
          "fuzzy: Indel 上界过紧：q=\{q} c=\{c} 上界=\{ub_ind} 真实=\{real_ind}",
        )
      }
    }
  }
}
