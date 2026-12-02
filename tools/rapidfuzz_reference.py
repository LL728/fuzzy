"""生成 `rapidfuzz_vectors_wbtest.mbt` 的参考值夹具。

用途：本包的 `_wbtest.mbt` 用这些夹具对拍 RapidFuzz 的 `distance` 与
`normalized_similarity`，容差 1e-9。夹具是生成物，不要手改。

用法（在本项目根目录执行）：

    python tools/rapidfuzz_reference.py

依赖：`pip install rapidfuzz`（当前锁定的参考版本见脚本常量 REFERENCE_VERSION）。
"""

import random
import sys
from pathlib import Path

from rapidfuzz import __version__
from rapidfuzz.distance import (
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
    return "\n".join(lines)


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8")
    target = Path(__file__).resolve().parent.parent / "rapidfuzz_vectors_wbtest.mbt"
    cases = CURATED + random_cases(count=12, seed=20261202)
    target.write_text(render(cases), encoding="utf-8")
    print(f"wrote {target} with {len(cases)} cases (RapidFuzz {REFERENCE_VERSION})")


if __name__ == "__main__":
    main()
