"""生成 `rapidfuzz_vectors_wbtest.mbt` 与 `fuzz_vectors_wbtest.mbt` 的参考值夹具。

用途：本包的 `_wbtest.mbt` 用这些夹具对拍 RapidFuzz 的 `distance` 与
`normalized_similarity`（以及 `fuzz` 层的三个部分匹配函数）输出，容差 1e-9。
夹具是生成物，不要手改。

用法（在本项目根目录执行）：

    python tools/rapidfuzz_reference.py

依赖：`pip install rapidfuzz`（当前锁定的参考版本见脚本常量 REFERENCE_VERSION）。
"""

import random
import sys
from pathlib import Path

from rapidfuzz import __version__
from rapidfuzz import fuzz, process
from rapidfuzz.distance import (
    Postfix,
    Prefix,
    DamerauLevenshtein,
    Hamming,
    Indel,
    Jaro,
    JaroWinkler,
    LCSseq,
    Levenshtein,
    OSA,
)

REFERENCE_VERSION = __version__

# `cdist` 的查询集与候选集：覆盖空串、大小写、词序、中文与长短悬殊。
CDIST_QUERIES = ["abc", "", "kitten", "你好", "fuzzy was a bear"]
CDIST_CHOICES = ["abc", "abd", "", "sitting", "你好世界", "bear was fuzzy", "xyz"]

# 精心挑选的样例：覆盖空串、完全相同、完全不同、单字符、对换、多步对换、
# 长短悬殊、中文、带重音符号的拉丁字母。
CURATED = [
    ("", ""),
    ("", "abc"),
    ("abc", ""),
    ("abc", "abc"),
    ("abc", "xyz"),
    ("a", "b"),
    ("ab", "ba"),
    ("CA", "ABC"),
    ("kitten", "sitting"),
    ("saturday", "sunday"),
    ("moonshot", "moon"),
    ("MARTHA", "MARHTA"),
    ("DIXON", "DICKSONX"),
    ("abcdxyz", "abcd123"),
    ("abcdefgh", "abcdwxyz"),
    ("你好", "你好吗"),
    ("héllo", "hello"),
]

ALPHABET = "abcdefghij"
UNICODE_SAMPLES = ["你好世界", "模糊匹配", "日本語", "テスト"]


def random_cases(count: int, seed: int) -> list[tuple[str, str]]:
    """生成确定性的随机用例，字母表里加少量中文串。"""
    rng = random.Random(seed)
    cases: list[tuple[str, str]] = []
    for _ in range(count):
        kind = rng.random()
        if kind < 0.15:
            a = rng.choice(UNICODE_SAMPLES)
            b = rng.choice(UNICODE_SAMPLES)
            cases.append((a, b))
            continue
        len_a = rng.randint(0, 12)
        len_b = rng.randint(0, 12)
        a = "".join(rng.choice(ALPHABET) for _ in range(len_a))
        b = "".join(rng.choice(ALPHABET) for _ in range(len_b))
        cases.append((a, b))
    return cases


def moon_string(text: str) -> str:
    """转成 MoonBit 双引号字符串字面量。"""
    escaped = text.replace("\\", "\\\\").replace('"', '\\"')
    return f'"{escaped}"'


def moon_double(value: float) -> str:
    """转成可 round-trip 的 MoonBit Double 字面量。"""
    return repr(float(value))


def distance_and_similarity(module, a: str, b: str) -> tuple[float, float]:
    return float(module.distance(a, b)), float(module.normalized_similarity(a, b))


def hamming_pair(a: str, b: str) -> tuple[str, str]:
    if len(a) != len(b):
        return ("None", "None")
    distance = Hamming.distance(a, b)
    similarity = Hamming.normalized_similarity(a, b)
    return (f"Some({moon_double(distance)})", f"Some({moon_double(similarity)})")


METRICS = [
    ("levenshtein", Levenshtein),
    ("damerau", DamerauLevenshtein),
    ("osa", OSA),
    ("jaro", Jaro),
    ("jaro_winkler", JaroWinkler),
    ("lcsseq", LCSseq),
    ("indel", Indel),
]


