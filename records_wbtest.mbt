///|
/// 测试用记录类型：三个字段，分别用来验证权重、缺失字段与 Hamming 不等长。
struct Person {
  name : String
  city : String
  phone : String
}

///|
/// 取 `name` 的字段提取器。
fn name_of(p : Person) -> String {
  p.name
}

///|
/// 取 `city` 的字段提取器。
fn city_of(p : Person) -> String {
  p.city
}

///|
/// 取 `phone` 的字段提取器。
fn phone_of(p : Person) -> String {
  p.phone
}

///|
test "match_records：完全相同的记录得 1.0，权重归一化" {
  let fields : Array[(Person) -> String] = [name_of, city_of]
  let weights : Array[Double] = [3.0, 1.0]
  let a = Person::{ name: "abc", city: "xyz", phone: "", }
  let b = Person::{ name: "abc", city: "xyz", phone: "", }
  @test.assert_eq(match_records(a, b, fields, Metric::Indel, weights), 1.0)
  // 名字差一个字符（Indel 归一化 0.667），城市相同 → (3*0.667 + 1)/4
  let c = Person::{ name: "abd", city: "xyz", phone: "", }
  assert_close(
    match_records(a, c, fields, Metric::Indel, weights),
    0.75,
    "加权 3:1",
  )
  // 权重反过来，分数应当更接近 1
  let flipped : Array[Double] = [1.0, 3.0]
  assert_close(
    match_records(a, c, fields, Metric::Indel, flipped),
    0.9166666666666666,
    "加权 1:3",
  )
}

///|
test "match_records：字段缺失按 0 计，权重仍算在分母里" {
  let fields : Array[(Person) -> String] = [name_of, city_of]
  let weights : Array[Double] = [1.0, 1.0]
  let a = Person::{ name: "abc", city: "xyz", phone: "", }
  let b = Person::{ name: "abc", city: "", phone: "", }
  // 名字 1.0、城市缺失 0.0 → 0.5，而不是「只剩一个字段所以 1.0」
  assert_close(
    match_records(a, b, fields, Metric::Indel, weights),
    0.5,
    "缺字段",
  )
}

///|
test "match_records：权重数组长度不匹配时的退化规则" {
  let fields : Array[(Person) -> String] = [name_of, city_of]
  let a = Person::{ name: "abc", city: "xyz", phone: "", }
  let b = Person::{ name: "abd", city: "xyz", phone: "", }
  // 权重比字段少：缺的部分按 1.0
  let short : Array[Double] = [3.0]
  let expected = (3.0 * 0.6666666666666666 + 1.0 * 1.0) / 4.0
  assert_close(
    match_records(a, b, fields, Metric::Indel, short),
    expected,
    "短权重",
  )
  // 权重为空：等权
  let none : Array[Double] = []
  let equal_weight = (0.6666666666666666 + 1.0) / 2.0
  assert_close(
    match_records(a, b, fields, Metric::Indel, none),
    equal_weight,
    "空权重",
  )
  // 权重全为 0：退回等权，不能除零
  let zeros : Array[Double] = [0.0, 0.0]
  assert_close(
    match_records(a, b, fields, Metric::Indel, zeros),
    equal_weight,
    "零权重",
  )
}

///|
test "match_records：字段为空的记录、空字段列表、Hamming 不等长都不中止" {
  let fields : Array[(Person) -> String] = [phone_of]
  let a = Person::{ name: "", city: "", phone: "", }
  let b = Person::{ name: "", city: "", phone: "123", }
  // 一侧字段为空 → 该字段 0 分
  @test.assert_eq(match_records(a, b, fields, Metric::Indel, [1.0]), 0.0)
  // 没有字段 → 0.0
  let no_fields : Array[(Person) -> String] = []
  @test.assert_eq(match_records(a, b, no_fields, Metric::Indel, []), 0.0)
  // Hamming 遇到不等长字段按 0 计
  let hamming_fields : Array[(Person) -> String] = [phone_of]
  let short_phone = Person::{ name: "", city: "", phone: "12", }
  @test.assert_eq(
    match_records(b, short_phone, hamming_fields, Metric::Hamming, [1.0]),
    0.0,
  )
}

