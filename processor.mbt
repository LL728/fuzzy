///|
/// 预处理钩子：在比较前对**两侧**文本统一做规范化（小写化、去标点、压缩空白等）。
///
/// 本包自己不做任何隐式规范化（见 README「边界与约定」），`processor` 是显式入口：
/// 传 `None` 即保持原有语义，传函数则两侧都被它处理一次后再比较。
///
/// 与 `RapidFuzz` 的 `processor=None` 参数语义一致（`fuzz_py.py` 各函数对两侧分别
/// 调用 `processor(...)`），但不提供默认的「小写 + 去非字母数字」实现，避免隐式行为。

///|
/// 两侧都过一遍 `processor` 后的归一化相似度；等价于先把两侧手工规范化再调
/// [`normalized_similarity`]。
pub fn normalized_similarity_with(
  a : String,
  b : String,
  metric : Metric,
  processor : (String) -> String,
) -> Double {
  normalized_similarity(processor(a), processor(b), metric)
}

///|
/// 两侧都过一遍 `processor` 后的部分匹配打分，口径同 [`partial_ratio`]。
pub fn partial_ratio_with(
  a : String,
  b : String,
  processor : (String) -> String,
) -> Double {
  partial_ratio(processor(a), processor(b))
}

///|
/// 两侧都过一遍 `processor` 后的词序无关相似度，口径同 [`token_sort_ratio`]。
pub fn token_sort_ratio_with(
  a : String,
  b : String,
  processor : (String) -> String,
) -> Double {
  token_sort_ratio(processor(a), processor(b))
}

///|
/// 两侧都过一遍 `processor` 后的词集合相似度，口径同 [`token_set_ratio`]。
pub fn token_set_ratio_with(
  a : String,
  b : String,
  processor : (String) -> String,
) -> Double {
  token_set_ratio(processor(a), processor(b))
}

///|
/// 两侧都过一遍 `processor` 后的词级组合分数，口径同 [`token_ratio`]。
pub fn token_ratio_with(
  a : String,
  b : String,
  processor : (String) -> String,
) -> Double {
  token_ratio(processor(a), processor(b))
}

///|
/// 两侧都过一遍 `processor` 后的加权组合分数，口径同 [`wratio`]。
pub fn wratio_with(
  a : String,
  b : String,
  processor : (String) -> String,
) -> Double {
  wratio(processor(a), processor(b))
}

///|
/// 两侧都过一遍 `processor` 后的快速组合分数，口径同 [`qratio`]。
pub fn qratio_with(
  a : String,
  b : String,
  processor : (String) -> String,
) -> Double {
  qratio(processor(a), processor(b))
}
