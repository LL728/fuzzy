///|
/// 场景：同一批词条来自不同来源，大小写、词序、多余空格各不相同，需要归并成一组。
///
/// 运行：`moon run examples/dedupe --target wasm-gc`
///
/// 做法：取 `token_set_ratio`（词集合相似度，对词序不敏感）与 Levenshtein 归一化相似度中的较大者，
/// 与阈值 0.85 做单链归并：每条新词条先和已建组的代表词比，够像就并入，否则单独开一组。
fn main {
  let raw : Array[String] = [
    "Apple Inc", "apple inc.", "Inc. Apple", "APPLE  INC", "GitHub", "github ", "git hub",
    "MoonBit", "moon  bit", "RapidFuzz", "raidfuzz",
  ]
  let keys : Array[String] = []
  let groups : Array[Array[String]] = []
  for item in raw {
    let key = normalize(item)
    match find_group(keys, key) {
      Some(i) => groups[i].push(item)
      None => {
        keys.push(key)
        groups.push([item])
      }
    }
  }
  println(
    "输入 \{raw.length()} 条，归并成 \{groups.length()} 组（阈值 0.85）",
  )
  for i = 0; i < groups.length(); i = i + 1 {
    println("  \{i + 1}. \{groups[i].join(" | ")}")
  }
}

///|
/// 两个信号取大：词集合相似度管词序与多空格，归一化编辑距离管「拼错、少空格」。
fn score(a : String, b : String) -> Double {
  let set = @fuzzy.token_set_ratio(a, b)
  let edit = @fuzzy.normalized_similarity(a, b, @fuzzy.Metric::Levenshtein)
  if set > edit {
    set
  } else {
    edit
  }
}

///|
/// 找第一条代表词与 `key` 够像的组；没有就返回 `None`。
fn find_group(keys : Array[String], key : String) -> Int32? {
  for i = 0; i < keys.length(); i = i + 1 {
    if score(keys[i], key) >= 0.85 {
      return Some(i)
    }
  }
  None
}

///|
/// 归一化：转小写、去首尾空白、把连续空白压成一个空格。
///
/// 本包按码点比较、不做 Unicode 大小写折叠，所以示例自己把大小写差异吃掉；
/// 真实项目里这一步通常换成站内统一的规范化函数。
fn normalize(text : String) -> String {
  let chars = text.to_lower().to_array()
  let out : Array[Char] = []
  let mut pending_space = false
  for c in chars {
    if c.is_whitespace() {
      pending_space = out.length() > 0
    } else {
      if pending_space {
        out.push(' ')
        pending_space = false
      }
      out.push(c)
    }
  }
  String::from_array(out)
}
