///|
/// 记录型匹配：把两条记录按字段拆开算相似度，再按权重加权求和。
///
/// - `fields` 是**字段提取器**数组，而不是字段名数组：本包的候选一律是泛型 `A`，
///   没有「按名字取字段」的能力，用 `(A) -> String` 才能对任意记录类型工作
///   （这是与 spec 原文 `fields : Array[String]` 的**唯一必要偏差**）
/// - `weights` 与 `fields` 等长时按位对应；比 `fields` 短时缺的部分按 `1.0` 计；
///   传空数组等价于「全部等权」
/// - 权重会先归一化成总和 1（全为 0 或负数时退回等权），因此返回值恒在 `[0, 1]`
/// - **字段缺失按 0 计**：某一侧的字段取到空串时，该字段贡献 0 分，但它的权重仍算在分母里
///   （缺失会拉低总分，不会因为「少了个字段」反而变高）
/// - 打分走 `metric.normalized_similarity_opt`，`Metric::Hamming` 遇到不等长的字段对
///   同样按 0 计，不中止
pub fn[A] match_records(
  a : A,
  b : A,
  fields : Array[(A) -> String],
  metric : Metric,
  weights : Array[Double],
) -> Double {
  if fields.length() == 0 {
    return 0.0
  }
  let raw : Array[Double] = Array(capacity=fields.length())
  let mut total = 0.0
  for i = 0; i < fields.length(); i = i + 1 {
    let weight = if i < weights.length() { weights[i] } else { 1.0 }
    let safe_weight = if weight > 0.0 { weight } else { 0.0 }
    raw.push(safe_weight)
    total = total + safe_weight
  }
  if total <= 0.0 {
    // 权重全为 0 / 负数：退回等权，避免除零
    for i = 0; i < raw.length(); i = i + 1 {
      raw[i] = 1.0
    }
    total = raw.length().to_double()
  }
  let mut score = 0.0
  for i = 0; i < fields.length(); i = i + 1 {
    let left = fields[i](a)
    let right = fields[i](b)
    let field_score = if code_point_len(left) == 0 || code_point_len(right) == 0 {
      0.0
    } else {
      match metric.normalized_similarity_opt(left, right) {
        Some(value) => value
        None => 0.0
      }
    }
    score = score + raw[i] * field_score
  }
  score / total
}

///|
/// 候选对生成（blocking）：只把「在所有字段上共享至少一个 n-gram」的记录对挑出来。
///
/// 这是 `dedupeio/dedupe` 一类工具的核心思路——先用廉价的结构信号把候选集缩小，
/// 再对候选对做昂贵的精确比较；共享不到任何 n-gram 的记录对直接判为不相似。
///
/// - 返回下标对 `(i, j)`，`i < j`，按 `(i, j)` 升序去重
/// - `n <= 0` 时按 1 处理（退化成「共享至少一个码点」）
/// - 与 [`group_records`] 相比这是**有损**的：短字段或拼写差异大的记录可能一个 n-gram
///   都不共享而被漏掉，所以另有 [`group_records_blocked`] 说明取舍
pub fn[A] record_pairs(
  records : Array[A],
  fields : Array[(A) -> String],
  n : Int32,
) -> Array[(Int32, Int32)] {
  let grams : Map[String, Array[Int32]] = Map([])
  let step = if n < 1 { 1 } else { n }
  for i = 0; i < records.length(); i = i + 1 {
    for f = 0; f < fields.length(); f = f + 1 {
      let pieces = code_point_ngrams(fields[f](records[i]), step)
      for g = 0; g < pieces.length(); g = g + 1 {
        match grams.get(pieces[g]) {
          Some(list) => list.push(i)
          None => grams.set(pieces[g], [i])
        }
      }
    }
  }
  let seen : Map[String, Bool] = Map([])
  let pairs : Array[(Int32, Int32)] = []
  grams.each(fn(_, list) {
    for x = 0; x < list.length(); x = x + 1 {
      for y = x + 1; y < list.length(); y = y + 1 {
        let i = min_int(list[x], list[y])
        let j = max_int(list[x], list[y])
        if i != j {
          let key = "\{i}:\{j}"
          if !seen.contains(key) {
            seen.set(key, true)
            pairs.push((i, j))
          }
        }
      }
    }
  })
  pairs.sort_by(fn(a, b) {
    if a.0 != b.0 {
      compare_i32(a.0, b.0)
    } else {
      compare_i32(a.1, b.1)
    }
  })
  pairs
}

