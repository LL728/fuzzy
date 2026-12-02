///|
/// 命令行模糊检索示例：从候选里挑出与 query 最像的 k 条。
///
/// 用法：
/// - `moon run examples/cli --target js -- aple`
/// - `moon run examples/cli --target js -- aple 5 Levenshtein`
///
/// 参数：`query [k] [metric]`；`k` 默认 3，`metric` 默认 Levenshtein，
/// 可选 Levenshtein / DamerauLevenshtein / OSA / Hamming / Jaro / JaroWinkler / LCSseq / Indel。
fn main {
  let args = @env.args()
  if args.length() < 2 {
    println("用法：moon run examples/cli -- <query> [k] [metric]")
    return
  }
  let query = args[1]
  let k = parse_k(args)
  let metric = parse_metric(args)
  let hits = @fuzzy.top_k(candidates(), query, k, 0.0, metric, fn(s) { s })
  println("query = \{query}，metric = \{metric.name()}，k = \{k}")
  if hits.length() == 0 {
    println("没有候选")
    return
  }
  for i = 0; i < hits.length(); i = i + 1 {
    let (word, score) = hits[i]
    println("  \{i + 1}. \{word}  \{score}")
  }
}

///|
/// 第 2 个参数是 k；缺省、不是纯数字或为 0 时退回 3。
///
/// 这里手写解析，是因为 MoonBit 的 `String` 没有 `to_int`，示例也不想为此多引一个依赖。
fn parse_k(args : Array[String]) -> Int32 {
  if args.length() <= 2 {
    return 3
  }
  let chars = args[2].to_array()
  if chars.length() == 0 || chars.length() > 9 {
    return 3
  }
  let mut value = 0
  for i = 0; i < chars.length(); i = i + 1 {
    let c = chars[i]
    if c < '0' || c > '9' {
      return 3
    }
    value = value * 10 + (c.to_int() - '0'.to_int())
  }
  if value > 0 {
    value
  } else {
    3
  }
}

///|
/// 第 3 个参数是算法名；缺省或不认识时退回 Levenshtein。
fn parse_metric(args : Array[String]) -> @fuzzy.Metric {
  if args.length() <= 3 {
    return @fuzzy.Metric::Levenshtein
  }
  match args[3] {
    "Levenshtein" => @fuzzy.Metric::Levenshtein
    "DamerauLevenshtein" => @fuzzy.Metric::DamerauLevenshtein
    "OSA" => @fuzzy.Metric::OSA
    "Hamming" => @fuzzy.Metric::Hamming
    "Jaro" => @fuzzy.Metric::Jaro
    "JaroWinkler" => @fuzzy.Metric::JaroWinkler
    "LCSseq" => @fuzzy.Metric::LCSseq
    "Indel" => @fuzzy.Metric::Indel
    _ => @fuzzy.Metric::Levenshtein
  }
}

///|
/// 内置候选（示例用，真实项目可以换成读文件）。
fn candidates() -> Array[String] {
  [
    "apple", "apple pie", "maple", "pineapple", "banana", "grape", "grapefruit",
    "watermelon", "strawberry", "blueberry", "raspberry", "moon", "moon shooter",
    "moonbit", "fuzzy", "fuzzy match", "search", "index", "heap", "token",
  ]
}
