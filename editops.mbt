///|
/// 编辑操作的种类。
///
/// `Equal` 只在 [`Opcode`] 里出现（表示一段未改动的区间）；[`editops`] 返回的
/// `Editop` 只含 `Replace` / `Insert` / `Delete`，与 RapidFuzz 的 `editops` 一致。
pub enum EditKind {
  Equal
  Replace
  Insert
  Delete
}

///|
/// 一条编辑操作。
///
/// - `Replace`：`a` 的 `src_pos` 换成 `b` 的 `dest_pos`
/// - `Insert`：在 `a` 的 `src_pos` 之前插入 `b` 的 `dest_pos` 处的字符
/// - `Delete`：删掉 `a` 的 `src_pos`，该位置对应 `b` 的 `dest_pos`
///
/// 字段名与语义对齐 `RapidFuzz` 的 `Editop`（`('replace', src_pos, dest_pos)` 三元组）。
pub struct Editop {
  kind : EditKind
  src_pos : Int32
  dest_pos : Int32
}

///|
/// 一段连续的同类操作，字段名对齐 `RapidFuzz` 的 `Opcode`：
/// `(tag, src_start, src_end, dest_start, dest_end)`，区间均为左闭右开。
pub struct Opcode {
  kind : EditKind
  src_start : Int32
  src_end : Int32
  dest_start : Int32
  dest_end : Int32
}

///|
/// 把 `a` 变成 `b` 的最小编辑序列（只含 `Replace` / `Insert` / `Delete`）。
///
/// 做法：先建 `(n+1) × (m+1)` 的 Levenshtein DP 表（`Int32`，O(n·m) 内存），
/// 再从右下角回溯，优先级为「删 > 换 > 插 > 保留」——这一顺序是拿 400 组随机用例
/// 与 `RapidFuzz Levenshtein.editops` 对比后选出的（见 README「已知限制」：
/// 多解时路径不保证与 RapidFuzz 相同，但距离数值与「操作数 = 距离」始终成立）。
///
/// - 操作数恒等于 [`levenshtein_distance`]
/// - 用 [`apply_editops`] 回放必得 `b`
/// - 下标是**码点下标**，不是 UTF-8 字节下标
/// - 只做 Levenshtein，不做 Damerau 的相邻对换（对换会被拆成「删 + 插」两条）
pub fn editops(a : String, b : String) -> Array[Editop] {
  let ca = a.to_array()
  let cb = b.to_array()
  let n = ca.length()
  let m = cb.length()
  let table : Array[Array[Int32]] = Array(capacity=n + 1)
  for i = 0; i <= n; i = i + 1 {
    let row : Array[Int32] = Array(capacity=m + 1)
    for j = 0; j <= m; j = j + 1 {
      // 先把边界填好，内部单元格随后覆盖
      row.push(if i == 0 { j } else if j == 0 { i } else { 0 })
    }
    table.push(row)
  }
  for i = 1; i <= n; i = i + 1 {
    for j = 1; j <= m; j = j + 1 {
      let cost = if ca[i - 1] == cb[j - 1] { 0 } else { 1 }
      let diag = table[i - 1][j - 1] + cost
      let up = table[i - 1][j] + 1
      let left = table[i][j - 1] + 1
      table[i][j] = min3(diag, up, left)
    }
  }
  let ops : Array[Editop] = []
  let mut i = n
  let mut j = m
  while i > 0 || j > 0 {
    if i > 0 && table[i][j] == table[i - 1][j] + 1 {
      ops.push(Editop::{ kind: EditKind::Delete, src_pos: i - 1, dest_pos: j, })
      i = i - 1
    } else if i > 0 &&
      j > 0 &&
      ca[i - 1] != cb[j - 1] &&
      table[i][j] == table[i - 1][j - 1] + 1 {
      ops.push(Editop::{
        kind: EditKind::Replace,
        src_pos: i - 1,
        dest_pos: j - 1,
      })
      i = i - 1
      j = j - 1
    } else if j > 0 && table[i][j] == table[i][j - 1] + 1 {
      ops.push(Editop::{ kind: EditKind::Insert, src_pos: i, dest_pos: j - 1, })
      j = j - 1
    } else {
      // 字符相同且对角代价为 0：保留
      i = i - 1
      j = j - 1
    }
  }
  ops.rev_in_place()
  ops
}

