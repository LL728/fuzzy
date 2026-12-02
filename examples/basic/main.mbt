///|
/// 最小示例：在一小串候选里找最相似的一条，以及前 3 名。
///
/// 运行：
/// - `moon run examples/basic --target js`（或省略 `--target` 走 wasm-gc）
///
/// 预期输出（两个后端一致）：
/// 最像 aple 的候选是 apple，相似度 0.8
/// 前 3 名（cutoff 0.4）：
///   1. apple  0.8
///   2. maple  0.8
///   3. apple pie  0.4444444444444444
fn main {
  let candidates : Array[String] = [
    "apple", "apple pie", "maple", "pineapple", "banana", "grape",
  ]
  let query = "aple"
  // extract_one 只关心「最像的一条」，等价于 top_k(k=1, cutoff=0.0) 取首元素
  match
    @fuzzy.extract_one(candidates, query, @fuzzy.Metric::Levenshtein, fn(s) {
      s
    }) {
    Some((best, score)) =>
      println("最像 \{query} 的候选是 \{best}，相似度 \{score}")
    None => println("没有候选")
  }
  // top_k 需要前 k 名，并且可以按 score_cutoff 过滤掉明显不像的候选
  let top3 = @fuzzy.top_k(
    candidates,
    query,
    3,
    0.4,
    @fuzzy.Metric::Levenshtein,
    fn(s) { s },
  )
  println("前 3 名（cutoff 0.4）：")
  for i = 0; i < top3.length(); i = i + 1 {
    let (word, score) = top3[i]
    println("  \{i + 1}. \{word}  \{score}")
  }
}
