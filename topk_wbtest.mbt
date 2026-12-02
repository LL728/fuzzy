///|
/// 只用于对拍：把全部候选打分、全排序后取前 k（O(n log n)，与 `top_k` 的堆实现无关）。
/// `None` 与低于 cutoff 的候选同样跳过；同分时按原始下标升序。
fn[A] brute_force_top_k(
  choices : Array[A],
  query : String,
  k : Int32,
  score_cutoff : Double,
  metric : Metric,
  key : (A) -> String,
) -> Array[(A, Double)] {
  let rows : Array[(A, Double, Int32)] = []
  for i = 0; i < choices.length(); i = i + 1 {
    match metric.normalized_similarity_opt(key(choices[i]), query) {
      None => ()
      Some(score) =>
        if score >= score_cutoff {
          rows.push((choices[i], score, i))
        }
    }
  }
  rows.sort_by(fn(a, b) {
    if a.1 > b.1 {
      -1
    } else if a.1 < b.1 {
      1
    } else if a.2 < b.2 {
      -1
    } else if a.2 > b.2 {
      1
    } else {
      0
    }
  })
  let limit = if k <= 0 { 0 } else { min_int(k, rows.length()) }
  let result : Array[(A, Double)] = []
  for i = 0; i < limit; i = i + 1 {
    result.push((rows[i].0, rows[i].1))
  }
  result
}

///|
/// 断言 `top_k` 的结果与暴力全排序逐项一致（分数容差 1e-9）。
///
/// 这里刻意不用 `@test.assert_eq`：它会 raise，而且泛型 `A` 需要 `Debug` 实例；
/// 用 `abort` + `Eq` 约束即可，报错信息里只带下标与标签。
fn[A : Eq] assert_matches_brute_force(
  choices : Array[A],
  query : String,
  k : Int32,
  score_cutoff : Double,
  metric : Metric,
  key : (A) -> String,
  label : String,
) -> Unit {
  let actual = top_k(choices, query, k, score_cutoff, metric, key)
  let expected = brute_force_top_k(choices, query, k, score_cutoff, metric, key)
  if actual.length() != expected.length() {
    abort(
      "fuzzy: \{label}: 结果条数不一致（top_k=\{actual.length()}，全排序=\{expected.length()}）",
    )
  }
  for i = 0; i < expected.length(); i = i + 1 {
    if actual[i].0 != expected[i].0 {
      abort(
        "fuzzy: \{label}: 第 \{i} 条候选不一致（顺序应为分数降序、同分下标升序）",
      )
    }
    assert_close(actual[i].1, expected[i].1, "\{label}: 第 \{i} 条分数")
  }
}

///|
test "完成标准 1：k = 0 返回空数组" {
  let choices : Array[String] = ["abc", "abd", "xyz"]
  let result = top_k(choices, "abc", 0, 0.0, Metric::Levenshtein, fn(s) { s })
  @test.assert_eq(result.length(), 0)
}

///|
test "完成标准 2：k 大于候选数时返回全部" {
  let choices : Array[String] = ["abc", "abd", "xyz"]
  let result = top_k(choices, "abc", 10, 0.0, Metric::Levenshtein, fn(s) { s })
  @test.assert_eq(result.length(), 3)
}

///|
test "完成标准 3：cutoff = 1.0 只返回完全匹配" {
  let choices : Array[String] = ["abc", "abd", "abc", "xyz", "ABC"]
  let result = top_k(choices, "abc", 10, 1.0, Metric::Levenshtein, fn(s) { s })
  @test.assert_eq(result.length(), 2)
  for i = 0; i < result.length(); i = i + 1 {
    @test.assert_eq(result[i].0, "abc")
    @test.assert_eq(result[i].1, 1.0)
  }
}

///|
test "完成标准 4：cutoff = 0.0 返回 min(k, len)" {
  let choices : Array[String] = ["abc", "abd", "xyz", "ab", "abcd"]
  let result = top_k(choices, "abc", 3, 0.0, Metric::Levenshtein, fn(s) { s })
  @test.assert_eq(result.length(), 3)
  let result_all = top_k(choices, "abc", 10, 0.0, Metric::Levenshtein, fn(s) {
    s
  })
  @test.assert_eq(result_all.length(), 5)
}

///|
test "完成标准 5：结果按分数降序" {
  let choices : Array[String] = [
    "mars", "mood", "moonshot", "moon", "month", "spoon", "m", "monsoon",
  ]
  let result = top_k(choices, "moon", 6, 0.0, Metric::Levenshtein, fn(s) { s })
  for i = 0; i + 1 < result.length(); i = i + 1 {
    @test.assert_eq(
      result[i].1 >= result[i + 1].1,
      true,
      msg="第 \{i} 条 \{result[i].1} 应不小于第 \{i + 1} 条 \{result[i + 1].1}",
    )
  }
}

