# 索引精确性：范围、验证与代表性对照

本文档说明 `Index`（n-gram 倒排索引）的**精确性范围**，并给出代表性输入与结果对照。

## 1 精确性承诺

`Index::search` 与 `top_k` 的**候选与分数逐项相同**（容差 `1e-9`），对全部 8 个 metric 成立。
索引只用于**裁剪候选**，不改变结果集。

## 2 距离下界按度量分族

池外候选若能证明「不可能进前 k」就跳过。证明靠**距离下界**换算出的**相似度上界**。
不同度量的距离定义不同，能用的下界也不同：

| Metric | 距离定义 | 归一化分母 | 可用下界 |
|---|---|---|---|
| `Levenshtein` | 插入/删除/替换各 1 | `max(len(a), len(b))` | **长度差** 与 **q-gram 下界** |
| `LCSseq` | `max(len(a), len(b)) - LCS` | `max(len(a), len(b))` | **长度差**（不用 q-gram） |
| `Indel` | `len(a) + len(b) - 2 * LCS` | `len(a) + len(b)` | **长度差**（不用 q-gram） |
| `DamerauLevenshtein` | 再加任意间距对换 | `max(len(a), len(b))` | **长度差** |
| `OSA` | 再加相邻对换 | `max(len(a), len(b))` | **长度差** |
| `Hamming` | 等长时逐位不同的个数 | `len(a)` | 长度不等直接不定义 |
| `Jaro` / `JaroWinkler` | 自带归一化 | — | **无可用下界**，恒为全量扫描 |

### 为什么只有 Levenshtein 能用 q-gram 下界

q-gram 下界是 `(len_query - n + 1) / n)，依据是「一次编辑最多破坏 n 个 n-gram」。
这是**编辑次数**的下界，因此只适用于编辑距离族：

- `DamerauLevenshtein` / `OSA`：一次对换只花 1 次编辑，却会破坏超过 n 个 gram，下界不成立。
- `LCSseq` / `Indel`：**不是编辑距离**，与 Levenshtein 没有单调关系。

`LCSseq` 的具体反例：query `"beac"` 与候选 `"bcec"`（`n=2`，两者无公共 2-gram）：

| 量 | 值 |
|---|---|
| `LCS("beac","bcec")` | 3 |
| `LCSseq` 距离 `max(4,4) - 3` | **1** |
| `Levenshtein` 距离 | **2** |
| q-gram 下界 `(4-2+1)/2` | **1.5** |

LCSseq 距离 `1` **小于** q-gram 下界 `1.5`。若把 q-gram 下界套在 LCSseq 上，
换算出的相似度上界是 `1 - 1.5/4 = 0.625`，而 `"bcec"` 的真实相似度是 `0.75`——
上界过紧，候选被误剪，**漏掉超过阈值的候选**。

因此 `LCSseq` / `Indel` 改用**长度差下界**：`max_len - LCS >= |len(a) - len(b)|`
（因为 `LCS <= min(len(a), len(b))`），该下界始终成立。

## 3 代表性输入与结果对照

### 3.1 输入

```
query    = "beac"                    (4 码点)
n        = 2
choices  = ["bebeceeb", "", "bcec", "", "aa"]
metric   = LCSseq
cutoff   = 0.75
```

### 3.2 关键量

| 量 | 值 |
|---|---|
| `"bcec"` 的 `LCSseq` 距离 | `1` |
| `"bcec"` 的 `Levenshtein` 距离 | `2` |
| 旧实现用的 q-gram 下界 | `1.5` → 相似度上界 `0.625`（**过紧**） |
| `"bcec"` 的真实归一化相似度 | `0.75` |
| 修复后用的长度差下界 | `0` → 相似度上界 `1.0`（**不漏**） |

### 3.3 结果对照

修复前：`Index::search` 返回**空**，`top_k` 返回 `bcec=0.75` → 不一致。
修复后：

```
=== 反例 1 ===
query = 'beac' (len 4)，n = 2，cutoff = 0.75，metric = LCSseq
  'bcec' 的 LCSseq 距离      = 1
  'bcec' 的 Levenshtein 距离  = 2
  真实归一化相似度            = 0.75
  Index::search  = bcec=0.75
  top_k          = bcec=0.75

=== 反例 2：cutoff 逐档对照（index vs top_k）===
  cutoff=0     index=[bcec=0.75, bebeceeb=0.375, aa=0.25]  top_k=[bcec=0.75, bebeceeb=0.375, aa=0.25]  same=true
  cutoff=0.25  index=[bcec=0.75, bebeceeb=0.375, aa=0.25]  top_k=[bcec=0.75, bebeceeb=0.375, aa=0.25]  same=true
  cutoff=0.5   index=[bcec=0.75]  top_k=[bcec=0.75]  same=true
  cutoff=0.75  index=[bcec=0.75]  top_k=[bcec=0.75]  same=true
  cutoff=1     index=[]  top_k=[]  same=true

=== 反例 3：Indel ===
  cutoff=0.75  index=[bcec=0.75]  top_k=[bcec=0.75]  same=true

=== 全 metric × 多 n × 多 cutoff 对照 ===
  checked=480 mismatches=0
```

## 4 验证方式

### 4.1 逐项一致性（`index_wbtest.mbt`）

`Index::search` 与 `top_k` 的候选与分数逐项比对，容差 `1e-9`。覆盖：

- 10 个 metric × `k ∈ {1, 3, 10}` × `cutoff ∈ {0.0, 0.5}` × 多组候选集
  （`Prefix` / `Postfix` 在 0.3.0 加入，见 `length_upper_bound` 的长度差下界注释）
- 回归用例额外覆盖 `cutoff ∈ {0.0, 0.5, 0.75, 1.0}` 与 `n ∈ {2, 3}`，锁住本反例

### 4.2 上界不小于真实值（`index_wbtest.mbt`）

直接断言「上界 >= 真实相似度」。这是上界正确性的**充分**判据——
上界一旦过紧，这条断言立刻变红。覆盖 `LCSseq` / `Indel` 与 `Prefix` / `Postfix` 的成对样本。

### 4.3 随机模糊测试

`checked = 640000`（该轮为 8 个 metric 的统计量），覆盖 8 个 metric × `n ∈ {1,2,3,4}` ×
`cutoff ∈ {0, 0.25, 0.5, 0.75, 0.9}`，`mismatches = 0`。新增的 `Prefix` / `Postfix` 由
`index_wbtest.mbt` 的确定性矩阵与上界断言覆盖，未重跑这轮随机模糊测试。

## 5 已知的能力边界

- **Jaro / JaroWinkler 恒无加速**：这两个度量没有可用的距离下界，池外候选一律补算精确分数，
  等于全量扫描。索引对它们只是多一层判定开销。
- **长度接近时无收益**：query 与候选长度接近时，长度下界排不掉候选，索引与暴力法打平
  甚至更慢（实测中位数 1.03 倍，区间 0.84–1.08）。
- **建表有成本**：`O(N·L)`，索引只在**同一候选集被检索多次**时才划算。