def render(cases: list[tuple[str, str]]) -> str:
    lines: list[str] = []
    lines.append("// 自动生成，勿手改。生成命令：python tools/rapidfuzz_reference.py")
    lines.append(f"// 参考实现：RapidFuzz {REFERENCE_VERSION}；容差 1e-9。")
    lines.append("")
    lines.append("///|")
    lines.append("/// 对拍用例：两列分别对应 (a, b)。")
    lines.append("let parity_cases : Array[(String, String)] = [")
    for a, b in cases:
        lines.append(f"  ({moon_string(a)}, {moon_string(b)}),")
    lines.append("]")
    lines.append("")

    for name, module in METRICS:
        lines.append("///|")
        lines.append(f"/// `{module.__name__}` 的 (距离, 归一化相似度) 参考值。")
        lines.append(f"let parity_{name} : Array[(Double, Double)] = [")
        for a, b in cases:
            distance, similarity = distance_and_similarity(module, a, b)
            lines.append(
                f"  ({moon_double(distance)}, {moon_double(similarity)}),"
            )
        lines.append("]")
        lines.append("")

    lines.append("///|")
    lines.append("/// `Hamming` 的 (距离, 归一化相似度) 参考值；长度不等时为 None。")
    lines.append(
        "let parity_hamming : Array[(Option[Double], Option[Double])] = ["
    )
    for a, b in cases:
        distance, similarity = hamming_pair(a, b)
        lines.append(f"  ({distance}, {similarity}),")
    lines.append("]")
    lines.append("")

    for name, module in (("prefix", Prefix), ("postfix", Postfix)):
        lines.append("///|")
        lines.append(
            f"/// `{module.__name__}` 的 (距离, 归一化相似度) 参考值。"
        )
        lines.append(
            "/// 距离 = max(len) - 公共前缀/后缀长度，归一化相似度 = 公共长度 / max(len)。"
        )
        lines.append(f"let parity_{name} : Array[(Double, Double)] = [")
        for a, b in cases:
            lines.append(
                f"  ({moon_double(float(module.distance(a, b)))}, "
                f"{moon_double(float(module.normalized_similarity(a, b)))}),"
            )
        lines.append("]")
        lines.append("")
    return "\n".join(lines)


FUZZ_CURATED = [
    ("", ""),
    ("", "abc"),
    ("abc", ""),
    ("abc", "abc"),
    ("abc", "xyz"),
    ("abc", "xxabcxx"),
    ("abc", "abxcd"),
    ("abc", "xab"),
    ("abc", "abcxx"),
    ("a b c", "c b a"),
    ("  a  b ", "b a"),
    ("a b a", "b a"),
    ("fuzzy wuzzy was a bear", "wuzzy fuzzy was a bear"),
    ("fuzzy was a bear", "fuzzy fuzzy was a bear"),
    ("fuzzy was a bear but not a dog", "fuzzy was a bear"),
    ("fuzzy was a bear but not a dog", "fuzzy was a bear but not a cat"),
    ("one two three", "one two three four five"),
    ("你好 世界", "世界 你好"),
    ("日本語", "テスト 日本語"),
    ("kitten", "sitting"),
    ("moonshot", "moon"),
    ("héllo wörld", "hello world"),
    ("a\tb\tc", "c b a"),
]

FUZZ_TOKENS = ["ab", "abc", "cd", "efg", "hi", "jk", "mn", "opq", "rst"]
FUZZ_CJK = ["你好", "世界", "模糊", "匹配"]


