///|
/// 基准：10 万条候选下，`top_k` 暴力扫描 vs `Index::search` 索引检索。
///
/// 运行：`moon run bench --target wasm-gc`（js 后端也能跑，但 JIT 加热与计时精度不同，数字不可混用）
///
/// 两个场景分开量，因为索引的实际收益取决于候选与 query 的长度关系：
/// 1. 短候选（长度 8-22，名字类），query 也短——长度彼此接近，上界几乎剪不掉东西；
/// 2. 长候选（长度 40-70，标题类），query 很短——长度上界能把绝大多数候选直接排除。
/// 每项跑 3 轮取最小值，单位毫秒；索引建表单独计时。
fn main {
  let count = 100000
  println("候选条数：\{count}，metric = Levenshtein，k = 10")
  println("")
  run_scenario(
    "场景 1：短候选（名字类），query 与候选长度接近",
    short_candidates(count),
    "moon bit fuzzy",
  )
  println("")
  run_scenario(
    "场景 2：长候选（标题类），query 很短",
    long_candidates(count),
    "qgram",
  )
}

///|
/// 跑一个场景：暴力扫描、建表、索引检索各 3 轮，并校验两者结果逐项一致。
fn run_scenario(
  label : String,
  candidates : Array[String],
  query : String,
) -> Unit {
  let k = 10
  let metric = @fuzzy.Metric::Levenshtein
  println(label)
  println(
    "  query = \"\{query}\"（\{@fuzzy.code_point_len(query)} 个码点），候选平均长度 \{average_len(candidates)} 个码点",
  )
  let brute = repeat(3, fn() {
    @fuzzy.top_k(candidates, query, k, 0.0, metric, fn(s) { s })
  })
  let build = repeat(3, fn() { @fuzzy.Index::build(candidates, 3, fn(s) { s }) })
  let index = @fuzzy.Index::build(candidates, 3, fn(s) { s })
  let indexed = repeat(3, fn() { index.search(query, k, 0.0, metric) })
  let brute_ms = brute.0
  let build_ms = build.0
  let search_ms = indexed.0
  println("  top_k 暴力扫描      : \{fmt_ms(brute_ms)}")
  println("  索引建表            : \{fmt_ms(build_ms)}")
  println("  Index::search 检索  : \{fmt_ms(search_ms)}（不含建表）")
  println(
    "  建表 + 一次检索     : \{fmt_ms(build_ms + search_ms)}；相对暴力法 \{fmt_ratio((build_ms + search_ms) / brute_ms)}",
  )
  if search_ms > 0.0 {
    println("  单次检索加速        : \{fmt_ratio(brute_ms / search_ms)}")
  }
  // 索引只做候选裁剪，结果必须与暴力法逐项相同，否则基准没有意义
  println("  两者结果逐项一致    : \{same_hits(brute.1, indexed.1)}")
}

///|
/// 重复执行同一个动作，返回（最小耗时毫秒，最后一次结果）。
fn[A] repeat(times : Int32, action : () -> A) -> (Double, A) {
  let mut best = -1.0
  let mut last = action()
  for i = 0; i < times; i = i + 1 {
    let start = @bench_core.monotonic_clock_start()
    last = action()
    let elapsed_ms = @bench_core.monotonic_clock_end(start) / 1000.0
    if best < 0.0 || elapsed_ms < best {
      best = elapsed_ms
    }
  }
  (best, last)
}

///|
/// 固定种子的线性同余随机数，保证每次跑出的候选集相同。
fn next_seed(seed : Int32) -> Int32 {
  (seed * 1103 + 12345) % 100003
}

///|
/// 场景 1 的候选：`word word 数字`，长度 8-22。
fn short_candidates(count : Int32) -> Array[String] {
  let words : Array[String] = [
    "moon", "bit", "fuzzy", "search", "index", "match", "string", "token", "heap",
    "edit", "jaro", "qgram", "levenshtein", "similar", "score", "edit",
  ]
  let out = Array(capacity=count)
  let mut seed = 20261202
  for i = 0; i < count; i = i + 1 {
    seed = next_seed(seed)
    let a = words[seed % words.length()]
    seed = next_seed(seed)
    let b = words[seed % words.length()]
    seed = next_seed(seed)
    out.push("\{a} \{b} \{seed % 1000}")
  }
  out
}

///|
/// 场景 2 的候选：8 个词拼成的「标题」，长度 40-70，词表里 `qgram` 只占 1/48。
fn long_candidates(count : Int32) -> Array[String] {
  let words : Array[String] = [
    "fuzzy", "search", "index", "match", "string", "token", "heap", "edit", "jaro",
    "similar", "score", "levenshtein", "moonbit", "library", "pure", "wasm", "unicode",
    "codepoint", "window", "sliding", "partial", "ratio", "sorted", "tokens", "cutoff",
    "inverted", "posting", "gram", "bucket", "prefix", "suffix", "bounded", "distance",
    "normalize", "denominator", "recall", "precision", "ranking", "candidate", "corpus",
    "query", "term", "posting", "list", "merge", "stream", "buffer", "qgram",
  ]
  let out = Array(capacity=count)
  let mut seed = 20261203
  for i = 0; i < count; i = i + 1 {
    let parts : Array[String] = []
    for j = 0; j < 8; j = j + 1 {
      seed = next_seed(seed)
      parts.push(words[seed % words.length()])
    }
    seed = next_seed(seed)
    out.push("\{parts.join(" ")} \{seed % 1000}")
  }
  out
}

///|
/// 候选平均码点长度（只用于打印）。
fn average_len(candidates : Array[String]) -> Int32 {
  let mut total = 0
  for i = 0; i < candidates.length(); i = i + 1 {
    total = total + @fuzzy.code_point_len(candidates[i])
  }
  total / candidates.length()
}

///|
/// 对比两组结果：条数、候选、分数（容差 0.000000001）。
fn same_hits(
  actual : Array[(String, Double)],
  expected : Array[(String, Double)],
) -> Bool {
  if actual.length() != expected.length() {
    return false
  }
  for i = 0; i < expected.length(); i = i + 1 {
    if actual[i].0 != expected[i].0 {
      return false
    }
    let delta = actual[i].1 - expected[i].1
    if (if delta < 0.0 { -delta } else { delta }) > 0.000000001 {
      return false
    }
  }
  true
}

///|
/// 毫秒数保留 1 位小数。
fn fmt_ms(value : Double) -> String {
  let rounded = (value * 10.0).round() / 10.0
  "\{rounded} ms"
}

///|
/// 倍数保留 2 位小数。
fn fmt_ratio(value : Double) -> String {
  let rounded = (value * 100.0).round() / 100.0
  "\{rounded} 倍"
}
