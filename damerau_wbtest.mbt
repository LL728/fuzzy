///|
test "OSA 距离：相邻对换计 1" {
  @test.assert_eq(osa_distance("ab", "ba"), 1)
  @test.assert_eq(osa_distance("abc", "acb"), 1)
  @test.assert_eq(osa_distance("kitten", "sitting"), 3)
  @test.assert_eq(osa_distance("", ""), 0)
  @test.assert_eq(osa_distance("", "abc"), 3)
}

///|
test "OSA 是受限版本：不支持多步对换（CA -> ABC 得 3）" {
  @test.assert_eq(osa_distance("CA", "ABC"), 3)
}

///|
test "Damerau-Levenshtein：完整版本的多步对换" {
  @test.assert_eq(damerau_levenshtein_distance("ab", "ba"), 1)
  @test.assert_eq(damerau_levenshtein_distance("kitten", "sitting"), 3)
  @test.assert_eq(damerau_levenshtein_distance("", ""), 0)
  @test.assert_eq(damerau_levenshtein_distance("", "abc"), 3)
  // 经典反例：restricted 版本给 3，unrestricted 版本给 2。
  @test.assert_eq(damerau_levenshtein_distance("CA", "ABC"), 2)
}

///|
test "Damerau-Levenshtein 与 OSA 只在多步对换时不同" {
  @test.assert_eq(damerau_levenshtein_distance("abc", "xyz"), 3)
  @test.assert_eq(osa_distance("abc", "xyz"), 3)
  @test.assert_eq(damerau_levenshtein_distance("你好", "好你"), 1)
  @test.assert_eq(osa_distance("你好", "好你"), 1)
}
