///|
/// 浮点断言：绝对误差不超过 `1e-9`，失败时打出上下文与实际值。
///
/// 本包的对拍目标是 RapidFuzz，它返回 IEEE-754 双精度；两侧按同一公式计算，
/// 允许的最低差异来自求和顺序，取 `1e-9` 足够严。
fn assert_close(actual : Double, expected : Double, context : String) -> Unit {
  let diff = (actual - expected).abs()
  if diff > 0.000000001 {
    abort(
      "fuzzy: \{context}: expected \{expected}, got \{actual} (|diff| = \{diff})",
    )
  }
}
