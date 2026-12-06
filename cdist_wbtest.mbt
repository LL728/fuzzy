///|
/// 与夹具同序的查询集。
let cdist_queries : Array[String] = [
  "abc", "", "kitten", "你好", "fuzzy was a bear",
]

///|
/// 与夹具同序的候选集。
let cdist_choices : Array[String] = [
  "abc", "abd", "", "sitting", "你好世界", "bear was fuzzy", "xyz",
]

///|
test "cdist：与 RapidFuzz process.cdist(scorer=fuzz.ratio) 逐格一致" {
  let matrix = cdist(cdist_queries, cdist_choices, Metric::Indel, 0.0)
  @test.assert_eq(matrix.length(), cdist_indel_ref.length())
  for i = 0; i < cdist_indel_ref.length(); i = i + 1 {
    @test.assert_eq(
      matrix[i].length(),
      cdist_indel_ref[i].length(),
      msg="列数",
    )
    for j = 0; j < cdist_indel_ref[i].length(); j = j + 1 {
      assert_close(matrix[i][j], cdist_indel_ref[i][j], "格 (\{i},\{j})")
    }
  }
}

///|
test "cdist：每格等于该对单独的 normalized_similarity" {
  let queries : Array[String] = ["kitten", "你好"]
  let choices : Array[String] = ["sitting", "你好世界", ""]
  let matrix = cdist(queries, choices, Metric::Levenshtein, 0.0)
  for i = 0; i < queries.length(); i = i + 1 {
    for j = 0; j < choices.length(); j = j + 1 {
      assert_close(
        matrix[i][j],
        Metric::Levenshtein.normalized_similarity(queries[i], choices[j]),
        "格 (\{i},\{j})",
      )
    }
  }
}

///|
test "cdist：score_cutoff 是闭区间下界，低于阈值的格子记 0" {
  let queries : Array[String] = ["abc", "xyz"]
  let choices : Array[String] = ["abc", "abd", "xyz"]
  let matrix = cdist(queries, choices, Metric::Indel, 0.5)
  @test.assert_eq(matrix[0][0], 1.0)
  // "abc" vs "abd" 是 0.667 > 0.5，保留
  assert_close(matrix[0][1], 0.6666666666666666, "abc/abd")
  // "abc" vs "xyz" 为 0，被阈值吃掉
  @test.assert_eq(matrix[0][2], 0.0)
  @test.assert_eq(matrix[1][2], 1.0)
  // 阈值恰好等于分数时保留（闭区间）
  let exact = cdist(["abc"], ["abd"], Metric::Indel, 0.6666666666666666)
  assert_close(exact[0][0], 0.6666666666666666, "闭区间边界")
}

///|
test "cdist：空集合的边界" {
  let empty : Array[String] = []
  @test.assert_eq(cdist(empty, ["abc"], Metric::Indel, 0.0).length(), 0)
  let rows = cdist(["abc", "abd"], empty, Metric::Indel, 0.0)
  @test.assert_eq(rows.length(), 2)
  @test.assert_eq(rows[0].length(), 0)
  @test.assert_eq(rows[1].length(), 0)
}

///|
test "cdist：Hamming 不等长的一格记 0，不中止整个矩阵" {
  let matrix = cdist(["abc", "ab"], ["abc", "abcd"], Metric::Hamming, 0.0)
  @test.assert_eq(matrix[0][0], 1.0)
  // "abc" vs "abcd" 长度不等 → 无定义 → 0
  @test.assert_eq(matrix[0][1], 0.0)
  @test.assert_eq(matrix[1][0], 0.0)
  @test.assert_eq(matrix[1][1], 0.0)
}

///|
test "pdist：逐位比较同下标，长度不等时只算 min 对" {
  let queries : Array[String] = ["abc", "kitten", "你好"]
  let choices : Array[String] = ["abc", "sitting"]
  let scores = pdist(queries, choices, Metric::Indel, 0.0)
  @test.assert_eq(scores.length(), 2)
  @test.assert_eq(scores[0], 1.0)
  assert_close(
    scores[1],
    Metric::Indel.normalized_similarity("kitten", "sitting"),
    "kitten/sitting",
  )
  // 空集合
  let empty : Array[String] = []
  @test.assert_eq(pdist(empty, choices, Metric::Indel, 0.0).length(), 0)
  @test.assert_eq(pdist(queries, empty, Metric::Indel, 0.0).length(), 0)
}

///|
test "pdist：与 cdist 的对角线完全相同" {
  let queries : Array[String] = ["abc", "你好", "fuzzy"]
  let choices : Array[String] = ["abd", "你好世界", "fuzzi"]
  let diag = pdist(queries, choices, Metric::JaroWinkler, 0.0)
  let matrix = cdist(queries, choices, Metric::JaroWinkler, 0.0)
  for i = 0; i < diag.length(); i = i + 1 {
    assert_close(diag[i], matrix[i][i], "对角线 第 \{i} 项")
  }
}
