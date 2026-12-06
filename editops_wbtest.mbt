///|
/// 取操作段在 `a` 上的长度。
fn opcode_src_len(op : Opcode) -> Int32 {
  op.src_end - op.src_start
}

///|
/// 取操作段在 `b` 上的长度。
fn opcode_dest_len(op : Opcode) -> Int32 {
  op.dest_end - op.dest_start
}

///|
/// 一段操作折算成编辑距离：`Equal` 为 0，`Insert` 取 `b` 侧长度，其余取 `a` 侧长度。
fn opcode_cost(op : Opcode) -> Int32 {
  if op.kind.same(EditKind::Equal) {
    0
  } else if op.kind.same(EditKind::Insert) {
    opcode_dest_len(op)
  } else {
    opcode_src_len(op)
  }
}

///|
test "editops：操作数等于 Levenshtein 距离，回放必得目标串" {
  for i = 0; i < parity_cases.length(); i = i + 1 {
    let (a, b) = parity_cases[i]
    let ops = editops(a, b)
    @test.assert_eq(
      ops.length(),
      levenshtein_distance(a, b),
      msg="操作数应等于距离 第 \{i} 组",
    )
    @test.assert_eq(apply_editops(a, b, ops), b, msg="回放 第 \{i} 组")
  }
}

///|
test "editops：位置单调且不越界，Replace 是唯一同时消费两侧的操作" {
  let pairs : Array[(String, String)] = [
    ("kitten", "sitting"),
    ("saturday", "sunday"),
    ("你好", "你好吗"),
    ("abc", "xyz"),
    ("", "abc"),
    ("abc", ""),
  ]
  for i = 0; i < pairs.length(); i = i + 1 {
    let (a, b) = pairs[i]
    let ops = editops(a, b)
    let mut src = 0
    let mut dest = 0
    for j = 0; j < ops.length(); j = j + 1 {
      let op = ops[j]
      @test.assert_eq(
        op.src_pos >= src,
        true,
        msg="src_pos 单调 第 \{i}-\{j}",
      )
      @test.assert_eq(
        op.dest_pos >= dest,
        true,
        msg="dest_pos 单调 第 \{i}-\{j}",
      )
      @test.assert_eq(
        op.src_pos <= code_point_len(a),
        true,
        msg="src_pos 越界 第 \{i}-\{j}",
      )
      @test.assert_eq(
        op.dest_pos < code_point_len(b) || op.kind.same(EditKind::Delete),
        true,
        msg="dest_pos 越界 第 \{i}-\{j}",
      )
      src = op.src_pos
      dest = op.dest_pos
    }
  }
}

///|
test "editops：典型用例的操作序列与 RapidFuzz 逐项一致" {
  let ops = editops("kitten", "sitting")
  @test.assert_eq(ops.length(), 3)
  @test.assert_eq(ops[0].kind.same(EditKind::Replace), true)
  @test.assert_eq(ops[0].src_pos, 0)
  @test.assert_eq(ops[0].dest_pos, 0)
  @test.assert_eq(ops[1].kind.same(EditKind::Replace), true)
  @test.assert_eq(ops[1].src_pos, 4)
  @test.assert_eq(ops[1].dest_pos, 4)
  @test.assert_eq(ops[2].kind.same(EditKind::Insert), true)
  @test.assert_eq(ops[2].src_pos, 6)
  @test.assert_eq(ops[2].dest_pos, 6)
  // 多解的例子：RapidFuzz 选「先插后删」，本包同序
  let swap = editops("ab", "ba")
  @test.assert_eq(swap.length(), 2)
  @test.assert_eq(swap[0].kind.same(EditKind::Insert), true)
  @test.assert_eq(swap[0].src_pos, 0)
  @test.assert_eq(swap[0].dest_pos, 0)
  @test.assert_eq(swap[1].kind.same(EditKind::Delete), true)
  @test.assert_eq(swap[1].src_pos, 1)
  @test.assert_eq(swap[1].dest_pos, 2)
  // 单侧为空
  let insert_only = editops("", "abc")
  @test.assert_eq(insert_only.length(), 3)
  for i = 0; i < insert_only.length(); i = i + 1 {
    @test.assert_eq(insert_only[i].kind.same(EditKind::Insert), true)
    @test.assert_eq(insert_only[i].src_pos, 0)
    @test.assert_eq(insert_only[i].dest_pos, i)
  }
  @test.assert_eq(editops("abc", "abc").length(), 0)
  @test.assert_eq(editops("moonshot", "moon").length(), 4)
}

