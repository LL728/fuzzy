///|
/// 堆里的一条候选记录：归一化分数、在 `choices` 里的原始下标、候选值。
priv struct TopKEntry[A] {
  score : Double
  index : Int32
  value : A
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
  let limit = min_int(k, choices.length())
  let heap : Array[TopKEntry[A]] = Array(capacity=limit)
  for i = 0; i < choices.length(); i = i + 1 {
    let text = key(choices[i])
    match metric.normalized_similarity_opt(text, query) {
      None => () // Hamming 长度不等：跳过该候选
      Some(score) =>
        if score >= score_cutoff {
          let entry : TopKEntry[A] = { score, index: i, value: choices[i], }
          if heap.length() < limit {
            heap.push(entry)
            heap_sift_up(heap, heap.length() - 1)
          } else if entry_is_worse(heap[0], entry) {
            heap[0] = entry
            heap_sift_down(heap, 0)
          }
        }
    }
  }
  // 只对堆里的 k 条排序，输出降序（同分下标升序）。
  heap.sort_by(fn(a, b) {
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
  for i = 0; i < heap.length(); i = i + 1 {
    result.push((heap[i].value, heap[i].score))
  }
  result
}