///|
/// 分组（entity resolution）：把相似度 `>= threshold` 的记录连成一组，用并查集求连通分量。
///
/// - 阈值语义是**闭区间**：`compare(a, b) >= threshold` 即视为相连，与 `top_k` 的
///   `score_cutoff` 一致
/// - 连通具有传递性：A~B、B~C 时三者同组，即使 A 与 C 本身低于阈值（链式合并）
/// - 输出按「组内最小下标」升序，组内按原始下标升序，保证同样输入同样输出
/// - 复杂度 `O(n²)` 次 `compare`；记录多时先用 [`record_pairs`] 缩候选集，
///   再走 [`group_records_blocked`]
pub fn[A] group_records(
  records : Array[A],
  threshold : Double,
  compare : (A, A) -> Double,
) -> Array[Array[A]] {
  let n = records.length()
  let parent : Array[Int32] = Array(capacity=n)
  for i = 0; i < n; i = i + 1 {
    parent.push(i)
  }
  for i = 0; i < n; i = i + 1 {
    for j = i + 1; j < n; j = j + 1 {
      if compare(records[i], records[j]) >= threshold {
        union(parent, i, j)
      }
    }
  }
  assemble_groups(records, parent)
}

///|
/// 同上，但只在 [`record_pairs`] 给出的候选对上做精确比较。
///
/// 取舍：`O(n²)` 次廉价 n-gram 统计 + `O(候选对数)` 次昂贵比较，代价是可能漏掉
/// 「一个 n-gram 都不共享」的相似记录（有损）。记录量大、字段较短时值得；否则用
/// [`group_records`]。
pub fn[A] group_records_blocked(
  records : Array[A],
  fields : Array[(A) -> String],
  n : Int32,
  threshold : Double,
  compare : (A, A) -> Double,
) -> Array[Array[A]] {
  let size = records.length()
  let parent : Array[Int32] = Array(capacity=size)
  for i = 0; i < size; i = i + 1 {
    parent.push(i)
  }
  let pairs = record_pairs(records, fields, n)
  for k = 0; k < pairs.length(); k = k + 1 {
    let (i, j) = pairs[k]
    if compare(records[i], records[j]) >= threshold {
      union(parent, i, j)
    }
  }
  assemble_groups(records, parent)
}

///|
/// 内部工具：并查集的查找（路径减半，迭代实现，避免深链爆栈）。
fn find_root(parent : Array[Int32], start : Int32) -> Int32 {
  let mut i = start
  while parent[i] != i {
    parent[i] = parent[parent[i]]
    i = parent[i]
  }
  i
}

///|
/// 内部工具：把两个下标所在的集合合并（没做按秩合并，用「让根更小」来保持输出稳定）。
fn union(parent : Array[Int32], a : Int32, b : Int32) -> Unit {
  let ra = find_root(parent, a)
  let rb = find_root(parent, b)
  if ra == rb {
    return
  }
  if ra < rb {
    parent[rb] = ra
  } else {
    parent[ra] = rb
  }
}

///|
/// 内部工具：把并查集结果摊成组，按「组内最小下标」升序、组内按原始下标升序。
fn[A] assemble_groups(
  records : Array[A],
  parent : Array[Int32],
) -> Array[Array[A]] {
  let roots : Array[Int32] = []
  let buckets : Array[Array[Int32]] = []
  for i = 0; i < records.length(); i = i + 1 {
    let root = find_root(parent, i)
    let mut slot = -1
    for k = 0; k < roots.length(); k = k + 1 {
      if roots[k] == root {
        slot = k
      }
    }
    if slot < 0 {
      roots.push(root)
      buckets.push([i])
    } else {
      buckets[slot].push(i)
    }
  }
  let groups : Array[Array[A]] = Array(capacity=buckets.length())
  for k = 0; k < buckets.length(); k = k + 1 {
    let group : Array[A] = Array(capacity=buckets[k].length())
    for m = 0; m < buckets[k].length(); m = m + 1 {
      group.push(records[buckets[k][m]])
    }
    groups.push(group)
  }
  groups
}

///|
/// 内部工具：`Int32` 的三路比较，供 `sort_by` 使用。
fn compare_i32(a : Int32, b : Int32) -> Int32 {
  if a < b {
    -1
  } else if a > b {
    1
  } else {
    0
  }
}
