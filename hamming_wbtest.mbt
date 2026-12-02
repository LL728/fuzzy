///|
test "Hamming 距离：等长分支" {
  @test.assert_eq(hamming_distance("abcd", "abdd"), Some(1))
  @test.assert_eq(hamming_distance("abc", "abd"), Some(1))
  @test.assert_eq(hamming_distance("abc", "abc"), Some(0))
  @test.assert_eq(hamming_distance("abc", "xyz"), Some(3))
}

///|
test "Hamming 距离：不等长返回 None，不是某个数值" {
  @test.assert_eq(hamming_distance("abc", "ab") is None, true)
  @test.assert_eq(hamming_distance("ab", "abc") is None, true)
  @test.assert_eq(hamming_distance("", "abc") is None, true)
  @test.assert_eq(hamming_distance("abc", "") is None, true)
}

///|
test "Hamming 距离：两边都空时距离为 0" {
  @test.assert_eq(hamming_distance("", ""), Some(0))
}

///|
test "Hamming 距离按码点比较，不受多字节编码影响" {
  @test.assert_eq(hamming_distance("你好", "你坏"), Some(1))
  @test.assert_eq(hamming_distance("😀a", "😀b"), Some(1))
}
