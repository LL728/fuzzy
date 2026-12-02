///|
test "Jaro 相似度：标准样例" {
  assert_close(
    jaro_similarity("MARTHA", "MARHTA"),
    0.9444444444444445,
    "MARTHA",
  )
  assert_close(
    jaro_similarity("DIXON", "DICKSONX"),
    0.7666666666666666,
    "DIXON",
  )
  assert_close(jaro_similarity("abc", "abd"), 0.7777777777777777, "abc/abd")
  assert_close(jaro_similarity("moon", "moon"), 1.0, "moon/moon")
  assert_close(
    jaro_similarity("hello", "world"),
    0.4666666666666666,
    "hello/world",
  )
}

///|
test "Jaro 相似度：空串分支" {
  assert_close(jaro_similarity("", ""), 1.0, "空/空")
  assert_close(jaro_similarity("", "abc"), 0.0, "空/abc")
  assert_close(jaro_similarity("abc", ""), 0.0, "abc/空")
}

///|
test "Jaro-Winkler：jaro > 0.7 时按前缀加成，最多 4 个码点" {
  assert_close(
    jaro_winkler_similarity("MARTHA", "MARHTA"),
    0.9611111111111111,
    "MARTHA/MARHTA",
  )
  assert_close(
    jaro_winkler_similarity("DIXON", "DICKSONX"),
    0.8133333333333332,
    "DIXON/DICKSONX",
  )
  assert_close(
    jaro_winkler_similarity("abcdxyz", "abcd123"),
    0.8285714285714286,
    "abcdxyz/abcd123",
  )
  assert_close(
    jaro_winkler_similarity("abc", "abd"),
    0.8222222222222222,
    "abc/abd",
  )
}

///|
test "Jaro-Winkler：jaro <= 0.7 时不加成，即使前缀相同" {
  // jaro = 0.666...，公共前缀 4 个码点，但低于阈值，结果与 Jaro 相同。
  assert_close(
    jaro_winkler_similarity("abcdefgh", "abcdwxyz"),
    0.6666666666666666,
    "abcdefgh/abcdwxyz",
  )
  assert_close(
    jaro_winkler_similarity("hello", "world"),
    0.4666666666666666,
    "hello/world",
  )
}
