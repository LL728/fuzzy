///|
/// Prefix / Postfix 相关的索引精确性用例。
///
/// 单独成文件是因为 `index_wbtest.mbt` 已接近 400 行上限（本仓库约定单文件 ≤ 400 行），
/// 而这两组用例只涉及 `affix.mbt` 与 `length_upper_bound` 在 `Prefix` / `Postfix`
/// 两个新变体上的行为，与其他 metric 的一致性矩阵彼此独立。
///
/// 共享的断言辅助函数（`assert_index_matches_top_k` / `check_matrix`）仍在
/// `index_wbtest.mbt` 里——同包的 `*_wbtest.mbt` 会一起编译，跨文件可见。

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
