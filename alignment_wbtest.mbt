///|
/// 取两个串里较长的那一侧，用来把对齐区间还原成子串。
fn longer_of(a : String, b : String) -> String {
  if code_point_len(a) <= code_point_len(b) {
    b
  } else {
    a
  }
}

///|
/// 较短的一侧（两侧等长时取 `a`，与 `partial_ratio_alignment` 的约定一致）。
fn shorter_of(a : String, b : String) -> String {
  if code_point_len(a) <= code_point_len(b) {
    a
  } else {
    b
  }
}

///|
test "partial_ratio_alignment：分数与 partial_ratio 恒等，且不高于 RapidFuzz" {
  for i = 0; i < fuzz_cases.length(); i = i + 1 {
    let (a, b) = fuzz_cases[i]
    let expected = partial_ratio(a, b)
    match partial_ratio_alignment(a, b) {
      Some((_, _, score)) => {
        assert_close(
          score,
          expected,
          "分数应与 partial_ratio 相同 第 \{i} 组",
        )
        // 本包的对齐模型比 RapidFuzz 窄，因此只能是下界
        @test.assert_eq(
          score <= fuzz_partial_alignment_rapidfuzz[i] + 0.000000001,
          true,
          msg="不应高于 RapidFuzz 第 \{i} 组",
        )
      }
      None =>
        // 只有「任一侧为空」才允许返回 None
        @test.assert_eq(
          code_point_len(a) == 0 || code_point_len(b) == 0,
          true,
          msg="非空却返回 None 第 \{i} 组",
        )
    }
  }
}

///|
test "partial_ratio_alignment：区间落在长串上，窗口重算等于返回的分数" {
  for i = 0; i < fuzz_cases.length(); i = i + 1 {
    let (a, b) = fuzz_cases[i]
    match partial_ratio_alignment(a, b) {
      Some((start, end, score)) => {
        let long = longer_of(a, b)
        let long_len = code_point_len(long)
        @test.assert_eq(start >= 0, true, msg="start 非负 第 \{i} 组")
        @test.assert_eq(start < end, true, msg="区间非空 第 \{i} 组")
        @test.assert_eq(end <= long_len, true, msg="end 不越界 第 \{i} 组")
        let window = String::from_array(long.to_array()[start:end])
        assert_close(
          Metric::Indel.normalized_similarity(shorter_of(a, b), window),
          score,
          "窗口重算 第 \{i} 组",
        )
      }
      None => ()
    }
  }
}

///|
test "partial_ratio_alignment：与参数的先后无关（分数对称、区间指向长串）" {
  let pairs : Array[(String, String)] = [
    ("abc", "xxabcxx"),
    ("kitten", "sitting"),
    ("你好", "你好世界"),
    ("moonshot", "moon"),
  ]
  for i = 0; i < pairs.length(); i = i + 1 {
    let (a, b) = pairs[i]
    let left = partial_ratio_alignment(a, b)
    let right = partial_ratio_alignment(b, a)
    match (left, right) {
      (Some((ls, le, lscore)), Some((rs, re, rscore))) => {
        assert_close(lscore, rscore, "对称 第 \{i} 组")
        // 两侧的区间都指向「较长的那一侧」，长串唯一时长串上的区间必须相同
        if code_point_len(a) != code_point_len(b) {
          @test.assert_eq(
            ls == rs && le == re,
            true,
            msg="区间一致 第 \{i} 组",
          )
        }
      }
      _ => abort("非空输入不应返回 None（第 \{i} 组）")
    }
  }
}

///|
test "partial_ratio_alignment：边界与并列时的确定性" {
  @test.assert_eq(partial_ratio_alignment("", "") is None, true)
  @test.assert_eq(partial_ratio_alignment("", "abc") is None, true)
  @test.assert_eq(partial_ratio_alignment("abc", "") is None, true)
  match partial_ratio_alignment("abc", "abc") {
    Some((start, end, score)) => {
      @test.assert_eq(start, 0)
      @test.assert_eq(end, 3)
      @test.assert_eq(score, 1.0)
    }
    None => abort("等长非空串不应返回 None")
  }
  // 三个候选窗口都是满分，取起点最小者
  match partial_ratio_alignment("a", "aaa") {
    Some((start, end, score)) => {
      @test.assert_eq(start, 0)
      @test.assert_eq(end, 1)
      @test.assert_eq(score, 1.0)
    }
    None => abort("不应返回 None")
  }
  // 短串贴在长串尾部：命中截断窗口，区间贴着右端
  match partial_ratio_alignment("abc", "xabc") {
    Some((start, end, score)) => {
      @test.assert_eq(start, 1)
      @test.assert_eq(end, 4)
      @test.assert_eq(score, 1.0)
    }
    None => abort("不应返回 None")
  }
}
