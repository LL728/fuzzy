///|
/// 堆里的一条候选记录：归一化分数、在候选集里的原始下标、候选值。
priv struct TopKEntry[A] {
  score : Double
  index : Int32
  value : A
}

///|
/// 容量为 `limit` 的最小堆，堆顶是「当前 Top-K 里最差」的那条。
///
/// `top_k` 与 `Index::search` 共用这一个实现，改堆序只需改这里。
priv struct TopKHeap[A] {
  entries : Array[TopKEntry[A]]
  limit : Int32
}

///|
/// 堆序：数组下标越小，「越差」的元素越靠近堆顶。
///
/// 分数低者更差；分数相同时原始下标大者更差（因为输出要求同分按下标升序，
/// 下标大的排后面，所以它更该被淘汰）。
fn[A] entry_is_worse(a : TopKEntry[A], b : TopKEntry[A]) -> Bool {
  if a.score != b.score {
    a.score < b.score
  } else {
    a.index > b.index
  }
}

///|
/// 把下标 `start` 处的元素上浮到合适位置，维持「堆顶最差」的最小堆性质。
fn[A] heap_sift_up(heap : Array[TopKEntry[A]], start : Int32) -> Unit {
  let mut i = start
  while i > 0 {
    let parent = (i - 1) / 2
    if entry_is_worse(heap[i], heap[parent]) {
      heap.swap(i, parent)
      i = parent
    } else {
      break
    }
  }
}

///|
/// 把下标 `start` 处的元素下沉到合适位置。
fn[A] heap_sift_down(heap : Array[TopKEntry[A]], start : Int32) -> Unit {
  let n = heap.length()
  let mut i = start
  while true {
    let left = 2 * i + 1
    let right = left + 1
    let mut worst = i
    if left < n && entry_is_worse(heap[left], heap[worst]) {
      worst = left
    }
    if right < n && entry_is_worse(heap[right], heap[worst]) {
      worst = right
    }
    if worst == i {
      break
    }
    heap.swap(i, worst)
    i = worst
  }
}

///|
/// 建一个容量为 `limit` 的空堆。
fn[A] TopKHeap::new(limit : Int32) -> TopKHeap[A] {
  { entries: Array(capacity=limit), limit, }
}

///|
/// 尝试把一条候选放进堆：没装满就入堆，装满后只在比堆顶更优时替换堆顶。
fn[A] TopKHeap::offer(
  self : TopKHeap[A],
  score : Double,
  index : Int32,
  value : A,
) -> Unit {
  let entry : TopKEntry[A] = { score, index, value, }
  if self.entries.length() < self.limit {
    self.entries.push(entry)
    heap_sift_up(self.entries, self.entries.length() - 1)
  } else if self.limit > 0 && entry_is_worse(self.entries[0], entry) {
    self.entries[0] = entry
    heap_sift_down(self.entries, 0)
  }
}

///|
/// 堆是否已经装满（此时堆顶分数就是当前的入选门槛）。
fn[A] TopKHeap::is_full(self : TopKHeap[A]) -> Bool {
  self.limit > 0 && self.entries.length() >= self.limit
}

///|
/// 堆顶（当前 Top-K 里最差）的分数；调用方必须先确保堆非空。
fn[A] TopKHeap::worst_score(self : TopKHeap[A]) -> Double {
  self.entries[0].score
}

///|
/// 把堆里的条目按「分数降序、同分下标升序」输出。
fn[A] TopKHeap::into_result(self : TopKHeap[A]) -> Array[(A, Double)] {
  self.entries.sort_by(fn(a, b) {
    if a.score > b.score {
      -1
    } else if a.score < b.score {
      1
    } else if a.index < b.index {
      -1
    } else if a.index > b.index {
      1
    } else {
      0
    }
  })
  let result : Array[(A, Double)] = []
  for i = 0; i < self.entries.length(); i = i + 1 {
    result.push((self.entries[i].value, self.entries[i].score))
  }
  result
}

///|
/// 从 `choices` 中找出与 `query` 最相似的至多 `k` 个候选。
///
/// - 打分：`metric.normalized_similarity_opt(key(choice), query)`，复用功能 1、2 的
///   归一化打分层，不在此处重算任何距离
/// - `score_cutoff`：`>= cutoff` 保留，`< cutoff` 丢弃（剪枝在算完分数、入堆之前）
/// - 结果按分数降序；**分数相同时按原始下标升序**，因此同样的输入必得同样的输出
/// - `Metric::Hamming` 遇到长度不等的候选会得到 `None`，该候选**跳过**、不参与排名，
///   也不会中止整个检索
/// - `k <= 0` 或候选集为空时返回空数组
///
/// 实现用大小固定为 `k` 的最小堆维护 Top-K：只有当候选优于堆顶（当前第 k 名）时才替换，
/// 复杂度 `O(n log k)`，不是全表排序的 `O(n log n)`。最终只对堆内的 `k` 条做一次排序，
/// 用于输出降序。
pub fn[A] top_k(
  choices : Array[A],
  query : String,
  k : Int32,
  score_cutoff : Double,
  metric : Metric,
  key : (A) -> String,
) -> Array[(A, Double)] {
  if k <= 0 || choices.length() == 0 {
    return []
  }
  let heap = TopKHeap::new(min_int(k, choices.length()))
  for i = 0; i < choices.length(); i = i + 1 {
    let text = key(choices[i])
    match metric.normalized_similarity_opt(text, query) {
      None => () // Hamming 长度不等：跳过该候选
      Some(score) =>
        if score >= score_cutoff {
          heap.offer(score, i, choices[i])
        }
    }
  }
  heap.into_result()
}
