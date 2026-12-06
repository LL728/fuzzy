///|
/// 测试用的规范化：小写化并删掉常见标点与空白。
///
/// 本包不内置这种「默认 processor」（避免隐式行为），所以放在测试里由调用方显式传入。
fn test_normalize(text : String) -> String {
  let out = StringBuilder()
  for c in text.to_lower() {
    if c == ' ' || c == '_' || c == '-' || c == ',' || c == '.' {
      continue
    }
    out.write_char(c)
  }
  out.to_string()
}

///|
/// 恒等 processor：用来证明 `_with` 版本在 `processor` 为 `fn(s) { s }` 时不改变语义。
fn identity_processor(text : String) -> String {
  text
}

///|
test "processor：两侧都会被处理一次，未处理时分数严格更低" {
  let a = "Hello, World"
  let b = "hello world"
  @test.assert_eq(
    normalized_similarity(a, b, Metric::Indel) < 1.0,
    true,
    msg="原样比较应因大小写与标点而失分",
  )
  @test.assert_eq(
    normalized_similarity_with(a, b, Metric::Indel, test_normalize),
    1.0,
  )
  @test.assert_eq(
    normalized_similarity_with(b, a, Metric::Indel, test_normalize),
    1.0,
  )
}

///|
test "processor：_with 等价于手工先规范化再调原函数" {
  let pairs : Array[(String, String)] = [
    ("Hello, World", "hello world"),
    ("Fuzzy, WAS a Bear", "wuzzy fuzzy was a bear"),
    ("", "ABC"),
    ("a-b_c", "ABC"),
  ]
  for i = 0; i < pairs.length(); i = i + 1 {
    let (a, b) = pairs[i]
    let pa = test_normalize(a)
    let pb = test_normalize(b)
    assert_close(
      partial_ratio_with(a, b, test_normalize),
      partial_ratio(pa, pb),
      "partial 第 \{i} 组",
    )
    assert_close(
      token_sort_ratio_with(a, b, test_normalize),
      token_sort_ratio(pa, pb),
      "token_sort 第 \{i} 组",
    )
    assert_close(
      token_set_ratio_with(a, b, test_normalize),
      token_set_ratio(pa, pb),
      "token_set 第 \{i} 组",
    )
    assert_close(
      token_ratio_with(a, b, test_normalize),
      token_ratio(pa, pb),
      "token_ratio 第 \{i} 组",
    )
    assert_close(
      normalized_similarity_with(
        a,
        b,
        Metric::DamerauLevenshtein,
        test_normalize,
      ),
      normalized_similarity(pa, pb, Metric::DamerauLevenshtein),
      "damerau 第 \{i} 组",
    )
  }
}

///|
test "processor：恒等函数时与原函数逐值一致" {
  let pairs : Array[(String, String)] = [
    ("kitten", "sitting"),
    ("fuzzy was a bear", "wuzzy fuzzy was a bear"),
    ("你好", "你好世界"),
  ]
  for i = 0; i < pairs.length(); i = i + 1 {
    let (a, b) = pairs[i]
    assert_close(
      token_ratio_with(a, b, identity_processor),
      token_ratio(a, b),
      "identity 第 \{i} 组",
    )
    assert_close(
      partial_ratio_with(a, b, identity_processor),
      partial_ratio(a, b),
      "identity partial 第 \{i} 组",
    )
  }
}

///|
test "processor：extract_one_with / extract_all_with 会处理 query 与候选 key" {
  let choices : Array[String] = ["Alpha", "BETA", "gamma"]
  // 不做处理时：`extract_one` 的 cutoff 是 0.0，所以总会返回最佳候选，
  // 但 "beta" 与 "BETA" 差在大小写，拿不到满分
  match extract_one(choices, "beta", Metric::Indel, fn(c) { c }) {
    Some((_, score)) =>
      @test.assert_eq(score < 1.0, true, msg="未处理时不应满分")
    None => abort("候选非空时 extract_one 不应返回 None")
  }
  // 处理后精确命中
  let hit = extract_one_with(
    choices,
    "beta",
    Metric::Indel,
    fn(c) { c },
    test_normalize,
  )
  match hit {
    Some((value, score)) => {
      @test.assert_eq(value, "BETA")
      @test.assert_eq(score, 1.0)
    }
    None => abort("processor 后应命中 BETA")
  }
  // cutoff = 1.0 时只剩完全一致的候选
  let all = extract_all_with(
    choices,
    "ALPHA",
    1.0,
    Metric::Indel,
    fn(c) { c },
    test_normalize,
  )
  @test.assert_eq(all.length(), 1)
  @test.assert_eq(all[0].0, "Alpha")
}

///|
test "processor：top_k_with 的排序与 cutoff 语义与 top_k 一致" {
  let choices : Array[String] = ["aXbXc", "abc", "ab", "xyz"]
  let plain = top_k(choices, "abc", 2, 0.0, Metric::Indel, fn(c) { c })
  let with_ = top_k_with(
    choices,
    "A.B.C",
    2,
    0.0,
    Metric::Indel,
    fn(c) { c },
    test_normalize,
  )
  // "A.B.C" 规范化后是 "abc"，与候选 "abc" 完全一致
  @test.assert_eq(with_[0].0, "abc")
  @test.assert_eq(with_[0].1, 1.0)
  @test.assert_eq(with_.length(), plain.length())
}
