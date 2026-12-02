///|
/// 两个整数的较小值。
fn min_int(a : Int32, b : Int32) -> Int32 {
  if a < b {
    a
  } else {
    b
  }
}

///|
/// 三个整数的较小值。
fn min3(a : Int32, b : Int32, c : Int32) -> Int32 {
  let m = min_int(a, b)
  min_int(m, c)
}

///|
/// 两个整数的较大值。
fn max_int(a : Int32, b : Int32) -> Int32 {
  if a > b {
    a
  } else {
    b
  }
}