def fuzz_random_cases(count: int, seed: int) -> list[tuple[str, str]]:
    """确定性的随机多词用例：词表里混少量中文，分隔符在空格与制表符之间切换。"""
    rng = random.Random(seed)
    cases: list[tuple[str, str]] = []
    for _ in range(count):
        n1 = rng.randint(0, 4)
        n2 = rng.randint(0, 4)
        tokens_a = [rng.choice(FUZZ_TOKENS) for _ in range(n1)]
        tokens_b = [rng.choice(FUZZ_TOKENS) for _ in range(n2)]
        if rng.random() < 0.2:
            tokens_a.append(rng.choice(FUZZ_CJK))
        if rng.random() < 0.2:
            tokens_b.append(rng.choice(FUZZ_CJK))
        sep = rng.choice([" ", "  ", "\t"])
        cases.append((sep.join(tokens_a), " ".join(tokens_b)))
    return cases


def spec_partial_ratio(a: str, b: str) -> float:
    """与 `fuzz.mbt` 的 `partial_ratio` 同口径：长度恰为 n 的窗口 + 两端截断窗口。"""
    if not a and not b:
        return 1.0
    if not a or not b:
        return 0.0
    short, long = (a, b) if len(a) <= len(b) else (b, a)
    n, m = len(short), len(long)
    best = 0.0
    for i in range(0, m - n + 1):
        best = max(best, float(Indel.normalized_similarity(short, long[i : i + n])))
    for length in range(1, n):
        best = max(best, float(Indel.normalized_similarity(short, long[:length])))
        best = max(best, float(Indel.normalized_similarity(short, long[m - length :])))
    return best


def render_fuzz(cases: list[tuple[str, str]]) -> str:
    lines: list[str] = []
    lines.append("// 自动生成，勿手改。生成命令：python tools/rapidfuzz_reference.py")
    lines.append(f"// 参考实现：RapidFuzz {REFERENCE_VERSION}；容差 1e-9。")
    lines.append("")
    lines.append("///|")
    lines.append("/// 部分匹配对拍用例：两列分别对应 (a, b)。")
    lines.append("let fuzz_cases : Array[(String, String)] = [")
    for a, b in cases:
        lines.append(f"  ({moon_string(a)}, {moon_string(b)}),")
    lines.append("]")
    lines.append("")

    lines.append("///|")
    lines.append("/// `partial_ratio` 的参考值，按本包口径（长度 n 的窗口 + 两端截断窗口）计算。")
    lines.append("let fuzz_partial_expected : Array[Double] = [")
    for a, b in cases:
        lines.append(f"  {moon_double(spec_partial_ratio(a, b))},")
    lines.append("]")
    lines.append("")

    lines.append("///|")
    lines.append("/// `RapidFuzz fuzz.partial_ratio` 的值（0..1），用于断言「本包结果不高于它」。")
    lines.append("let fuzz_partial_rapidfuzz : Array[Double] = [")
    for a, b in cases:
        lines.append(f"  {moon_double(float(fuzz.partial_ratio(a, b)) / 100)},")
    lines.append("]")
    lines.append("")

    lines.append("///|")
    lines.append("/// `RapidFuzz fuzz.token_sort_ratio` 的值（0..1）。")
    lines.append("let fuzz_token_sort_ref : Array[Double] = [")
    for a, b in cases:
        lines.append(f"  {moon_double(float(fuzz.token_sort_ratio(a, b)) / 100)},")
    lines.append("]")
    lines.append("")

    lines.append("///|")
    lines.append("/// `RapidFuzz fuzz.token_set_ratio` 的值（0..1）。")
    lines.append("let fuzz_token_set_ref : Array[Double] = [")
    for a, b in cases:
        lines.append(f"  {moon_double(float(fuzz.token_set_ratio(a, b)) / 100)},")
    lines.append("]")
    lines.append("")

    lines.append("///|")
    lines.append("/// `RapidFuzz fuzz.token_ratio` 的值（0..1）。")
    lines.append("let fuzz_token_ratio_ref : Array[Double] = [")
    for a, b in cases:
        lines.append(f"  {moon_double(float(fuzz.token_ratio(a, b)) / 100)},")
    lines.append("]")
    lines.append("")

    lines.append("///|")
    lines.append("/// `RapidFuzz fuzz.partial_ratio_alignment` 的分数（0..1）。")
    lines.append("/// 本包的 `partial_ratio_alignment` 是它的下界，只断言 `<=`，不断言相等。")
    lines.append("let fuzz_partial_alignment_rapidfuzz : Array[Double] = [")
    for a, b in cases:
        lines.append(
            f"  {moon_double(float(fuzz.partial_ratio_alignment(a, b).score) / 100)},"
        )
    lines.append("]")
    lines.append("")

    lines.append("///|")
    lines.append("/// `RapidFuzz fuzz.WRatio` 的值（0..1）。`len_ratio >= 1.5` 的用例里本包是下界。")
    lines.append("let fuzz_wratio_ref : Array[Double] = [")
    for a, b in cases:
        lines.append(f"  {moon_double(float(fuzz.WRatio(a, b)) / 100)},")
    lines.append("]")
    lines.append("")

    lines.append("///|")
    lines.append("/// `RapidFuzz fuzz.QRatio` 的值（0..1），与 `ratio` 同值、仅双空为 0。")
    lines.append("let fuzz_qratio_ref : Array[Double] = [")
    for a, b in cases:
        lines.append(f"  {moon_double(float(fuzz.QRatio(a, b)) / 100)},")
    lines.append("]")
    lines.append("")

    lines.append("///|")
    lines.append("/// `RapidFuzz process.cdist(queries, choices, scorer=fuzz.ratio) / 100` 的矩阵。")
    lines.append("/// 行对应 `cdist_queries`，列对应 `cdist_choices`。")
    lines.append("let cdist_indel_ref : Array[Array[Double]] = [")
    matrix = process.cdist(CDIST_QUERIES, CDIST_CHOICES, scorer=fuzz.ratio, dtype="float64")
    for row in matrix:
        cells = ", ".join(moon_double(float(value) / 100) for value in row)
        lines.append(f"  [{cells}],")
    lines.append("]")
    lines.append("")
    return "\n".join(lines)


