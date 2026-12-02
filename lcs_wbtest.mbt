///|
test "LCS 长度：基本用例" {
  @test.assert_eq(lcs_length("kitten", "sitting"), 4)
  @test.assert_eq(lcs_length("ab", "ba"), 1)
  @test.assert_eq(lcs_length("CA", "ABC"), 1)
  @test.assert_eq(lcs_length("", ""), 0)
  @test.assert_eq(lcs_length("", "abc"), 0)
  @test.assert_eq(lcs_length("abc", "abc"), 3)
  @test.assert_eq(lcs_length("你好", "好你"), 1)
}

///|
test "LCSseq 距离 = max(len) - LCS" {
  @test.assert_eq(lcsseq_distance("kitten", "sitting"), 3)
  @test.assert_eq(lcsseq_distance("CA", "ABC"), 2)
  @test.assert_eq(lcsseq_distance("ab", "ba"), 1)
  @test.assert_eq(lcsseq_distance("abc", "xyz"), 3)
  @test.assert_eq(lcsseq_distance("", ""), 0)
  @test.assert_eq(lcsseq_distance("", "abc"), 3)
}

///|
test "Indel 距离 = len(a) + len(b) - 2 * LCS" {
  @test.assert_eq(indel_distance("kitten", "sitting"), 5)
  @test.assert_eq(indel_distance("CA", "ABC"), 3)
  @test.assert_eq(indel_distance("ab", "ba"), 2)
  @test.assert_eq(indel_distance("abc", "xyz"), 6)
  @test.assert_eq(indel_distance("", ""), 0)
  @test.assert_eq(indel_distance("moonshot", "moon"), 4)
}
