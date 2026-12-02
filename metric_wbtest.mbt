///|
test "Metric::distance：每个算法至少 3 组用例" {
  let cases : Array[(Metric, String, String, Int32)] = [
    // Levenshtein
    (Metric::Levenshtein, "kitten", "sitting", 3),
    (Metric::Levenshtein, "abc", "abc", 0),
    (Metric::Levenshtein, "", "abc", 3),
    // DamerauLevenshtein
    (Metric::DamerauLevenshtein, "ab", "ba", 1),
    (Metric::DamerauLevenshtein, "CA", "ABC", 2),
    (Metric::DamerauLevenshtein, "kitten", "sitting", 3),
    // OSA
    (Metric::OSA, "ab", "ba", 1),
    (Metric::OSA, "CA", "ABC", 3),
    (Metric::OSA, "kitten", "sitting", 3),
    // Hamming（等长）
    (Metric::Hamming, "abcd", "abdd", 1),
    (Metric::Hamming, "abc", "abc", 0),
    (Metric::Hamming, "abc", "xyz", 3),
    // Jaro（距离 = 1 - 相似度，用 1e-9 容差的用例另测）
    (Metric::Jaro, "moon", "moon", 0),
    // LCSseq
    (Metric::LCSseq, "kitten", "sitting", 3),
    (Metric::LCSseq, "CA", "ABC", 2),
    (Metric::LCSseq, "ab", "ba", 1),
    // Indel
    (Metric::Indel, "kitten", "sitting", 5),
    (Metric::Indel, "CA", "ABC", 3),
    (Metric::Indel, "moonshot", "moon", 4),
  ]
  for i = 0; i < cases.length(); i = i + 1 {
    let (metric, a, b, expected) = cases[i]
    @test.assert_eq(
      metric.distance(a, b),
      Double::from_int(expected),
      msg="\{metric.name()}: \"\{a}\" vs \"\{b}\"",
    )
  }
}

///|
test "Metric::distance 对 Jaro / JaroWinkler 返回 1 - 相似度" {
  assert_close(
    Metric::Jaro.distance("MARTHA", "MARHTA"),
    1.0 - 0.9444444444444445,
    "Jaro MARTHA",
  )
  assert_close(
    Metric::JaroWinkler.distance("MARTHA", "MARHTA"),
    1.0 - 0.9611111111111111,
    "JaroWinkler MARTHA",
  )
  assert_close(
    Metric::JaroWinkler.distance("DIXON", "DICKSONX"),
    1.0 - 0.8133333333333332,
    "JaroWinkler DIXON",
  )
}

///|
test "Metric::normalized_similarity：每个算法至少 1 组，分母符合文档" {
  assert_close(
    Metric::Levenshtein.normalized_similarity("kitten", "sitting"),
    0.5714285714285714,
    "Levenshtein",
  )
  assert_close(
    Metric::DamerauLevenshtein.normalized_similarity("CA", "ABC"),
    0.33333333333333337,
    "DamerauLevenshtein",
  )
  assert_close(Metric::OSA.normalized_similarity("CA", "ABC"), 0.0, "OSA")
  assert_close(
    Metric::Hamming.normalized_similarity("abcd", "abdd"),
    0.75,
    "Hamming",
  )
  assert_close(
    Metric::Jaro.normalized_similarity("MARTHA", "MARHTA"),
    0.9444444444444445,
    "Jaro",
  )
  assert_close(
    Metric::JaroWinkler.normalized_similarity("MARTHA", "MARHTA"),
    0.9611111111111111,
    "JaroWinkler",
  )
  assert_close(
    Metric::LCSseq.normalized_similarity("kitten", "sitting"),
    0.5714285714285714,
    "LCSseq",
  )
  assert_close(
    Metric::Indel.normalized_similarity("kitten", "sitting"),
    0.6153846153846154,
    "Indel",
  )
}

///|
test "归一化相似度的边界：两串都空为 1.0，一边空为 0.0" {
  let all_metrics : Array[Metric] = [
    Metric::Levenshtein,
    Metric::DamerauLevenshtein,
    Metric::OSA,
    Metric::Jaro,
    Metric::JaroWinkler,
    Metric::LCSseq,
    Metric::Indel,
  ]
  for i = 0; i < all_metrics.length(); i = i + 1 {
    let metric = all_metrics[i]
    @test.assert_eq(
      metric.normalized_similarity("", ""),
      1.0,
      msg="\{metric.name()} 空/空",
    )
    @test.assert_eq(
      metric.normalized_similarity("", "abc"),
      0.0,
      msg="\{metric.name()} 空/abc",
    )
    @test.assert_eq(
      metric.normalized_similarity("abc", ""),
      0.0,
      msg="\{metric.name()} abc/空",
    )
  }
}

///|
test "Hamming 不等长：distance_opt / normalized_similarity_opt 返回 None" {
  @test.assert_eq(
    Metric::Hamming.distance_opt("abc", "ab") is None,
    true,
    msg="distance_opt",
  )
  @test.assert_eq(
    Metric::Hamming.normalized_similarity_opt("abc", "ab") is None,
    true,
    msg="normalized_similarity_opt",
  )
  // 其他算法在同样输入下都有定义，不能被 Hamming 的约束牵连。
  @test.assert_eq(Metric::Levenshtein.distance_opt("abc", "ab"), Some(1.0))
  @test.assert_eq(Metric::LCSseq.distance_opt("abc", "ab"), Some(1.0))
}

///|
test "distance_opt 与 distance 在 Hamming 等长时结果相同" {
  @test.assert_eq(Metric::Hamming.distance_opt("abc", "abd"), Some(1.0))
  @test.assert_eq(Metric::Hamming.distance("abc", "abd"), 1.0)
  @test.assert_eq(
    Metric::Hamming.normalized_similarity_opt("abc", "abd"),
    Some(0.6666666666666667),
  )
}

///|
test "自由函数入口与枚举方法一致" {
  let metrics : Array[Metric] = [
    Metric::Levenshtein,
    Metric::DamerauLevenshtein,
    Metric::OSA,
    Metric::Jaro,
    Metric::JaroWinkler,
    Metric::LCSseq,
    Metric::Indel,
  ]
  for i = 0; i < metrics.length(); i = i + 1 {
    let metric = metrics[i]
    @test.assert_eq(
      distance("kitten", "sitting", metric),
      metric.distance("kitten", "sitting"),
      msg="distance \{metric.name()}",
    )
    @test.assert_eq(
      normalized_similarity("kitten", "sitting", metric),
      metric.normalized_similarity("kitten", "sitting"),
      msg="normalized_similarity \{metric.name()}",
    )
  }
}

///|
test "Metric::name 与变体一一对应" {
  @test.assert_eq(Metric::Levenshtein.name(), "Levenshtein")
  @test.assert_eq(Metric::DamerauLevenshtein.name(), "DamerauLevenshtein")
  @test.assert_eq(Metric::OSA.name(), "OSA")
  @test.assert_eq(Metric::Hamming.name(), "Hamming")
  @test.assert_eq(Metric::Jaro.name(), "Jaro")
  @test.assert_eq(Metric::JaroWinkler.name(), "JaroWinkler")
  @test.assert_eq(Metric::LCSseq.name(), "LCSseq")
  @test.assert_eq(Metric::Indel.name(), "Indel")
}
