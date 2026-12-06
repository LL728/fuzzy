///|
/// 成对打分矩阵：`cdist[i][j]` 是 `queries[i]` 与 `choices[j]` 的归一化相似度。
///
/// - 元素口径就是 `metric.normalized_similarity`，不做任何额外变换
/// - `score_cutoff` 为闭区间下界：`score >= score_cutoff` 保留原值，否则记 `0.0`
/// - `Metric::Hamming` 遇到长度不等的一对时该格记 `0.0`（无定义，不中止整个计算）
/// - 空 `queries` 返回空数组；空 `choices` 返回「每个查询一个空行」
///
/// 与 `RapidFuzz process.cdist` 的差别：对方默认 scorer 是 `fuzz.ratio`（0..100），
/// 且返回 numpy 矩阵；本函数走 `Metric` 分派、返回 `Array[Array[Double]]`（0..1）。
/// 用 `Metric::Indel` 时与 `cdist(..., scorer=fuzz.ratio)/100` 逐格一致（见对拍用例）。
pub fn cdist(
  queries : Array[String],
  choices : Array[String],
  metric : Metric,
  score_cutoff : Double,
) -> Array[Array[Double]] {
  let rows : Array[Array[Double]] = Array(capacity=queries.length())
  for i = 0; i < queries.length(); i = i + 1 {
    let row : Array[Double] = Array(capacity=choices.length())
    for j = 0; j < choices.length(); j = j + 1 {
      row.push(cell_score(queries[i], choices[j], metric, score_cutoff))
    }
    rows.push(row)
  }
  rows
}

///|
/// 逐位成对打分：`pdist[i]` 是 `queries[i]` 与 `choices[i]` 的归一化相似度。
///
/// 单格口径与 [`cdist`] 完全相同（含 `score_cutoff` 与 Hamming 的处理）。
/// 两个数组长度不等时只算前 `min(len)` 对，不补位、不报错。
///
/// 与 `RapidFuzz process.cpdist` 的差别：对方是「把上三角压平成一维」的 condensed
/// 距离向量（`n*(n-1)/2` 个元素，两两组合），本函数按 spec 的「同下标逐位比较」
/// 语义实现，两者不可互换。
pub fn pdist(
  queries : Array[String],
  choices : Array[String],
  metric : Metric,
  score_cutoff : Double,
) -> Array[Double] {
  let n = min_int(queries.length(), choices.length())
  let out : Array[Double] = Array(capacity=n)
  for i = 0; i < n; i = i + 1 {
    out.push(cell_score(queries[i], choices[i], metric, score_cutoff))
  }
  out
}

///|
/// 内部工具：算一格，`Option` 为 `None`（Hamming 不等长）时记 `0.0`，
/// 低于 `score_cutoff` 也记 `0.0`。
fn cell_score(
  a : String,
  b : String,
  metric : Metric,
  score_cutoff : Double,
) -> Double {
  let score = match metric.normalized_similarity_opt(a, b) {
    Some(value) => value
    None => 0.0
  }
  if score >= score_cutoff {
    score
  } else {
    0.0
  }
}
