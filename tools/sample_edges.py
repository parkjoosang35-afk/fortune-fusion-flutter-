#!/usr/bin/env python3
"""
방 아트 좌/우/하단 가장자리 평균색 측정 + WrC.bg2 대비 diff 계산.

사용법: python3 tools/sample_edges.py <파일_또는_디렉터리> [<추가 파일/디렉터리> ...]

- 좌(L)/우(R)/하단(B) 각각 가장자리 4px 폭(또는 높이)의 평균 RGB를 구한다.
- L-bg2 / R-bg2: WrC.bg2(#12060e)와의 최대 채널 차이.
- L-R: 좌우 대칭성(두 평균색 간 최대 채널 차이).
"""
import sys
import glob
import os
from PIL import Image

BG2 = (0x12, 0x06, 0x0E)  # WrC.bg2


def mean(px):
    n = len(px)
    return tuple(round(sum(c[i] for c in px) / n) for i in range(3))


def diff(c, t):
    return max(abs(c[i] - t[i]) for i in range(3))


def collect_files(args):
    files = []
    for a in args:
        if os.path.isdir(a):
            for ext in ("*.png", "*.jpg", "*.jpeg"):
                files.extend(glob.glob(os.path.join(a, "**", ext), recursive=True))
        elif os.path.isfile(a):
            files.append(a)
    return sorted(set(files))


def main():
    if len(sys.argv) < 2:
        print("사용법: python3 tools/sample_edges.py <파일_또는_디렉터리> [...]")
        sys.exit(1)

    files = collect_files(sys.argv[1:])
    if not files:
        print("대상 파일을 찾지 못했습니다.")
        sys.exit(1)

    k = 4  # 가장자리 4px 폭
    print(f"{'file':40s} {'L':>14s} {'R':>14s} {'B':>14s}  | {'L-bg2':>6s} {'R-bg2':>6s} {'B-bg2':>6s} {'L-R':>5s}")
    for p in files:
        im = Image.open(p).convert("RGB")
        w, h = im.size
        left = mean([im.getpixel((x, y)) for x in range(k) for y in range(0, h, 3)])
        right = mean([im.getpixel((w - 1 - x, y)) for x in range(k) for y in range(0, h, 3)])
        bottom = mean([im.getpixel((x, h - 1 - y)) for x in range(0, w, 3) for y in range(k)])
        print(
            f"{os.path.basename(p):40s} {str(left):>14s} {str(right):>14s} {str(bottom):>14s}  "
            f"| {diff(left, BG2):6d} {diff(right, BG2):6d} {diff(bottom, BG2):6d} {diff(left, right):5d}"
        )


if __name__ == "__main__":
    main()
