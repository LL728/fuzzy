"""复测 `partial_ratio` 与 RapidFuzz `fuzz.partial_ratio` 的差异。

口径与 `fuzz.mbt` 一致（见 `tools/rapidfuzz_reference.py` 的 `spec_partial_ratio`）：
长串上长度恰为 n 的全部窗口 + 两端长度 1..n-1 的截断窗口，取 Indel 归一化相似度最大值。

用法：`python tools/partial_ratio_probe.py [组数] [seed]`，默认 426 组、seed 20261204。
输出三行：组数、不一致组数、以及「本包 > RapidFuzz」的组数（应为 0）。
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from rapidfuzz import fuzz  # noqa: E402

from rapidfuzz_reference import fuzz_random_cases, spec_partial_ratio  # noqa: E402


def main() -> None:
    count = int(sys.argv[1]) if len(sys.argv) > 1 else 426
    seed = int(sys.argv[2]) if len(sys.argv) > 2 else 20261204
    cases = fuzz_random_cases(count, seed)
    mismatches = 0
    ours_higher = 0
    total_gap = 0.0
    for a, b in cases:
        ours = spec_partial_ratio(a, b)
        # RapidFuzz 的 fuzz.* 返回 0..100，本包是 0..1，这里统一到 0..1 再比
        theirs = float(fuzz.partial_ratio(a, b)) / 100
        if abs(ours - theirs) > 1e-9:
            mismatches += 1
            total_gap += theirs - ours
        if ours > theirs + 1e-9:
            ours_higher += 1
    print(f"cases={len(cases)} seed={seed}")
    print(f"mismatches={mismatches} ({mismatches / len(cases) * 100:.1f}%)")
    print(f"ours_higher_than_rapidfuzz={ours_higher}")
    print(f"gap_sum={total_gap:.6f}")


if __name__ == "__main__":
    main()
