///|
/// Trie 的一个节点：`children` 按字符分叉，`items` 是「键恰好走到这里」的候选下标。
priv struct TrieNode {
  children : Map[Char, Int32]
  items : Array[Int32]
}

///|
/// 按码点建立的前缀树，用于「前缀补全」类查询：给定前缀，列出所有以它开头的候选。
///
/// 与 [`BKTree`] 的分工：BK-tree 按**编辑距离**剪枝（适合「拼错了也能找到」），
/// Trie 按**前缀**剪枝（适合「输入到一半就补全」），两者都不是万能加速结构。
pub struct Trie[A] {
  choices : Array[A]
  priv nodes : Array[TrieNode]
}

///|
/// 建树：把每个候选的 key 逐码点插进去，末端节点的 `items` 记下候选下标。
pub fn[A] Trie::build(choices : Array[A], key : (A) -> String) -> Trie[A] {
  let nodes : Array[TrieNode] = [{ children: Map([]), items: [], }]
  for i = 0; i < choices.length(); i = i + 1 {
    let chars = key(choices[i]).to_array()
    let mut current = 0
    for j = 0; j < chars.length(); j = j + 1 {
      match nodes[current].children.get(chars[j]) {
        Some(next) => current = next
        None => {
          nodes.push({ children: Map([]), items: [], })
          nodes[current].children.set(chars[j], nodes.length() - 1)
          current = nodes.length() - 1
        }
      }
    }
    nodes[current].items.push(i)
  }
  { choices, nodes, }
}

///|
/// 树里的候选条数。
pub fn[A] Trie::len(self : Trie[A]) -> Int32 {
  self.choices.length()
}

///|
/// 前缀补全：返回 key 以 `prefix` 开头的全部候选，按原始下标升序（同一前缀下顺序稳定）。
///
/// - `prefix` 为空串时返回全部候选
/// - 前缀在树里没有对应路径时返回空数组
/// - 走到底的子树用显式栈做 DFS，避免深键递归爆栈
pub fn[A] Trie::prefix_search(self : Trie[A], prefix : String) -> Array[A] {
  let out : Array[A] = []
  let chars = prefix.to_array()
  let mut current = 0
  for i = 0; i < chars.length(); i = i + 1 {
    match self.nodes[current].children.get(chars[i]) {
      Some(next) => current = next
      None => return out
    }
  }
  let collected : Array[Int32] = []
  let stack : Array[Int32] = [current]
  while stack.length() > 0 {
    let node_index = stack.pop().unwrap()
    let node = self.nodes[node_index]
    for i = 0; i < node.items.length(); i = i + 1 {
      collected.push(node.items[i])
    }
    node.children.each(fn(_, child_index) { stack.push(child_index) })
  }
  collected.sort()
  for i = 0; i < collected.length(); i = i + 1 {
    out.push(self.choices[collected[i]])
  }
  out
}
