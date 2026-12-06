///|
/// BK-tree / Trie 的测试候选集：含空串、重复项、大小写、中文与「互为前缀」的键。
let tree_choices : Array[String] = [
  "abc", "abd", "abcd", "ab", "", "ABC", "kitten", "sitting", "你好", "你好世界",
  "abc", "xyz",
]

///|
/// 测试用的查询集。
let tree_queries : Array[String] = ["abc", "ab", "", "你好", "kitten", "xyzq"]

///|
test "BKTree::search：与 top_k（Metric::Levenshtein）逐项相同" {
  let tree = BKTree::build(tree_choices, fn(c) { c })
  @test.assert_eq(tree.len(), tree_choices.length())
  for qi = 0; qi < tree_queries.length(); qi = qi + 1 {
    for k = 0; k <= 4; k = k + 1 {
      for ci = 0; ci < 4; ci = ci + 1 {
        let cutoff = if ci == 0 {
          0.0
        } else if ci == 1 {
          0.5
        } else if ci == 2 {
          0.8
        } else {
          1.0
        }
        let expected = top_k(
          tree_choices,
          tree_queries[qi],
          k,
          cutoff,
          Metric::Levenshtein,
          fn(c) { c },
        )
        let actual = tree.search(tree_queries[qi], k, cutoff)
        @test.assert_eq(
          actual.length(),
          expected.length(),
          msg="长度 q\{qi} k\{k} c\{ci}",
        )
        for i = 0; i < expected.length(); i = i + 1 {
          @test.assert_eq(
            actual[i].0,
            expected[i].0,
            msg="候选 q\{qi} k\{k} c\{ci} 第 \{i} 项",
          )
          assert_close(
            actual[i].1,
            expected[i].1,
            "分数 q\{qi} k\{k} c\{ci} 第 \{i} 项",
          )
        }
      }
    }
  }
}

///|
test "BKTree::radius_for：剪枝条件不小于真实距离（不会漏候选）" {
  let tree = BKTree::build(tree_choices, fn(c) { c })
  let cutoffs : Array[Double] = [0.0, 0.3, 0.5, 0.8, 0.95, 1.0]
  for qi = 0; qi < tree_queries.length(); qi = qi + 1 {
    for ci = 0; ci < cutoffs.length(); ci = ci + 1 {
      let radius = tree.radius_for(tree_queries[qi], cutoffs[ci])
      for i = 0; i < tree_choices.length(); i = i + 1 {
        let score = Metric::Levenshtein.normalized_similarity(
          tree_choices[i],
          tree_queries[qi],
        )
        if score >= cutoffs[ci] {
          // 分数达标 ⇒ 距离必在半径内；否则 BK-tree 会把它剪掉
          @test.assert_eq(
            levenshtein_distance(tree_choices[i], tree_queries[qi]) <= radius,
            true,
            msg="剪枝条件 q\{qi} c\{ci} 候选 \{i}",
          )
        }
      }
    }
  }
}

///|
test "BKTree::search_radius：与暴力过滤（距离 <= radius）逐项一致" {
  let tree = BKTree::build(tree_choices, fn(c) { c })
  for qi = 0; qi < tree_queries.length(); qi = qi + 1 {
    for radius = 0; radius <= 4; radius = radius + 1 {
      let query = tree_queries[qi]
      // 暴力：先收集距离 <= radius 的下标，再按分数降序、同分下标升序
      let hits : Array[(Int32, Double)] = []
      for i = 0; i < tree_choices.length(); i = i + 1 {
        if levenshtein_distance(tree_choices[i], query) <= radius {
          hits.push(
            (
              i,
              Metric::Levenshtein.normalized_similarity(tree_choices[i], query),
            ),
          )
        }
      }
      hits.sort_by(fn(a, b) {
        if a.1 > b.1 {
          -1
        } else if a.1 < b.1 {
          1
        } else if a.0 < b.0 {
          -1
        } else if a.0 > b.0 {
          1
        } else {
          0
        }
      })
      let actual = tree.search_radius(query, radius)
      @test.assert_eq(
        actual.length(),
        hits.length(),
        msg="条数 q\{qi} r\{radius}",
      )
      for i = 0; i < hits.length(); i = i + 1 {
        @test.assert_eq(
          actual[i].0,
          tree_choices[hits[i].0],
          msg="候选 q\{qi} r\{radius} 第 \{i} 项",
        )
        assert_close(actual[i].1, hits[i].1, "分数 q\{qi} r\{radius}")
      }
    }
  }
}

///|
test "BKTree：空树、k <= 0、半径 < 0 的边界" {
  let empty : Array[String] = []
  let tree = BKTree::build(empty, fn(c) { c })
  @test.assert_eq(tree.len(), 0)
  @test.assert_eq(tree.search("abc", 3, 0.0).length(), 0)
  @test.assert_eq(tree.search_radius("abc", 3).length(), 0)
  let full = BKTree::build(tree_choices, fn(c) { c })
  @test.assert_eq(full.search("abc", 0, 0.0).length(), 0)
  @test.assert_eq(full.search("abc", -1, 0.0).length(), 0)
  @test.assert_eq(full.search_radius("abc", -1).length(), 0)
}

///|
test "BKTree：截断为 1.0 时只留完全相同的候选（含重复项）" {
  let tree = BKTree::build(tree_choices, fn(c) { c })
  let exact = tree.search("abc", 5, 1.0)
  @test.assert_eq(exact.length(), 2)
  @test.assert_eq(exact[0].0, "abc")
  @test.assert_eq(exact[1].0, "abc")
  @test.assert_eq(exact[0].1, 1.0)
  // 重复项按原始下标升序
  @test.assert_eq(exact[0].0 == exact[1].0, true)
}

///|
test "Trie::prefix_search：与暴力前缀过滤一致，按原始下标升序" {
  let trie = Trie::build(tree_choices, fn(c) { c })
  @test.assert_eq(trie.len(), tree_choices.length())
  let prefixes : Array[String] = [
    "", "a", "ab", "abc", "abcd", "你", "你好", "z", "xyzq", "ABC",
  ]
  for pi = 0; pi < prefixes.length(); pi = pi + 1 {
    let prefix = prefixes[pi]
    let expected : Array[String] = []
    for i = 0; i < tree_choices.length(); i = i + 1 {
      if tree_choices[i].has_prefix(prefix) {
        expected.push(tree_choices[i])
      }
    }
    let actual = trie.prefix_search(prefix)
    @test.assert_eq(
      actual.length(),
      expected.length(),
      msg="条数 前缀 \{prefix}",
    )
    for i = 0; i < expected.length(); i = i + 1 {
      @test.assert_eq(
        actual[i],
        expected[i],
        msg="候选 前缀 \{prefix} 第 \{i} 项",
      )
    }
  }
}

///|
test "Trie：空串键、互为前缀的键、空树" {
  let trie = Trie::build(["abc", "abcd", ""], fn(c) { c })
  // 空串键也在树上（根节点），前缀 "" 时一并返回
  @test.assert_eq(trie.prefix_search("").length(), 3)
  @test.assert_eq(trie.prefix_search("abc").length(), 2)
  @test.assert_eq(trie.prefix_search("abcd").length(), 1)
  @test.assert_eq(trie.prefix_search("abce").length(), 0)
  let empty : Array[String] = []
  let empty_trie = Trie::build(empty, fn(c) { c })
  @test.assert_eq(empty_trie.len(), 0)
  @test.assert_eq(empty_trie.prefix_search("a").length(), 0)
  // 前缀比任何一个键都长，也不能越界
  @test.assert_eq(trie.prefix_search("abcdef").length(), 0)
}