///|
test "record_pairs：只出共享 n-gram 的对，按 (i,j) 升序去重" {
  let records : Array[Person] = [
    Person::{ name: "alice", city: "beijing", phone: "1", },
    Person::{ name: "alice", city: "paris", phone: "2", },
    Person::{ name: "bob", city: "beijing", phone: "3", },
    Person::{ name: "zzz", city: "qqq", phone: "4", },
  ]
  let fields : Array[(Person) -> String] = [name_of, city_of]
  let pairs = record_pairs(records, fields, 2)
  // 0-1 共享 "alice" 的 n-gram；0-2 共享 "beijing"；1-2 的 name/city 都不共享 → 不在候选里
  @test.assert_eq(pairs.length(), 2)
  @test.assert_eq(pairs[0].0, 0)
  @test.assert_eq(pairs[0].1, 1)
  @test.assert_eq(pairs[1].0, 0)
  @test.assert_eq(pairs[1].1, 2)
  // 3 号记录与谁都不共享 n-gram，一条对都不产生
  let mut has_three = false
  for i = 0; i < pairs.length(); i = i + 1 {
    if pairs[i].0 == 3 || pairs[i].1 == 3 {
      has_three = true
    }
  }
  @test.assert_eq(has_three, false)
}

///|
test "group_records：连通具有传递性，输出按最小下标升序" {
  let records : Array[Int32] = [1, 2, 3, 10]
  // 相差 1 视为相连：1~2、2~3 连成组，但 1 与 3 本身不相连
  let compare = fn(a : Int32, b : Int32) -> Double {
    if (a - b).abs() <= 1 {
      1.0
    } else {
      0.0
    }
  }
  let groups = group_records(records, 1.0, compare)
  @test.assert_eq(groups.length(), 2)
  @test.assert_eq(groups[0].length(), 3)
  @test.assert_eq(groups[0][0], 1)
  @test.assert_eq(groups[0][1], 2)
  @test.assert_eq(groups[0][2], 3)
  @test.assert_eq(groups[1].length(), 1)
  @test.assert_eq(groups[1][0], 10)
  // 1 与 3 本身不相连，靠 2 传递
  @test.assert_eq(compare(1, 3), 0.0)
}

///|
test "group_records：阈值是闭区间，等于阈值即合并" {
  let records : Array[Int32] = [1, 2]
  let compare = fn(_a : Int32, _b : Int32) -> Double { 0.5 }
  @test.assert_eq(group_records(records, 0.5, compare).length(), 1)
  @test.assert_eq(group_records(records, 0.5000001, compare).length(), 2)
  // 空集合与单元素
  let empty : Array[Int32] = []
  @test.assert_eq(group_records(empty, 0.0, compare).length(), 0)
  @test.assert_eq(group_records([7], 1.0, compare).length(), 1)
}

///|
test "group_records_blocked：与全对分组一致（本例无 n-gram 漏检）" {
  let records : Array[Person] = [
    Person::{ name: "alice", city: "beijing", phone: "", },
    Person::{ name: "alice", city: "beijing", phone: "", },
    Person::{ name: "bob", city: "shanghai", phone: "", },
  ]
  let fields : Array[(Person) -> String] = [name_of, city_of]
  let compare = fn(a : Person, b : Person) -> Double {
    match_records(a, b, fields, Metric::Indel, [])
  }
  let full = group_records(records, 0.9, compare)
  let blocked = group_records_blocked(records, fields, 2, 0.9, compare)
  @test.assert_eq(full.length(), blocked.length())
  @test.assert_eq(blocked.length(), 2)
  @test.assert_eq(blocked[0].length(), 2)
  @test.assert_eq(blocked[0][0].name, "alice")
  @test.assert_eq(blocked[0][1].name, "alice")
  @test.assert_eq(blocked[1][0].name, "bob")
}

///|
test "match_records：与 RapidFuzz 分字段加权求和逐值一致" {
  let fields : Array[(Person) -> String] = [name_of, city_of]
  let w31 : Array[Double] = [3.0, 1.0]
  let w11 : Array[Double] = [1.0, 1.0]
  @test.assert_eq(records_cases.length(), records_ref_w31.length())
  @test.assert_eq(records_cases.length(), records_ref_w11.length())
  for i = 0; i < records_cases.length(); i = i + 1 {
    let (name_a, city_a, name_b, city_b) = records_cases[i]
    let a = Person::{ name: name_a, city: city_a, phone: "", }
    let b = Person::{ name: name_b, city: city_b, phone: "", }
    assert_close(
      match_records(a, b, fields, Metric::Indel, w31),
      records_ref_w31[i],
      "权重 3:1 第 \{i} 组",
    )
    assert_close(
      match_records(a, b, fields, Metric::Indel, w11),
      records_ref_w11[i],
      "权重 1:1 第 \{i} 组",
    )
  }
}
