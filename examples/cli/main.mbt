///|
/// 命令行模糊检索示例：从候选里挑出与 query 最像的 k 条。
///
/// 参数：`query [k] [metric]`；`k` 默认 3，`metric` 默认 Levenshtein。
///
/// 退出码：`--help` / `-h` 与参数不足都是 `0`；`metric` 传了不认识的名字是 `1`
/// （此时在 stderr 列出可选值）；检索本身正常结束是 `0`。
fn main {
  let args = @env.args()
  // 帮助优先：`--help` / `-h` 不能被当成查询词
  if args.length() >= 2 && (args[1] == "--help" || args[1] == "-h") {
    print_usage()
    return
  }
  if args.length() < 2 {
    print_usage()
    return
  }
  let query = args[1]
  let metric = match parse_metric(args) {
    Some(value) => value
    None => {
      eprintln("不认识的 metric：\{args[3]}")
      eprintln("可选值：\{metric_names().join(" / ")}")
      @env.exit(1)
    }
  }
  let k = parse_k(args)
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
/// 打印用法。第一行保持示例原有的写法，后面补上参数说明与可选 metric 列表。
fn print_usage() -> Unit {
  println("用法：moon run examples/cli -- <query> [k] [metric]")
  println("")
  println("示例：")
  println("  moon run examples/cli --target wasm-gc -- aple")
  println("  moon run examples/cli --target wasm-gc -- aple 5 Levenshtein")
  println("")
  println("参数：")
  println("  query    必填，参与比较的查询词")
  println("  k        可选，默认 3（正整数）")
  println(
    "  metric   可选，默认 Levenshtein；可选：\{metric_names().join(" / ")}",
  )
  println("")
  println(
    "注：需要命令行参数时用 --target wasm-gc；js 后端在 moon run 下只拿得到脚本路径。",
  )
}

///|
/// 支持的 metric 名字，供 `parse_metric` 与用法说明共用。
fn metric_names() -> Array[String] {
  [
    "Levenshtein", "DamerauLevenshtein", "OSA", "Hamming", "Jaro", "JaroWinkler",
    "LCSseq", "Indel",
  ]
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
/// 第 3 个参数是算法名；缺省时用 Levenshtein，**传了不认识的名字返回 `None`**，
/// 交给调用方以退出码 1 报错——不再静默退回 Levenshtein。
fn parse_metric(args : Array[String]) -> @fuzzy.Metric? {
  if args.length() <= 3 {
    return Some(@fuzzy.Metric::Levenshtein)
  }
  match args[3] {
    "Levenshtein" => Some(@fuzzy.Metric::Levenshtein)
    "DamerauLevenshtein" => Some(@fuzzy.Metric::DamerauLevenshtein)
    "OSA" => Some(@fuzzy.Metric::OSA)
    "Hamming" => Some(@fuzzy.Metric::Hamming)
    "Jaro" => Some(@fuzzy.Metric::Jaro)
    "JaroWinkler" => Some(@fuzzy.Metric::JaroWinkler)
    "LCSseq" => Some(@fuzzy.Metric::LCSseq)
    "Indel" => Some(@fuzzy.Metric::Indel)
    _ => None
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