///|
/// 把 [`editops`] 的结果回放成目标串，用来验证「操作序列真的能从 `a` 得到 `b`」。
///
/// 插入的字符取自 `b` 的 `dest_pos`，因此必须同时给 `b`；`Equal` 操作会被忽略
/// （它本来就只出现在 `opcodes` 里）。
pub fn apply_editops(a : String, b : String, ops : Array[Editop]) -> String {
  let ca = a.to_array()
  let cb = b.to_array()
  let out = StringBuilder()
  let mut i = 0
  for op in ops {
    while i < op.src_pos && i < ca.length() {
      out.write_char(ca[i])
      i = i + 1
    }
    match op.kind {
      EditKind::Equal => ()
      EditKind::Replace => {
        if op.dest_pos < cb.length() {
          out.write_char(cb[op.dest_pos])
        }
        i = i + 1
      }
      EditKind::Insert =>
        if op.dest_pos < cb.length() {
          out.write_char(cb[op.dest_pos])
        }
      EditKind::Delete => i = i + 1
    }
  }
  while i < ca.length() {
    out.write_char(ca[i])
    i = i + 1
  }
  out.to_string()
}

///|
/// 把编辑序列压缩成「连续同类操作合并」的段，适合做差异高亮与展示。
///
/// - 段覆盖两串全部长度、首尾相接，`src_end - src_start` 与 `dest_end - dest_start`
///   在 `Equal` / `Replace` 段里相等，在 `Insert` / `Delete` 段里有一侧为 0
/// - 非 `Equal` 段的 `src` 长度之和 + `dest` 长度之和的一半 == 编辑距离
///   （`Replace` 段同时占两侧，故按 `max` 取）
/// - 两串都空时返回空数组
pub fn opcodes(a : String, b : String) -> Array[Opcode] {
  let ca = a.to_array()
  let cb = b.to_array()
  let ops = editops(a, b)
  let out : Array[Opcode] = []
  let mut src = 0
  let mut dest = 0
  for op in ops {
    // 操作之前的保留区间：`src`/`dest` 始终停在上一段末尾，`op.src_pos` 是本次操作处
    let equal_len = op.src_pos - src
    if equal_len > 0 {
      push_segment(
        out,
        EditKind::Equal,
        src,
        src + equal_len,
        dest,
        dest + equal_len,
      )
      src = src + equal_len
      dest = dest + equal_len
    }
    match op.kind {
      EditKind::Replace => {
        push_segment(out, EditKind::Replace, src, src + 1, dest, dest + 1)
        src = src + 1
        dest = dest + 1
      }
      EditKind::Insert => {
        push_segment(out, EditKind::Insert, src, src, dest, dest + 1)
        dest = dest + 1
      }
      EditKind::Delete => {
        push_segment(out, EditKind::Delete, src, src + 1, dest, dest)
        src = src + 1
      }
      EditKind::Equal => ()
    }
  }
  if src < ca.length() || dest < cb.length() {
    let tail = max_int(ca.length() - src, cb.length() - dest)
    if tail > 0 {
      push_segment(out, EditKind::Equal, src, src + tail, dest, dest + tail)
    }
  }
  out
}

///|
/// 内部工具：追加一段，若与上一段同类则合并（RapidFuzz 的 `opcodes` 也做同样合并）。
fn push_segment(
  out : Array[Opcode],
  kind : EditKind,
  src_start : Int32,
  src_end : Int32,
  dest_start : Int32,
  dest_end : Int32,
) -> Unit {
  if out.length() > 0 {
    let last = out[out.length() - 1]
    if last.kind.same(kind) &&
      last.src_end == src_start &&
      last.dest_end == dest_start {
      out[out.length() - 1] = Opcode::{
        kind,
        src_start: last.src_start,
        src_end,
        dest_start: last.dest_start,
        dest_end,
      }
      return
    }
  }
  out.push(Opcode::{ kind, src_start, src_end, dest_start, dest_end, })
}

///|
/// 判断两个 `EditKind` 是否同一类（本工具链下 `derive(Eq)` 与 `impl Eq` 都会触发
/// 弃用警告，改用显式方法，`--deny-warn` 才干净）。
pub fn EditKind::same(self : EditKind, other : EditKind) -> Bool {
  match (self, other) {
    (EditKind::Equal, EditKind::Equal) => true
    (EditKind::Replace, EditKind::Replace) => true
    (EditKind::Insert, EditKind::Insert) => true
    (EditKind::Delete, EditKind::Delete) => true
    _ => false
  }
}
