///|
/// 早停契约（距离）：`d <= cutoff` 必须返回精确值；`d > cutoff` 时返回值必须
/// `> cutoff` 且 `<= d`（下界）。对每个用例、每个 cutoff 都检查这两条。
test "distance_with_cutoff：未触发剪枝时精确，触发时是 > cutoff 的下界" {
  let cutoffs : Array[Double] = [0.0, 1.0, 2.0, 3.0, 5.0, 10.0, 100.0]
  for metric in [Metric::Levenshtein, Metric::Indel] {
    for i = 0; i < weighted_cases.length(); i = i + 1 {
      let (a, b) = weighted_cases[i]
      let exact = metric.distance(a, b)
      for c = 0; c < cutoffs.length(); c = c + 1 {
        let cutoff = cutoffs[c]
        let bounded = metric.distance_with_cutoff(a, b, cutoff)
        if exact <= cutoff {
          // 过线：必须精确
          assert_close(
            bounded,
            exact,
            "\{metric.name()} 精确 a=\{a} b=\{b} cutoff=\{cutoff}",
          )
          // 未过线：返回值是下界，且严格大于 cutoff
        } else if bounded <= cutoff || bounded > exact {
          abort(
            "fuzzy: \{metric.name()} 早停越界 a=\{a} b=\{b} cutoff=\{cutoff} 精确=\{exact} 返回=\{bounded}",
          )
        }
      }
    }
  }
}

///|
/// 早停契约（相似度）：`sim >= score_cutoff` 必须返回精确值；`sim < score_cutoff` 时
/// 返回值必须 `>= sim` 且 `< score_cutoff`（上界）。
test "normalized_similarity_with_cutoff：未触发剪枝时精确，触发时是 < cutoff 的上界" {
  let cutoffs : Array[Double] = [0.0, 0.25, 0.5, 0.75, 0.9, 1.0]
  for metric in [Metric::Levenshtein, Metric::Indel] {
    for i = 0; i < weighted_cases.length(); i = i + 1 {
      let (a, b) = weighted_cases[i]
      let exact = metric.normalized_similarity(a, b)
      for c = 0; c < cutoffs.length(); c = c + 1 {
        let cutoff = cutoffs[c]
        let bounded = metric.normalized_similarity_with_cutoff(a, b, cutoff)
        let context = "\{metric.name()} a=\{a} b=\{b} cutoff=\{cutoff}"
        if exact >= cutoff {
          assert_close(bounded, exact, "精确分支 \{context}")
        } else {
          @test.assert_eq(
            bounded >= exact,
            true,
            msg="上界不得低于真实值 \{context} 真实=\{exact} 返回=\{bounded}",
          )
          @test.assert_eq(
            bounded < cutoff,
            true,
            msg="上界必须严格低于 cutoff \{context} 返回=\{bounded}",
          )
        }
      }
    }
  }
}

///|
/// 剪枝**确实发生**：`("abc", "xyz")` 的 Levenshtein 距离是 3，
/// cutoff = 1 时第一行最小值已经超过 1（第二行返回 2），返回的是 2 而不是 3。
test "早停确实发生：返回值严格小于真实距离" {
  @test.assert_eq(levenshtein_distance("abc", "xyz"), 3)
  @test.assert_eq(
    Metric::Levenshtein.distance_with_cutoff("abc", "xyz", 1.0),
    2.0,
  )
  // 相似度侧：真实分数 0，cutoff 0.5 时返回 1 - 2/3
  @test.assert_eq(Metric::Levenshtein.normalized_similarity("abc", "xyz"), 0.0)
  let bounded = Metric::Levenshtein.normalized_similarity_with_cutoff(
    "abc", "xyz", 0.5,
  )
  assert_close(bounded, 0.3333333333333333, "早停相似度上界")
  // cutoff 放到 0.3 以下就不再剪枝，必须精确
  @test.assert_eq(
    Metric::Levenshtein.normalized_similarity_with_cutoff("abc", "xyz", 0.3),
    0.0,
  )
  // cutoff 足够大时不剪枝
  @test.assert_eq(
    Metric::Levenshtein.distance_with_cutoff("abc", "xyz", 3.0),
    3.0,
  )
}

///|
/// 其余 metric 没有早停实现，`*_with_cutoff` 必须等于精确值（契约的最保守形式）。
test "其余 metric 的 *_with_cutoff 与精确值完全相同" {
  let metrics : Array[Metric] = [
    Metric::DamerauLevenshtein,
    Metric::OSA,
    Metric::Jaro,
    Metric::JaroWinkler,
    Metric::LCSseq,
    Metric::Prefix,
    Metric::Postfix,
  ]
  let pairs : Array[(String, String)] = [
    ("kitten", "sitting"),
    ("abc", "xyz"),
    ("", ""),
    ("abc", ""),
    ("你好", "你好世界"),
  ]
  for metric in metrics {
    for pair in pairs {
      let (a, b) = pair
      for cutoff in [0.0, 0.5, 1.0] {
        assert_close(
          metric.normalized_similarity_with_cutoff(a, b, cutoff),
          metric.normalized_similarity(a, b),
          "\{metric.name()} cutoff 一致性 a=\{a} b=\{b} cutoff=\{cutoff}",
        )
      }
      for cutoff in [0.0, 2.0, 9.0] {
        assert_close(
          metric.distance_with_cutoff(a, b, cutoff),
          metric.distance(a, b),
          "\{metric.name()} 距离 cutoff 一致性 a=\{a} b=\{b}",
        )
      }
    }
  }
}

///|
/// Hamming 只在等长时有定义，单独验证：等长时 `*_with_cutoff` 等于精确值。
test "Hamming：等长时 *_with_cutoff 与精确值相同" {
  let pairs : Array[(String, String)] = [
    ("abc", "abd"),
    ("abc", "abc"),
    ("", ""),
    ("你好", "你们"),
  ]
  for pair in pairs {
    let (a, b) = pair
    assert_close(
      Metric::Hamming.normalized_similarity_with_cutoff(a, b, 0.5),
      Metric::Hamming.normalized_similarity(a, b),
      "Hamming 相似度 a=\{a} b=\{b}",
    )
    assert_close(
      Metric::Hamming.distance_with_cutoff(a, b, 1.0),
      Metric::Hamming.distance(a, b),
      "Hamming 距离 a=\{a} b=\{b}",
    )
  }
}

///|
/// cutoff 取极端值时不得越界：负数（全部过线）、超过最大可能距离、超过 1 的相似度。
test "cutoff 边界：负数与超大值仍然满足契约" {
  let (a, b) = ("abcdef", "abqdef")
  let exact_d = Metric::Levenshtein.distance(a, b)
  @test.assert_eq(exact_d, 1.0)
  // 负数 cutoff：d > cutoff，返回值是 > cutoff 的下界（本例最小值是 0/1 行内）
  let low = Metric::Levenshtein.distance_with_cutoff(a, b, -5.0)
  @test.assert_eq(low > -5.0, true)
  @test.assert_eq(low <= exact_d, true)
  // 超大 cutoff：必然精确
  @test.assert_eq(
    Metric::Levenshtein.distance_with_cutoff(a, b, 1000000.0),
    exact_d,
  )
  // 相似度 > 1：sim < cutoff，返回值是 >= sim 的上界
  let s = Metric::Levenshtein.normalized_similarity_with_cutoff(a, b, 1.5)
  @test.assert_eq(s >= exact_d / 6.0, true)
  @test.assert_eq(s < 1.5, true)
}
