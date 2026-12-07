///|
test "加权 Levenshtein：与 RapidFuzz 的 weights 参数逐值一致（29 组 × 6 组权重）" {
  @test.assert_eq(weighted_cases.length(), 29)
  @test.assert_eq(weighted_triples.length(), weighted_ref.length())
  for w = 0; w < weighted_triples.length(); w = w + 1 {
    let (ins, del, sub) = weighted_triples[w]
    @test.assert_eq(weighted_ref[w].length(), weighted_cases.length())
    for i = 0; i < weighted_cases.length(); i = i + 1 {
      let (a, b) = weighted_cases[i]
      @test.assert_eq(
        levenshtein_distance_weighted(a, b, ins, del, sub),
        weighted_ref[w][i],
      )
    }
  }
}

///|
test "加权 Levenshtein：插入与删除权重不等时结果不对称" {
  // ("", "abc") 只有插入，(2,3,1) 下是 3*2=6；反向只有删除，是 3*3=9
  @test.assert_eq(levenshtein_distance_weighted("", "abc", 2, 3, 1), 6)
  @test.assert_eq(levenshtein_distance_weighted("abc", "", 2, 3, 1), 9)
  // 对称权重下必然对称
  @test.assert_eq(
    levenshtein_distance_weighted("abcd", "badc", 2, 2, 3),
    levenshtein_distance_weighted("badc", "abcd", 2, 2, 3),
  )
  // 等权时退化成普通编辑距离
  @test.assert_eq(
    levenshtein_distance_weighted("kitten", "sitting", 1, 1, 1),
    3,
  )
}

///|
test "加权 Levenshtein：{1,1,1} 与 {1,1,2} 分别是 levenshtein_distance 与 indel_distance" {
  for i = 0; i < weighted_cases.length(); i = i + 1 {
    let (a, b) = weighted_cases[i]
    @test.assert_eq(
      levenshtein_distance_weighted(a, b, 1, 1, 1),
      levenshtein_distance(a, b),
    )
    @test.assert_eq(
      levenshtein_distance_weighted(a, b, 1, 1, 2),
      indel_distance(a, b),
    )
    // Indel 的展开式（len_a + len_b - 2*LCS）必须与加权 DP 相等
    @test.assert_eq(
      indel_distance(a, b),
      code_point_len(a) + code_point_len(b) - 2 * lcs_length(a, b),
    )
    // Metric 分派也走同一条路径
    @test.assert_eq(
      Metric::Indel.distance(a, b),
      levenshtein_distance_weighted(a, b, 1, 1, 2).to_double(),
    )
  }
}

///|
test "加权 Levenshtein：权重非正时返回 None（可恢复），不静默算出错误距离" {
  let pairs : Array[(String, String)] = [
    ("abc", "abd"),
    ("", "abc"),
    ("abc", ""),
  ]
  for pair in pairs {
    let (a, b) = pair
    @test.assert_eq(
      levenshtein_distance_weighted_opt(a, b, 0, 1, 1) is None,
      true,
    )
    @test.assert_eq(
      levenshtein_distance_weighted_opt(a, b, 1, 0, 1) is None,
      true,
    )
    @test.assert_eq(
      levenshtein_distance_weighted_opt(a, b, 1, 1, 0) is None,
      true,
    )
    @test.assert_eq(
      levenshtein_distance_weighted_opt(a, b, -1, 1, 1) is None,
      true,
    )
    // 合法权重给 Some
    @test.assert_eq(
      levenshtein_distance_weighted_opt(a, b, 1, 1, 1) is Some(_),
      true,
    )
  }
}
