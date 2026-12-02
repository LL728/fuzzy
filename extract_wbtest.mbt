///|
test "extract_one：空候选集返回 None" {
  let empty : Array[String] = []
  let result = extract_one(empty, "abc", Metric::Levenshtein, fn(s) { s })
  @test.assert_eq(result is None, true)
}

///|
test "extract_all：空候选集返回空数组" {
  let empty : Array[String] = []
  let result = extract_all(empty, "abc", 0.0, Metric::Levenshtein, fn(s) { s })
  @test.assert_eq(result.length(), 0)
}

///|
test "extract_one：单元素" {
  let one : Array[String] = ["abc"]
  match extract_one(one, "abc", Metric::Levenshtein, fn(s) { s }) {
    None => abort("fuzzy: 单元素候选应当返回 Some")
    Some(pair) => {
      @test.assert_eq(pair.0, "abc")
      @test.assert_eq(pair.1, 1.0)
    }
  }
}

///|
test "extract_all：单元素在 cutoff 之下时返回空数组" {
  let one : Array[String] = ["xyz"]
  let kept = extract_all(one, "abc", 0.0, Metric::Levenshtein, fn(s) { s })
  @test.assert_eq(kept.length(), 1)
  let dropped = extract_all(one, "abc", 0.5, Metric::Levenshtein, fn(s) { s })
  @test.assert_eq(dropped.length(), 0)
}

///|
test "extract_one：cutoff 恒为 0.0，分数 0 的候选仍会被选中" {
  // "ab" 与 "ba" 的 Levenshtein 距离为 2，归一化分数 0.0，仍应返回 Some。
  let choices : Array[String] = ["ba"]
  match extract_one(choices, "ab", Metric::Levenshtein, fn(s) { s }) {
    None => abort("fuzzy: cutoff=0.0 时分数 0 的候选也应返回")
    Some(pair) => assert_close(pair.1, 0.0, "ab/ba")
  }
}

///|
test "extract_all：与 top_k 在同组输入上逐项一致" {
  let words : Array[String] = [
    "moon", "moonshot", "month", "money", "mood", "noon", "boon", "spoon", "mars",
    "monsoon", "mo", "m", "", "MOON",
  ]
  let metrics : Array[Metric] = [
    Metric::Levenshtein,
    Metric::DamerauLevenshtein,
    Metric::OSA,
    Metric::Jaro,
    Metric::JaroWinkler,
    Metric::LCSseq,
    Metric::Indel,
  ]
  let cutoffs : Array[Double] = [0.0, 0.3, 0.7, 1.0]
  for m = 0; m < metrics.length(); m = m + 1 {
    for ci = 0; ci < cutoffs.length(); ci = ci + 1 {
      let all = extract_all(words, "moon", cutoffs[ci], metrics[m], fn(s) { s })
      let full = top_k(words, "moon", words.length(), cutoffs[ci], metrics[m], fn(
        s,
      ) {
        s
      })
      @test.assert_eq(
        all.length(),
        full.length(),
        msg="\{metrics[m].name()} cutoff=\{cutoffs[ci]}：条数",
      )
      for i = 0; i < full.length(); i = i + 1 {
        @test.assert_eq(all[i].0, full[i].0)
        assert_close(all[i].1, full[i].1, "\{metrics[m].name()} 第 \{i} 条")
      }
    }
  }
}

///|
test "extract_one：与 top_k(k=1) 的首元素一致" {
  let words : Array[String] = ["moon", "mood", "month", "moonshot"]
  let top = top_k(words, "moon", 1, 0.0, Metric::Levenshtein, fn(s) { s })
  match extract_one(words, "moon", Metric::Levenshtein, fn(s) { s }) {
    None => abort("fuzzy: 非空候选集应返回 Some")
    Some(pair) => {
      @test.assert_eq(pair.0, top[0].0)
      assert_close(pair.1, top[0].1, "extract_one vs top_k")
    }
  }
}

///|
test "extract_one：同分时取原始下标最小的那个" {
  // "ab" 与 "ac"/"aa"/"cb"/"ag" 的距离都是 1，分数都是 0.5；应取下标 0 的 "ac"。
  let choices : Array[String] = ["ac", "aa", "cb", "ag"]
  match extract_one(choices, "ab", Metric::Levenshtein, fn(s) { s }) {
    None => abort("fuzzy: 同分候选应返回 Some")
    Some(pair) => {
      @test.assert_eq(pair.0, "ac")
      assert_close(pair.1, 0.5, "同分取最前")
    }
  }
}

///|
test "extract_one：Hamming 全部不等长时返回 None 而非中止" {
  let choices : Array[String] = ["abcd", "abcdef", "abcde"]
  let result = extract_one(choices, "ab", Metric::Hamming, fn(s) { s })
  @test.assert_eq(result is None, true)
}

///|
test "key 取字段：候选可以是任意类型" {
  let choices : Array[(String, Int32)] = [
    ("moon", 1),
    ("moonshot", 2),
    ("month", 3),
    ("mars", 4),
  ]
  match extract_one(choices, "moon", Metric::Levenshtein, fn(item) { item.0 }) {
    None => abort("fuzzy: 应返回 Some")
    Some(pair) => {
      @test.assert_eq(pair.0.0, "moon")
      @test.assert_eq(pair.0.1, 1)
      @test.assert_eq(pair.1, 1.0)
    }
  }
  let all = extract_all(choices, "moon", 0.5, Metric::Levenshtein, fn(item) {
    item.0
  })
  // "moon" 1.0 与 "moonshot" 0.5 通过 cutoff，"month" 0.4 与 "mars" 0.25 被过滤。
  @test.assert_eq(all.length(), 2)
  @test.assert_eq(all[0].0.1, 1)
  @test.assert_eq(all[1].0.1, 2)
}
