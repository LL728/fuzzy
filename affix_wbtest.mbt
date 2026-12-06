///|
test "Prefix：距离与归一化相似度与 RapidFuzz 逐值一致" {
  for i = 0; i < parity_cases.length(); i = i + 1 {
    let (a, b) = parity_cases[i]
    let (dist_ref, sim_ref) = parity_prefix[i]
    assert_close(
      prefix_distance(a, b).to_double(),
      dist_ref,
      "前缀距离 第 \{i} 组",
    )
    assert_close(
      prefix_normalized_similarity(a, b),
      sim_ref,
      "前缀归一化相似度 第 \{i} 组",
    )
  }
}

///|
test "Postfix：距离与归一化相似度与 RapidFuzz 逐值一致" {
  for i = 0; i < parity_cases.length(); i = i + 1 {
    let (a, b) = parity_cases[i]
    let (dist_ref, sim_ref) = parity_postfix[i]
    assert_close(
      postfix_distance(a, b).to_double(),
      dist_ref,
      "后缀距离 第 \{i} 组",
    )
    assert_close(
      postfix_normalized_similarity(a, b),
      sim_ref,
      "后缀归一化相似度 第 \{i} 组",
    )
  }
}

///|
test "Prefix/Postfix：边界与对称性" {
  // 双空：距离 0、相似度 1（normalize_distance 对 max_length == 0 的定义）
  @test.assert_eq(prefix_distance("", ""), 0)
  @test.assert_eq(postfix_distance("", ""), 0)
  @test.assert_eq(prefix_normalized_similarity("", ""), 1.0)
  @test.assert_eq(postfix_normalized_similarity("", ""), 1.0)
  // 单空：距离 = 另一侧长度，相似度 0
  @test.assert_eq(prefix_distance("", "abc"), 3)
  @test.assert_eq(postfix_normalized_similarity("abc", ""), 0.0)
  // 完全相同
  @test.assert_eq(prefix_distance("你好世界", "你好世界"), 0)
  @test.assert_eq(
    prefix_normalized_similarity("你好世界", "你好世界"),
    1.0,
  )
  // 对称
  let pairs : Array[(String, String)] = [
    ("kitten", "sitting"),
    ("moonshot", "moon"),
    ("你好", "你好吗"),
    ("abc", "xyz"),
  ]
  for i = 0; i < pairs.length(); i = i + 1 {
    let (a, b) = pairs[i]
    @test.assert_eq(prefix_distance(a, b), prefix_distance(b, a))
    @test.assert_eq(postfix_distance(a, b), postfix_distance(b, a))
    assert_close(
      prefix_normalized_similarity(a, b),
      prefix_normalized_similarity(b, a),
      "前缀相似度对称 第 \{i} 组",
    )
  }
}

///|
test "Prefix/Postfix：只吃一端，前后缀不同则两个值必须分开" {
  let a = "abcxyz"
  let b = "abc123"
  // 公共前缀 "abc"（3），公共后缀 "z" 与 "3" 不同（0）
  @test.assert_eq(prefix_distance(a, b), 3)
  @test.assert_eq(postfix_distance(a, b), 6)
  assert_close(prefix_normalized_similarity(a, b), 0.5, "abcxyz/abc123 前缀")
  @test.assert_eq(postfix_normalized_similarity(a, b), 0.0)
  // 反过来看：后缀相同（"吗"）、前缀不同；max(len) = 4
  @test.assert_eq(prefix_distance("你好吗", "大家好吗"), 4)
  @test.assert_eq(postfix_distance("你好吗", "大家好吗"), 2)
}
