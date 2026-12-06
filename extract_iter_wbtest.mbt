///|
/// 数 `key` 被调用的次数，用来证明 `extract_iter` 确实是惰性的。
struct CallCounter {
  mut n : Int32
}

///|
test "extract_iter：逐项与 top_k 相同（不同 k / cutoff / metric）" {
  let choices : Array[String] = [
    "abc", "abd", "xyz", "ab", "abcdef", "", "你好世界", "你好",
  ]
  let queries : Array[String] = ["abc", "你好", ""]
  let metrics : Array[Metric] = [
    Metric::Levenshtein,
    Metric::DamerauLevenshtein,
    Metric::Indel,
    Metric::Jaro,
  ]
  for qi = 0; qi < queries.length(); qi = qi + 1 {
    for mi = 0; mi < metrics.length(); mi = mi + 1 {
      for k = 0; k <= 4; k = k + 1 {
        let expected = top_k(choices, queries[qi], k, 0.5, metrics[mi], fn(c) {
          c
        })
        let actual = extract_iter(choices, queries[qi], k, 0.5, metrics[mi], fn(
          c,
        ) {
          c
        }).to_array()
        @test.assert_eq(actual.length(), expected.length(), msg="长度")
        for i = 0; i < expected.length(); i = i + 1 {
          @test.assert_eq(actual[i].0, expected[i].0, msg="候选 第 \{i} 项")
          assert_close(actual[i].1, expected[i].1, "分数 第 \{i} 项")
        }
      }
    }
  }
}

///|
test "extract_iter：未消费前不扫描候选，首次 next 才调用 key" {
  let choices : Array[String] = ["abc", "abd", "xyz"]
  let counter = CallCounter::{ n: 0, }
  let it = extract_iter(choices, "abc", 2, 0.0, Metric::Indel, fn(c) {
    counter.n = counter.n + 1
    c
  })
  @test.assert_eq(counter.n, 0)
  let first = it.next()
  // 首条产出前必须扫完全部候选
  @test.assert_eq(counter.n, 3)
  @test.assert_eq(first is Some(_), true)
  // 之后不再重复扫描
  let second = it.next()
  @test.assert_eq(counter.n, 3)
  @test.assert_eq(second is Some(_), true)
  @test.assert_eq(counter.n, 3)
}

///|
test "extract_iter：k <= 0 时零产出，且一次也不调用 key" {
  let choices : Array[String] = ["abc", "abd"]
  let counter = CallCounter::{ n: 0, }
  let it = extract_iter(choices, "abc", 0, 0.0, Metric::Indel, fn(c) {
    counter.n = counter.n + 1
    c
  })
  @test.assert_eq(it.next() is None, true)
  @test.assert_eq(counter.n, 0)
  @test.assert_eq(
    extract_iter(choices, "abc", -3, 0.0, Metric::Indel, fn(c) { c }).count(),
    0,
  )
}

///|
test "extract_iter：空候选集产出 0 条" {
  let empty : Array[String] = []
  @test.assert_eq(
    extract_iter(empty, "abc", 3, 0.0, Metric::Indel, fn(c) { c }).count(),
    0,
  )
}

///|
test "extract_iter：Hamming 不等长候选被跳过，与 top_k 一致" {
  let choices : Array[String] = ["abc", "ab", "abcd"]
  let expected = top_k(choices, "abc", 3, 0.0, Metric::Hamming, fn(c) { c })
  let actual = extract_iter(choices, "abc", 3, 0.0, Metric::Hamming, fn(c) { c }).to_array()
  @test.assert_eq(actual.length(), expected.length())
  @test.assert_eq(actual[0].0, "abc")
  @test.assert_eq(actual[0].1, 1.0)
}

///|
test "extract_iter：size_hint 不超过 min(k, 候选数)" {
  let choices : Array[String] = ["a", "b", "c"]
  @test.assert_eq(
    extract_iter(choices, "a", 2, 0.0, Metric::Indel, fn(c) { c }).size_hint(),
    Some(2),
  )
  @test.assert_eq(
    extract_iter(choices, "a", 10, 0.0, Metric::Indel, fn(c) { c }).size_hint(),
    Some(3),
  )
  @test.assert_eq(
    extract_iter(choices, "a", 0, 0.0, Metric::Indel, fn(c) { c }).size_hint(),
    Some(0),
  )
}
