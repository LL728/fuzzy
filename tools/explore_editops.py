"""探索 RapidFuzz Levenshtein.editops 的回溯偏好顺序（一次性研究脚本，不是构建依赖）。

目的：本包要实现 editops，需要知道多解时 RapidFuzz 选哪条路径。
方法：自己实现 Levenshtein DP + 若干种回溯偏好，逐一与 RapidFuzz 对拍大量随机用例，
找到命中率 100% 的偏好顺序。
"""

import itertools
import random
import sys

from rapidfuzz.distance import Levenshtein


def dp_matrix(a: str, b: str) -> list[list[int]]:
    n, m = len(a), len(b)
    d = [[0] * (m + 1) for _ in range(n + 1)]
    for i in range(n + 1):
        d[i][0] = i
    for j in range(m + 1):
        d[0][j] = j
    for i in range(1, n + 1):
        for j in range(1, m + 1):
            cost = 0 if a[i - 1] == b[j - 1] else 1
            d[i][j] = min(d[i - 1][j - 1] + cost, d[i - 1][j] + 1, d[i][j - 1] + 1)
    return d


def backtrack(a: str, b: str, d, order) -> list[tuple[str, int, int]]:
    """从 (n,m) 往 (0,0) 回溯，按 `order` 依次尝试 keep/replace/delete/insert。"""
    i, j = len(a), len(b)
    ops: list[tuple[str, int, int]] = []
    while i > 0 or j > 0:
        done = False
        for choice in order:
            if choice == "keep":
                if i > 0 and j > 0 and a[i - 1] == b[j - 1] and d[i][j] == d[i - 1][j - 1]:
                    i, j = i - 1, j - 1
                    done = True
                    break
            elif choice == "replace":
                if i > 0 and j > 0 and a[i - 1] != b[j - 1] and d[i][j] == d[i - 1][j - 1] + 1:
                    ops.append(("replace", i - 1, j - 1))
                    i, j = i - 1, j - 1
                    done = True
                    break
            elif choice == "delete":
                if i > 0 and d[i][j] == d[i - 1][j] + 1:
                    ops.append(("delete", i - 1, j))
                    i, j = i - 1, j
                    done = True
                    break
            elif choice == "insert":
                if j > 0 and d[i][j] == d[i][j - 1] + 1:
                    ops.append(("insert", i, j - 1))
                    j, i = j - 1, i
                    j = j  # noqa: PLW0127
                    done = True
                    break
        if not done:
            raise RuntimeError(f"stuck at {i},{j} for {a!r}->{b!r}")
    ops.reverse()
    return ops


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8")
    rng = random.Random(7)
    cases = [("", ""), ("ab", "ba"), ("CA", "ABC"), ("kitten", "sitting"),
             ("saturday", "sunday"), ("abcdef", "badcfe"), ("你好", "你好吗")]
    alphabet = "abc"
    for _ in range(400):
        a = "".join(rng.choice(alphabet) for _ in range(rng.randint(0, 6)))
        b = "".join(rng.choice(alphabet) for _ in range(rng.randint(0, 6)))
        cases.append((a, b))

    choices = ["keep", "replace", "delete", "insert"]
    results = []
    for perm in itertools.permutations(choices):
        bad = []
        for a, b in cases:
            try:
                got = backtrack(a, b, dp_matrix(a, b), perm)
            except RuntimeError:
                bad.append((a, b, "stuck"))
                continue
            want = [tuple(x) for x in Levenshtein.editops(a, b).as_list()]
            if got != want:
                bad.append((a, b, got, want))
        results.append((len(bad), perm, bad[:2]))
    results.sort(key=lambda x: x[0])
    for count, perm, sample in results[:4]:
        print(count, perm, sample)
    print("cases:", len(cases))


if __name__ == "__main__":
    main()