///|
/// 场景：命令面板 / IDE 补全——候选集固定，用户每敲一个字符就查一次前 3 名。
///
/// 运行：`moon run examples/panel --target wasm-gc`
///
/// 关键点：`Index` 只建一次表，之后每次检索都省掉大部分候选；示例每次都顺带跑一遍
/// 暴力 `top_k`，逐项对比，证明索引不改变结果集（这是本包的硬约定）。
fn main {
  let commands : Array[String] = [
    "git commit", "git commit --amend", "git checkout", "git clone", "git status",
    "git rebase", "npm install", "npm run", "npm publish", "cargo build", "cargo test",
    "docker compose up", "docker ps",
  ]
  let index = @fuzzy.Index::build(commands, 3, fn(c) { c })
  let queries = ["git co", "git com", "npm i", "car"]
  for q in queries {
    let hits = index.search(q, 3, 0.3, @fuzzy.Metric::Levenshtein)
    let brute = @fuzzy.top_k(commands, q, 3, 0.3, @fuzzy.Metric::Levenshtein, fn(
      c,
    ) {
      c
    })
    println("「\{q}」→")
    if hits.length() == 0 {
      println("  没有候选")
    }
    for i = 0; i < hits.length(); i = i + 1 {
      let (name, score) = hits[i]
      println("  \{i + 1}. \{name}  \{score}")
    }
    println("  与暴力 top_k 一致：\{same(hits, brute)}")
  }
}

///|
/// 逐项比对两个结果数组：长度相同且每对 `(候选, 分数)` 都相同。
fn same(a : Array[(String, Double)], b : Array[(String, Double)]) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for i = 0; i < a.length(); i = i + 1 {
    if a[i].0 != b[i].0 || a[i].1 != b[i].1 {
      return false
    }
  }
  true
}