RECORDS_CASES = [
    ("abc", "xyz", "abc", "xyz"),
    ("abc", "xyz", "abd", "xyz"),
    ("abc", "xyz", "abc", "xyw"),
    ("kitten", "beijing", "sitting", "beijing"),
    ("fuzzy was a bear", "nanning", "bear was fuzzy", "nanjing"),
    ("你好世界", "南宁", "你好", "南宁"),
    ("", "xyz", "abc", "xyz"),
    ("abc", "", "abc", "xyz"),
    ("", "", "abc", "xyz"),
    ("a", "b", "c", "d"),
    ("alice", "new york", "alise", "new york city"),
    ("bob", "paris", "robert", "paris"),
]

RECORDS_WEIGHTS = [3.0, 1.0]


def records_score(case: tuple[str, str, str, str], weights: list[float]) -> float:
    name_a, city_a, name_b, city_b = case
    total = sum(weights)
    score = 0.0
    for left, right, weight in (
        (name_a, name_b, weights[0]),
        (city_a, city_b, weights[1]),
    ):
        # 字段缺失按 0 计，但权重仍留在分母里（与本包 match_records 的语义一致）
        if not left or not right:
            continue
        score += weight * float(fuzz.ratio(left, right)) / 100
    return score / total


def render_records(cases: list[tuple[str, str, str, str]]) -> str:
    lines: list[str] = []
    lines.append("// 自动生成，勿手改。生成命令：python tools/rapidfuzz_reference.py")
    lines.append(f"// 参考实现：RapidFuzz {REFERENCE_VERSION}；容差 1e-9。")
    lines.append("")
    lines.append("///|")
    lines.append("/// `match_records` 对拍用例：(name_a, city_a, name_b, city_b)。")
    lines.append("let records_cases : Array[(String, String, String, String)] = [")
    for name_a, city_a, name_b, city_b in cases:
        lines.append(
            f"  ({moon_string(name_a)}, {moon_string(city_a)}, "
            f"{moon_string(name_b)}, {moon_string(city_b)}),"
        )
    lines.append("]")
    lines.append("")
    for label, weights in (
        ("records_ref_w31", [3.0, 1.0]),
        ("records_ref_w11", [1.0, 1.0]),
    ):
        lines.append("///|")
        lines.append(f"/// 权重 {weights} 下按字段加权求和的参考值（`fuzz.ratio` 分字段后加权）。")
        lines.append(f"let {label} : Array[Double] = [")
        for case in cases:
            lines.append(f"  {moon_double(records_score(case, weights))},")
        lines.append("]")
        lines.append("")
    return "\n".join(lines)


