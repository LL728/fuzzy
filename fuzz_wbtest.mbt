///|
test "partial_ratio：与夹具里的本包口径参考值逐项一致" {
  for i = 0; i < fuzz_cases.length(); i = i + 1 {
    let (a, b) = fuzz_cases[i]
    assert_close(
      partial_ratio(a, b),
      fuzz_partial_expected[i],
      "partial 第 \{i} 组",
    )
  }
}

///|
test "partial_ratio：结果不高于 RapidFuzz fuzz.partial_ratio" {
  // RapidFuzz 允许两侧子串都截断，对齐集合是本包的超集，所以本包分数是它的下界。
  for i = 0; i < fuzz_cases.length(); i = i + 1 {
    let (a, b) = fuzz_cases[i]
    @test.assert_eq(
      partial_ratio(a, b) <= fuzz_partial_rapidfuzz[i] + 0.000000001,
      true,
      msg="第 \{i} 组：本包 \{partial_ratio(a, b)} 不应高于 RapidFuzz \{fuzz_partial_rapidfuzz[i]}",
    )
  }
}

///|
test "token_sort_ratio：与 RapidFuzz 逐值一致" {
  for i = 0; i < fuzz_cases.length(); i = i + 1 {
    let (a, b) = fuzz_cases[i]
    assert_close(
      token_sort_ratio(a, b),
      fuzz_token_sort_ref[i],
      "token_sort 第 \{i} 组",
    )
  }
}

///|
test "token_set_ratio：与 RapidFuzz 逐值一致" {
  for i = 0; i < fuzz_cases.length(); i = i + 1 {
    let (a, b) = fuzz_cases[i]
    assert_close(
      token_set_ratio(a, b),
      fuzz_token_set_ref[i],
      "token_set 第 \{i} 组",
    )
  }
}

///|
test "partial_ratio：子串场景接近或等于 1.0" {
  @test.assert_eq(partial_ratio("abc", "xxabcxx"), 1.0)
  @test.assert_eq(partial_ratio("abc", "abcxx"), 1.0)
  // "xab" 与 "abc" 等长：全窗口 0.667，尾部截断窗口 "ab" 更高，为 0.8
  assert_close(partial_ratio("abc", "xab"), 0.8, "abc/xab")
  // 短串完全不在长串里时为 0；"ab"/"ba" 的尾部截断窗口 "b" 与 "ab" 共享一个码点，得 0.667
  @test.assert_eq(partial_ratio("abc", "xyz"), 0.0)
  assert_close(partial_ratio("ab", "ba"), 0.6666666666666666, "ab/ba")
  // 中文子串
  @test.assert_eq(partial_ratio("你好", "你好世界"), 1.0)
}

///|
test "partial_ratio：双空 1.0、单空 0.0，与功能 1 的边界规则一致" {
  @test.assert_eq(partial_ratio("", ""), 1.0)
  @test.assert_eq(partial_ratio("", "abc"), 0.0)
  @test.assert_eq(partial_ratio("abc", ""), 0.0)
  @test.assert_eq(
    partial_ratio("", ""),
    levenshtein_normalized_similarity("", ""),
  )
}

///|
test "partial_ratio：对称且落在 [0, 1]" {
  let pairs : Array[(String, String)] = [
    ("abc", "xxabcxx"),
    ("kitten", "sitting"),
    ("你好", "你好世界"),
    ("moon", "moonshot"),
  ]
  for i = 0; i < pairs.length(); i = i + 1 {
    let (a, b) = pairs[i]
    assert_close(
      partial_ratio(a, b),
      partial_ratio(b, a),
      "对称 第 \{i} 组",
    )
    @test.assert_eq(partial_ratio(a, b) >= 0.0, true)
    @test.assert_eq(partial_ratio(a, b) <= 1.0, true)
  }
}

///|
test "token_sort_ratio：词序颠倒为 1.0，多处空白与制表符等价" {
  @test.assert_eq(token_sort_ratio("a b c", "c b a"), 1.0)
  @test.assert_eq(token_sort_ratio("a\tb\tc", "c b a"), 1.0)
  @test.assert_eq(token_sort_ratio("  a  b ", "b a"), 1.0)
  // 词数相同但词内容不同，分数严格小于 1
  @test.assert_eq(token_sort_ratio("ab cd", "abc de") < 1.0, true)
}

///|
test "token_set_ratio：子集 / 超集关系返回 1.0" {
  @test.assert_eq(
    token_set_ratio("fuzzy was a bear", "fuzzy fuzzy was a bear"),
    1.0,
  )
  @test.assert_eq(
    token_set_ratio("fuzzy was a bear but not a dog", "fuzzy was a bear"),
    1.0,
  )
  // 超集方向同样 1.0（对称）
  @test.assert_eq(
    token_set_ratio("fuzzy was a bear", "fuzzy was a bear but not a dog"),
    1.0,
  )
}

///|
test "token_set_ratio：有明确分歧时分数小于 1，且高于 token_sort_ratio" {
  let a = "fuzzy was a bear but not a dog"
  let b = "fuzzy was a bear but not a cat"
  @test.assert_eq(token_set_ratio(a, b) < 1.0, true)
  @test.assert_eq(token_sort_ratio(a, b) < 1.0, true)
  @test.assert_eq(token_set_ratio(a, b) >= token_sort_ratio(a, b), true)
}

///|
test "token_set_ratio：无交集时为 0 或按差集打分，双空边界" {
  @test.assert_eq(token_set_ratio("", ""), 0.0)
  @test.assert_eq(token_set_ratio("", "abc"), 0.0)
  @test.assert_eq(token_set_ratio("abc", ""), 0.0)
  // 完全没有共同词，但差集文本本身相似时分数由差集决定
  let disjoint = token_set_ratio("ab cd", "ab ef")
  @test.assert_eq(disjoint >= 0.0, true)
  @test.assert_eq(disjoint < 1.0, true)
}

///|
test "token_ratio：与 RapidFuzz 逐值一致" {
  for i = 0; i < fuzz_cases.length(); i = i + 1 {
    let (a, b) = fuzz_cases[i]
    assert_close(
      token_ratio(a, b),
      fuzz_token_ratio_ref[i],
      "token_ratio 第 \{i} 组",
    )
  }
}

///|
test "token_ratio：等于 token_sort_ratio 与 token_set_ratio 的较大者" {
  let pairs : Array[(String, String)] = [
    ("fuzzy was a bear", "wuzzy fuzzy was a bear"),
    ("ab cd", "abc de"),
    ("", ""),
    ("a b c", "c b a"),
    ("你好 世界", "世界 你好"),
  ]
  for i = 0; i < pairs.length(); i = i + 1 {
    let (a, b) = pairs[i]
    let sort = token_sort_ratio(a, b)
    let set = token_set_ratio(a, b)
    @test.assert_eq(
      token_ratio(a, b) == (if sort > set { sort } else { set }),
      true,
      msg="第 \{i} 组",
    )
  }
}

///|
test "切词：Unicode 空白与重复空白都会被正确处理" {
  // 全角空格 U+3000 也是空白，与 Python str.split() 一致
  @test.assert_eq(token_sort_ratio("a\u{3000}b", "b a"), 1.0)
  // 只有空白 → 没有词 → token_set 为 0，token_sort 退化为空串比较
  @test.assert_eq(token_set_ratio("   ", "a"), 0.0)
  @test.assert_eq(token_sort_ratio("   ", "  "), 1.0)
}
