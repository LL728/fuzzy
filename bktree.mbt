///|
/// BK-tree 的一个节点：`key_index` 指向 `BKTree.keys` / `BKTree.choices` 的元素，
/// `children` 以「与本节点的编辑距离」为键指向子节点下标。
priv struct BKNode {
  key_index : Int32
  children : Map[Int32, Int32]
}

///|
/// 按编辑距离分层的 BK-tree（Burkhard–Keller tree），用于「低编辑距离近邻」查询。
///
/// - 每个节点存一条候选；子节点按「与父节点的 Levenshtein 距离」分桶
/// - 查询时用三角不等式剪枝：当前节点与查询的距离为 `d`、半径上界为 `r` 时，
///   只需递归距离在 `[d - r, d + r]` 区间内的子树
/// - 剪枝是**距离**性质，因此 `search` 的打分固定用 `Metric::Levenshtein`；
///   想用别的 metric 请走 `top_k`
///
/// 已知限制（README 同步记录）：半径越大剪枝越弱，`score_cutoff = 0` 时半径退化为
/// 「候选最大长度」，等价于全表扫描——不要承诺「总是更快」。
pub struct BKTree[A] {
  choices : Array[A]
  keys : Array[String]
  priv nodes : Array[BKNode]
  max_key_len : Int32
}

///|
/// 建树：按候选顺序逐条插入，插入路径上遇到「同距离」就往下走，否则挂一个新节点。
///
/// 复杂度 `O(n · 平均深度 · L²)`（`L` 为串长），建树本身不做任何剪枝；
/// 空候选集得到空树，`search` 直接返回空数组。
pub fn[A] BKTree::build(choices : Array[A], key : (A) -> String) -> BKTree[A] {
  let keys : Array[String] = Array(capacity=choices.length())
  let nodes : Array[BKNode] = []
  let mut max_key_len = 0
  for i = 0; i < choices.length(); i = i + 1 {
    let text = key(choices[i])
    keys.push(text)
    let text_len = code_point_len(text)
    if text_len > max_key_len {
      max_key_len = text_len
    }
  }
  if keys.length() > 0 {
    nodes.push({ key_index: 0, children: Map([]), })
  }
  for i = 1; i < keys.length(); i = i + 1 {
    let mut current = 0
    let mut placed = false
    while !placed {
      let d = levenshtein_distance(keys[nodes[current].key_index], keys[i])
      match nodes[current].children.get(d) {
        Some(next) => current = next
        None => {
          nodes.push({ key_index: i, children: Map([]), })
          nodes[current].children.set(d, nodes.length() - 1)
          placed = true
        }
      }
    }
  }
  { choices, keys, nodes, max_key_len, }
}

///|
/// 树里的候选条数。
pub fn[A] BKTree::len(self : BKTree[A]) -> Int32 {
  self.keys.length()
}

///|
/// 半径查询：返回所有编辑距离 `<= radius` 的候选，按 Levenshtein 归一化相似度降序、
/// 同分按下标升序。
///
/// 这是 BK-tree 的经典用法：半径越小、剪掉的子树越多。`radius < 0` 时返回空数组。
pub fn[A] BKTree::search_radius(
  self : BKTree[A],
  query : String,
  radius : Int32,
) -> Array[(A, Double)] {
  if radius < 0 || self.keys.length() == 0 {
    return []
  }
  let hits = self.collect(query, radius)
  let heap = TopKHeap::new(hits.length())
  for k = 0; k < hits.length(); k = k + 1 {
    let index = hits[k]
    let distance = levenshtein_distance(self.keys[index], query)
    heap.offer(
      normalize_distance(
        distance,
        max_int(code_point_len(self.keys[index]), code_point_len(query)),
      ),
      index,
      self.choices[index],
    )
  }
  heap.into_result()
}

///|
/// Top-K 查询：结果与 `top_k(self_choices, query, k, score_cutoff, Metric::Levenshtein, key)`
/// **逐项相同**（分数、顺序、下标规则都一致），差别只在于先按编辑距离半径剪掉子树。
///
/// 半径由 `score_cutoff` 推出：若某候选的归一化相似度 `1 - d/max_len >= cutoff`，
/// 则 `d <= (1 - cutoff) * max_len`；这里的 `max_len` 取「查询长度」与「候选最大长度」
/// 的较大者，是全局上界，因此**只会多算、不会漏算**（剪枝条件不小于真实值）。
/// 半径上取整再多加 1，避免浮点误差把边界候选剪掉。
///
/// `score_cutoff <= 0` 时半径退化为 `max_len + 1`，等价于全表扫描；这是 BK-tree 的
/// 固有现象，不是实现缺陷（见类型注释的已知限制）。
pub fn[A] BKTree::search(
  self : BKTree[A],
  query : String,
  k : Int32,
  score_cutoff : Double,
) -> Array[(A, Double)] {
  if k <= 0 || self.keys.length() == 0 {
    return []
  }
  let radius = self.radius_for(query, score_cutoff)
  let hits = self.collect(query, radius)
  let heap = TopKHeap::new(min_int(k, self.choices.length()))
  for i = 0; i < hits.length(); i = i + 1 {
    let index = hits[i]
    let text = self.keys[index]
    let score = Metric::Levenshtein.normalized_similarity(text, query)
    if score >= score_cutoff {
      heap.offer(score, index, self.choices[index])
    }
  }
  heap.into_result()
}

///|
/// 由 `score_cutoff` 推出的半径上界（已上取整 + 1），公开出来是为了让调用方与
/// 测试能直接核对「剪枝条件不小于真实值」。
pub fn[A] BKTree::radius_for(
  self : BKTree[A],
  query : String,
  score_cutoff : Double,
) -> Int32 {
  let cutoff = if score_cutoff < 0.0 {
    0.0
  } else if score_cutoff > 1.0 {
    1.0
  } else {
    score_cutoff
  }
  let max_len = max_int(code_point_len(query), self.max_key_len)
  let bound = (1.0 - cutoff) * max_len.to_double()
  bound.to_int() + 1
}

///|
/// 内部工具：按三角不等式剪枝，收集全部「距离 `<= radius`」的候选下标。
///
/// 用显式栈而不是递归：候选量大时递归会爆栈，且 MoonBit 的尾递归优化不覆盖这种双分支结构。
fn[A] BKTree::collect(
  self : BKTree[A],
  query : String,
  radius : Int32,
) -> Array[Int32] {
  let hits : Array[Int32] = []
  if self.keys.length() == 0 {
    return hits
  }
  let stack : Array[Int32] = [0]
  while stack.length() > 0 {
    let node_index = stack.pop().unwrap()
    let node = self.nodes[node_index]
    let d = levenshtein_distance(self.keys[node.key_index], query)
    if d <= radius {
      hits.push(node.key_index)
    }
    let low = d - radius
    let high = d + radius
    node.children.each(fn(child_distance, child_index) {
      if child_distance >= low && child_distance <= high {
        stack.push(child_index)
      }
    })
  }
  hits
}
