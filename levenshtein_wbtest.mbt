///|
test "code_point_len 按码点计数，不按字节也不按 UTF-16 码元" {
  @test.assert_eq(code_point_len(""), 0)
  @test.assert_eq(code_point_len("abc"), 3)
  @test.assert_eq(code_point_len("你好"), 2)
  @test.assert_eq(code_point_len("😀"), 1)
  @test.assert_eq(code_point_len("a😀b"), 3)
  @test.assert_eq(code_point_len("héllo"), 5)
}

///|
test "Levenshtein 距离：空串、单字符、相同、完全不同" {
  @test.assert_eq(levenshtein_distance("", ""), 0)
  @test.assert_eq(levenshtein_distance("", "abc"), 3)
  @test.assert_eq(levenshtein_distance("abc", ""), 3)
  @test.assert_eq(levenshtein_distance("abc", "abc"), 0)
  @test.assert_eq(levenshtein_distance("a", "a"), 0)
  @test.assert_eq(levenshtein_distance("a", "b"), 1)
  @test.assert_eq(levenshtein_distance("abc", "xyz"), 3)
}

///|
test "Levenshtein 距离：经典样例" {
  @test.assert_eq(levenshtein_distance("kitten", "sitting"), 3)
  @test.assert_eq(levenshtein_distance("saturday", "sunday"), 3)
  @test.assert_eq(levenshtein_distance("moonshot", "moon"), 4)
  @test.assert_eq(levenshtein_distance("你好", "你好吗"), 1)
  @test.assert_eq(levenshtein_distance("héllo", "hello"), 1)
}

///|
test "normalize_distance：零长度返回 1.0，越界被夹取" {
  @test.assert_eq(normalize_distance(0, 0), 1.0)
  @test.assert_eq(normalize_distance(3, 3), 0.0)
  assert_close(normalize_distance(1, 3), 0.6666666666666667, "1/3")
  // DamerauLevenshtein 的距离可能超过 max(len)，夹取后不应为负。
  @test.assert_eq(normalize_distance(10, 4), 0.0)
  // 距离为 0 但 max_length 非 0。
  @test.assert_eq(normalize_distance(0, 5), 1.0)
}

///|
test "Levenshtein 归一化相似度：四类边界各有断言" {
  // 两边都空
  @test.assert_eq(levenshtein_normalized_similarity("", ""), 1.0)
  // 一边空、另一边非空
  @test.assert_eq(levenshtein_normalized_similarity("", "abc"), 0.0)
  @test.assert_eq(levenshtein_normalized_similarity("abc", ""), 0.0)
  // 完全相同
  @test.assert_eq(levenshtein_normalized_similarity("abc", "abc"), 1.0)
  @test.assert_eq(levenshtein_normalized_similarity("a", "a"), 1.0)
  // 完全不同
  @test.assert_eq(levenshtein_normalized_similarity("abc", "xyz"), 0.0)
  @test.assert_eq(levenshtein_normalized_similarity("a", "b"), 0.0)
}

///|
/// 手写对拍表：期望值由 RapidFuzz 3.14.7 的
/// `Levenshtein.normalized_similarity` 得出，容差 1e-9。
/// 29 组 × 8 个算法的完整夹具见 `rapidfuzz_vectors_wbtest.mbt`。
test "Levenshtein 归一化相似度：与 RapidFuzz 一致（容差 1e-9）" {
  let cases : Array[(String, String, Double)] = [
    ("", "", 1.0),
    ("", "abc", 0.0),
    ("abc", "", 0.0),
    ("abc", "abc", 1.0),
    ("abc", "xyz", 0.0),
    ("a", "b", 0.0),
    ("ab", "ba", 0.0),
    ("CA", "ABC", 0.0),
    ("kitten", "sitting", 0.5714285714285714),
    ("saturday", "sunday", 0.625),
    ("moonshot", "moon", 0.5),
    ("你好", "你好吗", 0.6666666666666667),
    ("héllo", "hello", 0.8),
  ]
  for i = 0; i < cases.length(); i = i + 1 {
    let (a, b, expected) = cases[i]
    assert_close(
      levenshtein_normalized_similarity(a, b),
      expected,
      "levenshtein_normalized_similarity(\"\{a}\", \"\{b}\")",
    )
  }
}
