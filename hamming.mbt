///|
/// Hamming 距离：两串逐位比较，统计不同位置的个数。
///
/// Hamming 距离只在等长时有定义，因此这里返回 `Option[Int]`：
/// - 码点长度相等 -> `Some(不同位置数)`
/// - 码点长度不等 -> `None`
///
/// 本包**不**采用 RapidFuzz `Hamming` 的 `pad` 语义（补长到等长再比较）：
/// 补位会把「长度不同」这件事实折算成一个数值，调用方无法区分。需要回退行为时，
/// 由调用方显式决定（例如直接改用 Levenshtein）。这条约定有专门测试。
pub fn hamming_distance(a : String, b : String) -> Int32? {
  let x = a.to_array()
  let y = b.to_array()
  if x.length() != y.length() {
    return None
  }
  let mut different = 0
  for i = 0; i < x.length(); i = i + 1 {
    if x[i] != y[i] {
      different = different + 1
    }
  }
  Some(different)
}