///|
test "完成标准 6：与全排序后取前 k 一致（多 metric × 多 k × 多 cutoff）" {
  let words : Array[String] = [
    "moon", "moonshot", "month", "money", "mood", "noon", "boon", "spoon", "mars",
    "monsoon", "mo", "m", "", "MOON", "moons", "moonlight",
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
  let ks : Array[Int32] = [1, 3, 5, 100]
  let cutoffs : Array[Double] = [0.0, 0.5, 1.0]
  for m = 0; m < metrics.length(); m = m + 1 {
    for ki = 0; ki < ks.length(); ki = ki + 1 {
      for ci = 0; ci < cutoffs.length(); ci = ci + 1 {
        assert_matches_brute_force(
          words,
          "moon",
          ks[ki],
          cutoffs[ci],
          metrics[m],
          fn(s) { s },
          "\{metrics[m].name()} k=\{ks[ki]} cutoff=\{cutoffs[ci]}",
        )
      }
    }
  }
}

///|
test "完成标准 7：分数相同时按下标升序" {
  // 下面四个候选与 "ab" 的 Levenshtein 距离都是 1，归一化分数都是 0.5
  // （"ca" 需要两步编辑，故意不用它）。
  let choices : Array[String] = ["ac", "aa", "cb", "ag"]
  let result = top_k(choices, "ab", 2, 0.0, Metric::Levenshtein, fn(s) { s })
  @test.assert_eq(result.length(), 2)
  @test.assert_eq(result[0].0, "ac")
  @test.assert_eq(result[1].0, "aa")
  @test.assert_eq(result[0].1, 0.5)
  @test.assert_eq(result[1].1, 0.5)
  // 同分且被截断的候选确实落在后面：全取时顺序即原始下标顺序。
  let all = top_k(choices, "ab", 4, 0.0, Metric::Levenshtein, fn(s) { s })
  @test.assert_eq(all[0].0, "ac")
  @test.assert_eq(all[1].0, "aa")
  @test.assert_eq(all[2].0, "cb")
  @test.assert_eq(all[3].0, "ag")
}

///|
test "额外边界：空候选集返回空数组" {
  let empty : Array[String] = []
  let result = top_k(empty, "abc", 5, 0.0, Metric::Levenshtein, fn(s) { s })
  @test.assert_eq(result.length(), 0)
}

///|
test "额外边界：k = 1 只返回最优的一个" {
  let choices : Array[String] = ["moon", "moonshot", "month"]
  let result = top_k(choices, "moon", 1, 0.0, Metric::Levenshtein, fn(s) { s })
  @test.assert_eq(result.length(), 1)
  @test.assert_eq(result[0].0, "moon")
  @test.assert_eq(result[0].1, 1.0)
}

///|
test "额外边界：Hamming 长度不等的候选被跳过，不中止检索" {
  let choices : Array[String] = ["abc", "abcd", "ab", "ac", "ab"]
  let result = top_k(choices, "ab", 3, 0.0, Metric::Hamming, fn(s) { s })
  @test.assert_eq(result.length(), 3)
  @test.assert_eq(result[0].1, 1.0)
  @test.assert_eq(result[1].1, 1.0)
  @test.assert_eq(result[2].0, "ac")
  @test.assert_eq(result[2].1, 0.5)
  // 与暴力法（同样跳过 None）交叉验证。
  assert_matches_brute_force(
    choices,
    "ab",
    3,
    0.0,
    Metric::Hamming,
    fn(s) { s },
    "Hamming 跳过不等长",
  )
}

///|
test "cutoff 语义：分数等于 cutoff 时保留" {
  // "ab" vs "ac" = 0.5，恰好等于 cutoff。
  let choices : Array[String] = ["ac", "xyz"]
  let kept = top_k(choices, "ab", 2, 0.5, Metric::Levenshtein, fn(s) { s })
  @test.assert_eq(kept.length(), 1)
  @test.assert_eq(kept[0].0, "ac")
  // cutoff 抬到 0.51 就丢弃。
  let dropped = top_k(choices, "ab", 2, 0.51, Metric::Levenshtein, fn(s) { s })
  @test.assert_eq(dropped.length(), 0)
}

///|
test "key 决定参与比较的文本，候选本身可以是任意类型" {
  let choices : Array[(String, Int32)] = [
    ("moon", 1),
    ("moonshot", 2),
    ("month", 3),
    ("mars", 4),
  ]
  let result = top_k(choices, "moon", 2, 0.0, Metric::Levenshtein, fn(item) {
    item.0
  })
  @test.assert_eq(result.length(), 2)
  @test.assert_eq(result[0].0.1, 1)
  @test.assert_eq(result[1].0.1, 2)
}

///|
test "全量候选的打分会被复用：top_k 结果与 normalized_similarity 自算一致" {
  let choices : Array[String] = ["moon", "moonshot", "month", "m", "noon"]
  let result = top_k(choices, "moon", 5, 0.0, Metric::JaroWinkler, fn(s) { s })
  for i = 0; i < result.length(); i = i + 1 {
    let expected = Metric::JaroWinkler.normalized_similarity(
      result[i].0,
      "moon",
    )
    assert_close(result[i].1, expected, "JaroWinkler \{result[i].0}")
  }
}
