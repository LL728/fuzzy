// 自动生成，勿手改。生成命令：python tools/rapidfuzz_reference.py
// 参考实现：RapidFuzz 3.14.7；容差 1e-9。

///|
/// 加权 Levenshtein 的用例，与 `rapidfuzz_vectors_wbtest.mbt` 共用同一批字符串。
let weighted_cases : Array[(String, String)] = [
  ("", ""),
  ("", "abc"),
  ("abc", ""),
  ("abc", "abc"),
  ("abc", "xyz"),
  ("a", "b"),
  ("ab", "ba"),
  ("CA", "ABC"),
  ("kitten", "sitting"),
  ("saturday", "sunday"),
  ("moonshot", "moon"),
  ("MARTHA", "MARHTA"),
  ("DIXON", "DICKSONX"),
  ("abcdxyz", "abcd123"),
  ("abcdefgh", "abcdwxyz"),
  ("你好", "你好吗"),
  ("héllo", "hello"),
  ("cidi", ""),
  ("iafc", "cbibfef"),
  ("ieg", "bgijcgh"),
  ("hhd", "gfdb"),
  ("日本語", "日本語"),
  ("heehce", "hagdhecgi"),
  ("bbbifciibhjd", "dgfbcghcidg"),
  ("ggibbj", "eecdbgahh"),
  ("h", "fgc"),
  ("idaj", "ejfajj"),
  ("", "gggb"),
  ("fjigd", "hacafbdcjgi"),
]

///|
/// 权重三元组 `(insert, delete, replace)`，与 `weighted_ref` 的行一一对应。
let weighted_triples : Array[(Int32, Int32, Int32)] = [
  (1, 1, 1),
  (1, 1, 2),
  (2, 1, 1),
  (1, 2, 3),
  (3, 2, 1),
  (1, 1, 5),
]

///|
/// `rapidfuzz.distance.Levenshtein.distance(..., weights=(ins, del, sub))` 的参考值。
/// 外层下标对应 `weighted_triples`，内层对应 `weighted_cases`。
let weighted_ref : Array[Array[Int32]] = [
  [
    0, 3, 3, 0, 3, 1, 2, 3, 3, 3, 4, 2, 4, 3, 4, 1, 1, 4, 5, 5, 3, 0, 6, 11, 8, 3,
    4, 4, 9,
  ],
  [
    0, 3, 3, 0, 6, 2, 2, 3, 5, 4, 4, 2, 5, 6, 8, 1, 2, 4, 7, 6, 5, 0, 9, 15, 13,
    4, 6, 4, 10,
  ],
  [
    0, 6, 3, 0, 3, 1, 2, 4, 4, 3, 4, 2, 7, 3, 4, 2, 1, 4, 8, 9, 4, 0, 9, 11, 11,
    5, 6, 8, 15,
  ],
  [
    0, 3, 6, 0, 9, 3, 3, 4, 7, 7, 8, 3, 6, 9, 12, 1, 3, 8, 9, 7, 7, 0, 12, 23, 18,
    5, 8, 4, 12,
  ],
  [
    0, 9, 6, 0, 3, 1, 2, 5, 5, 5, 8, 2, 10, 3, 4, 3, 1, 8, 11, 13, 5, 0, 12, 12,
    14, 7, 8, 12, 21,
  ],
  [
    0, 3, 3, 0, 6, 2, 2, 3, 5, 4, 4, 2, 5, 6, 8, 1, 2, 4, 7, 6, 5, 0, 9, 15, 13,
    4, 6, 4, 10,
  ],
]
