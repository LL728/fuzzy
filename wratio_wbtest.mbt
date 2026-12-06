///|
/// 长度比 `max(len)/min(len)`；任一侧为空时返回 `0.0`（不参与判断）。
fn len_ratio_of(a : String, b : String) -> Double {
  let la = code_point_len(a)
  let lb = code_point_len(b)
  if la == 0 || lb == 0 {
    return 0.0
  }
  if la > lb {
    la.to_double() / lb.to_double()
  } else {
    lb.to_double() / la.to_double()
  }
}

///|
test "wratio：len_ratio < 1.5 的分支与 RapidFuzz 逐值一致" {
  let mut checked = 0
  for i = 0; i < fuzz_cases.length(); i = i + 1 {
    let (a, b) = fuzz_cases[i]
    let lr = len_ratio_of(a, b)
    if lr > 0.0 && lr < 1.5 {
      assert_close(
        wratio(a, b),
        fuzz_wratio_ref[i],
        "WRatio 短比 第 \{i} 组",
      )
      checked = checked + 1
    }
  }
  // 夹具里必须真的覆盖到这个分支，否则这条用例形同虚设
  @test.assert_eq(checked > 0, true, msg="夹具未覆盖 len_ratio < 1.5")
}

///|
test "wratio：所有用例都不高于 RapidFuzz（partial 分支给出的是下界）" {
  for i = 0; i < fuzz_cases.length(); i = i + 1 {
    let (a, b) = fuzz_cases[i]
    @test.assert_eq(
      wratio(a, b) <= fuzz_wratio_ref[i] + 0.000000001,
      true,
      msg="WRatio 上界 第 \{i} 组",
    )
  }
}

///|
test "qratio：与 RapidFuzz 逐值一致" {
  for i = 0; i < fuzz_cases.length(); i = i + 1 {
    let (a, b) = fuzz_cases[i]
    assert_close(qratio(a, b), fuzz_qratio_ref[i], "QRatio 第 \{i} 组")
  }
}

///|
test "qratio：双空为 0，与 ratio 的双空 1.0 不同" {
  @test.assert_eq(qratio("", ""), 0.0)
  @test.assert_eq(qratio("", "abc"), 0.0)
  @test.assert_eq(qratio("abc", ""), 0.0)
  // QRatio 在非空输入上就是 Indel 归一化相似度
  @test.assert_eq(
    qratio("kitten", "sitting"),
    Metric::Indel.normalized_similarity("kitten", "sitting"),
  )
}

///|
test "wratio：双空与单空都为 0（与 qratio 一致，与 partial_ratio 不同）" {
  @test.assert_eq(wratio("", ""), 0.0)
  @test.assert_eq(wratio("", "abc"), 0.0)
  @test.assert_eq(wratio("abc", ""), 0.0)
  @test.assert_eq(wratio("abc", "abc"), 1.0)
}

///|
test "wratio：PARTIAL_SCALE 的两个档位（0.9 / 0.6）确实按长度比切换" {
  // 长度比 4.3（<= 8）→ 0.9：partial 满分时整体是 0.9
  let mid = "abc" + "x".repeat(10)
  @test.assert_eq(len_ratio_of("abc", mid) <= 8.0, true)
  assert_close(wratio("abc", mid), 0.9, "中长串 0.9 档")
  // 长度比 14.3（> 8）→ 0.6：同一结构掉到 0.6
  let far = "abc" + "x".repeat(40)
  @test.assert_eq(len_ratio_of("abc", far) > 8.0, true)
  assert_close(wratio("abc", far), 0.6, "超长串 0.6 档")
}

///|
test "wratio：词序颠倒的短串由 token_ratio 抬分，不受 0.95 影响以外还有整串兜底" {
  let a = "b a"
  let b = "a b"
  // 长度比 1.0 < 1.5：max(ratio, token_ratio * 0.95)，token_ratio 为 1.0
  assert_close(wratio(a, b), 0.95, "词序颠倒")
  @test.assert_eq(len_ratio_of(a, b) < 1.5, true)
}