///|
test "opcodes：段首尾相接、覆盖两串，代价之和等于距离" {
  for i = 0; i < parity_cases.length(); i = i + 1 {
    let (a, b) = parity_cases[i]
    let segs = opcodes(a, b)
    let mut src = 0
    let mut dest = 0
    let mut cost = 0
    for j = 0; j < segs.length(); j = j + 1 {
      let seg = segs[j]
      @test.assert_eq(seg.src_start, src, msg="src 接续 第 \{i}-\{j}")
      @test.assert_eq(seg.dest_start, dest, msg="dest 接续 第 \{i}-\{j}")
      if seg.kind.same(EditKind::Equal) || seg.kind.same(EditKind::Replace) {
        @test.assert_eq(
          opcode_src_len(seg),
          opcode_dest_len(seg),
          msg="等长段 第 \{i}-\{j}",
        )
      }
      if seg.kind.same(EditKind::Insert) {
        @test.assert_eq(
          opcode_src_len(seg),
          0,
          msg="插入段 src 为空 第 \{i}-\{j}",
        )
      }
      if seg.kind.same(EditKind::Delete) {
        @test.assert_eq(
          opcode_dest_len(seg),
          0,
          msg="删除段 dest 为空 第 \{i}-\{j}",
        )
      }
      src = seg.src_end
      dest = seg.dest_end
      cost = cost + opcode_cost(seg)
    }
    @test.assert_eq(src, code_point_len(a), msg="覆盖完 a 第 \{i} 组")
    @test.assert_eq(dest, code_point_len(b), msg="覆盖完 b 第 \{i} 组")
    @test.assert_eq(
      cost,
      levenshtein_distance(a, b),
      msg="代价和 第 \{i} 组",
    )
  }
}

///|
test "opcodes：典型用例与 RapidFuzz 逐段一致，相邻同类段会合并" {
  let segs = opcodes("kitten", "sitting")
  @test.assert_eq(segs.length(), 5)
  @test.assert_eq(segs[0].kind.same(EditKind::Replace), true)
  @test.assert_eq(segs[0].src_start, 0)
  @test.assert_eq(segs[0].src_end, 1)
  @test.assert_eq(segs[1].kind.same(EditKind::Equal), true)
  @test.assert_eq(segs[1].src_start, 1)
  @test.assert_eq(segs[1].src_end, 4)
  @test.assert_eq(segs[2].kind.same(EditKind::Replace), true)
  @test.assert_eq(segs[2].src_start, 4)
  @test.assert_eq(segs[2].src_end, 5)
  @test.assert_eq(segs[3].kind.same(EditKind::Equal), true)
  @test.assert_eq(segs[3].src_start, 5)
  @test.assert_eq(segs[3].src_end, 6)
  @test.assert_eq(segs[4].kind.same(EditKind::Insert), true)
  @test.assert_eq(segs[4].src_start, 6)
  @test.assert_eq(segs[4].src_end, 6)
  @test.assert_eq(segs[4].dest_start, 6)
  @test.assert_eq(segs[4].dest_end, 7)
  // 连续三处替换被合并成一段
  let merged = opcodes("abc", "xyz")
  @test.assert_eq(merged.length(), 1)
  @test.assert_eq(merged[0].kind.same(EditKind::Replace), true)
  @test.assert_eq(opcode_src_len(merged[0]), 3)
  // 连续删除合并成一段
  let dels = opcodes("moonshot", "moon")
  @test.assert_eq(dels.length(), 2)
  @test.assert_eq(dels[0].kind.same(EditKind::Equal), true)
  @test.assert_eq(dels[1].kind.same(EditKind::Delete), true)
  @test.assert_eq(opcode_src_len(dels[1]), 4)
  // 双空：没有任何段
  @test.assert_eq(opcodes("", "").length(), 0)
}