WEIGHT_TRIPLES = [
    (1, 1, 1),
    (1, 1, 2),
    (2, 1, 1),
    (1, 2, 3),
    (3, 2, 1),
    (1, 1, 5),
]


def render_weighted(cases: list[tuple[str, str]]) -> str:
    lines: list[str] = []
    lines.append("// 自动生成，勿手改。生成命令：python tools/rapidfuzz_reference.py")
    lines.append(f"// 参考实现：RapidFuzz {REFERENCE_VERSION}；容差 1e-9。")
    lines.append("")
    lines.append("///|")
    lines.append("/// 加权 Levenshtein 的用例，与 `rapidfuzz_vectors_wbtest.mbt` 共用同一批字符串。")
    lines.append("let weighted_cases : Array[(String, String)] = [")
    for a, b in cases:
        lines.append(f"  ({moon_string(a)}, {moon_string(b)}),")
    lines.append("]")
    lines.append("")
    lines.append("///|")
    lines.append("/// 权重三元组 `(insert, delete, replace)`，与 `weighted_ref` 的行一一对应。")
    lines.append(
        "let weighted_triples : Array[(Int32, Int32, Int32)] = ["
    )
    for ins, delete, sub in WEIGHT_TRIPLES:
        lines.append(f"  ({ins}, {delete}, {sub}),")
    lines.append("]")
    lines.append("")
    lines.append("///|")
    lines.append("/// `rapidfuzz.distance.Levenshtein.distance(..., weights=(ins, del, sub))` 的参考值。")
    lines.append("/// 外层下标对应 `weighted_triples`，内层对应 `weighted_cases`。")
    lines.append("let weighted_ref : Array[Array[Int32]] = [")
    for ins, delete, sub in WEIGHT_TRIPLES:
        cells = ", ".join(
            str(int(Levenshtein.distance(a, b, weights=(ins, delete, sub))))
            for a, b in cases
        )
        lines.append(f"  [{cells}],")
    lines.append("]")
    lines.append("")
    return "\n".join(lines)


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8")
    root = Path(__file__).resolve().parent.parent
    target = root / "rapidfuzz_vectors_wbtest.mbt"
    cases = CURATED + random_cases(count=12, seed=20261202)
    target.write_text(render(cases), encoding="utf-8")
    print(f"wrote {target} with {len(cases)} cases (RapidFuzz {REFERENCE_VERSION})")

    fuzz_target = root / "fuzz_vectors_wbtest.mbt"
    fuzz_cases = FUZZ_CURATED + fuzz_random_cases(count=24, seed=20261203)
    fuzz_target.write_text(render_fuzz(fuzz_cases), encoding="utf-8")
    print(f"wrote {fuzz_target} with {len(fuzz_cases)} cases (RapidFuzz {REFERENCE_VERSION})")

    records_target = root / "records_vectors_wbtest.mbt"
    records_target.write_text(render_records(RECORDS_CASES), encoding="utf-8")
    print(f"wrote {records_target} with {len(RECORDS_CASES)} cases (RapidFuzz {REFERENCE_VERSION})")

    weighted_target = root / "weighted_vectors_wbtest.mbt"
    weighted_target.write_text(render_weighted(cases), encoding="utf-8")
    print(
        f"wrote {weighted_target} with {len(cases)} cases x {len(WEIGHT_TRIPLES)} weight triples "
        f"(RapidFuzz {REFERENCE_VERSION})"
    )


if __name__ == "__main__":
    main()





