///|
/// 等价于 `assert_close(distance, expected.0)` + `assert_close(similarity, expected.1)`。
fn assert_distance_and_similarity(
  metric : Metric,
  expected : (Double, Double),
  a : String,
  b : String,
  label : String,
) -> Unit {
  match (metric.distance_opt(a, b), metric.normalized_similarity_opt(a, b)) {
    (Some(distance), Some(similarity)) => {
      assert_close(distance, expected.0, label + " 距离")
      assert_close(similarity, expected.1, label + " 相似度")
    }
    (_, _) =>
      abort(
        "fuzzy: \{label}: 期望有定义，但 \{metric.name()} 返回了 None（长度 \{code_point_len(a)} vs \{code_point_len(b)}）",
      )
  }
}

///|
test "parity：7 个整数/浮点算法与 RapidFuzz 逐项一致" {
  for i = 0; i < parity_cases.length(); i = i + 1 {
    let (a, b) = parity_cases[i]
    let label = "case \{i}: \"\{a}\" vs \"\{b}\""
    assert_distance_and_similarity(
      Metric::Levenshtein,
      parity_levenshtein[i],
      a,
      b,
      label,
    )
    assert_distance_and_similarity(
      Metric::DamerauLevenshtein,
      parity_damerau[i],
      a,
      b,
      label,
    )
    assert_distance_and_similarity(Metric::OSA, parity_osa[i], a, b, label)
    assert_distance_and_similarity(Metric::Jaro, parity_jaro[i], a, b, label)
    assert_distance_and_similarity(
      Metric::JaroWinkler,
      parity_jaro_winkler[i],
      a,
      b,
      label,
    )
    assert_distance_and_similarity(
      Metric::LCSseq,
      parity_lcsseq[i],
      a,
      b,
      label,
    )
    assert_distance_and_similarity(Metric::Indel, parity_indel[i], a, b, label)
  }
}

///|
test "parity：Hamming 的等长/不等长与 RapidFuzz 一致" {
  for i = 0; i < parity_cases.length(); i = i + 1 {
    let (a, b) = parity_cases[i]
    let label = "case \{i}: \"\{a}\" vs \"\{b}\" (Hamming)"
    let expected = parity_hamming[i]
    match (expected.0, expected.1) {
      (Some(expected_distance), Some(expected_similarity)) => {
        assert_close(
          Metric::Hamming.distance(a, b),
          expected_distance,
          label + " 距离",
        )
        assert_close(
          Metric::Hamming.normalized_similarity(a, b),
          expected_similarity,
          label + " 相似度",
        )
      }
      (_, _) => {
        @test.assert_eq(
          Metric::Hamming.distance_opt(a, b) is None,
          true,
          msg="\{label}: 长度不等时应为 None",
        )
        @test.assert_eq(
          Metric::Hamming.normalized_similarity_opt(a, b) is None,
          true,
          msg="\{label}: 长度不等时应为 None",
        )
      }
    }
  }
}
