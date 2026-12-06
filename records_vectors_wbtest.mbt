// 自动生成，勿手改。生成命令：python tools/rapidfuzz_reference.py
// 参考实现：RapidFuzz 3.14.7；容差 1e-9。

///|
/// `match_records` 对拍用例：(name_a, city_a, name_b, city_b)。
let records_cases : Array[(String, String, String, String)] = [
  ("abc", "xyz", "abc", "xyz"),
  ("abc", "xyz", "abd", "xyz"),
  ("abc", "xyz", "abc", "xyw"),
  ("kitten", "beijing", "sitting", "beijing"),
  ("fuzzy was a bear", "nanning", "bear was fuzzy", "nanjing"),
  ("你好世界", "南宁", "你好", "南宁"),
  ("", "xyz", "abc", "xyz"),
  ("abc", "", "abc", "xyz"),
  ("", "", "abc", "xyz"),
  ("a", "b", "c", "d"),
  ("alice", "new york", "alise", "new york city"),
  ("bob", "paris", "robert", "paris"),
]

///|
/// 权重 [3.0, 1.0] 下按字段加权求和的参考值（`fuzz.ratio` 分字段后加权）。
let records_ref_w31 : Array[Double] = [
  1.0, 0.75, 0.9166666666666667, 0.7115384615384615, 0.4642857142857143, 0.75, 0.25,
  0.75, 0.0, 0.0, 0.7904761904761904, 0.5833333333333333,
]

///|
/// 权重 [1.0, 1.0] 下按字段加权求和的参考值（`fuzz.ratio` 分字段后加权）。
let records_ref_w11 : Array[Double] = [
  1.0, 0.8333333333333334, 0.8333333333333334, 0.8076923076923077, 0.5952380952380953,
  0.8333333333333334, 0.5, 0.5, 0.0, 0.0, 0.780952380952381, 0.7222222222222222,
]
