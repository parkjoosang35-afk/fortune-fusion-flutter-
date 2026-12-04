#!/usr/bin/env python3
"""
room_scene.dart의 실제 렌더링 파라미터
(`Image.asset(roomImg, width: 390, height: 844, fit: BoxFit.cover,
alignment: Alignment(0, -.2))`)를 그대로 시뮬레이션해, 390x844 캔버스
안에서 "실제로 보이는" 좌/우/하단 경계색을 측정한다.

캔버스 종횡비(390:800≈390:844)는 기기와 무관하게 고정이므로(폰이든
폴드든 WrCanvasScaler가 같은 비율로만 스케일), 이 크롭 시뮬레이션은
한 번만 해도 모든 기기에 적용된다 — tools/sample_edges.py(원본
이미지 가장자리 측정)와 달리 이 스크립트가 "실제 화면에 보이는" 색에
더 가깝다.

사용법: python3 tools/cover_crop_edges.py
"""
from PIL import Image
import os

BG2 = (0x12, 0x06, 0x0E)  # WrC.bg2

def diff(c, t):
    return max(abs(c[i]-t[i]) for i in range(3))

def mean(px):
    n = len(px)
    return tuple(round(sum(c[i] for c in px)/n) for i in range(3))

def cover_crop_box(img_w, img_h, target_w, target_h, ax, ay):
    """Flutter BoxFit.cover + Alignment(ax,ay) 의미대로 원본 이미지에서
    실제로 보이는 영역(box, 원본 좌표계)을 계산한다."""
    s = max(target_w / img_w, target_h / img_h)
    nw, nh = img_w * s, img_h * s
    left_crop_total = nw - target_w
    top_crop_total = nh - target_h
    offset_x = left_crop_total * (ax + 1) / 2
    offset_y = top_crop_total * (ay + 1) / 2
    box = (offset_x / s, offset_y / s, (offset_x + target_w) / s, (offset_y + target_h) / s)
    return box

files = [
    "assets/wishroom/room-empty.jpg",
    "assets/wishroom/rooms/room-free.jpg",
    "assets/wishroom/rooms/room-god.jpg",
    "assets/wishroom/rooms/room-buddha.jpg",
    "assets/wishroom/rooms/room-shaman.jpg",
]

k = 4
print(f"{'file':28s} {'L(crop)':>14s} {'R(crop)':>14s} {'B(crop)':>14s} | {'L-bg2':>6s} {'R-bg2':>6s} {'B-bg2':>6s} {'L-R':>5s}")
for p in files:
    im = Image.open(p).convert("RGB")
    w, h = im.size
    box = cover_crop_box(w, h, 390, 844, 0, -0.2)
    cropped = im.resize((390, 844), Image.LANCZOS, box=box)
    cw, ch = cropped.size
    left = mean([cropped.getpixel((x, y)) for x in range(k) for y in range(0, ch, 3)])
    right = mean([cropped.getpixel((cw-1-x, y)) for x in range(k) for y in range(0, ch, 3)])
    bottom = mean([cropped.getpixel((x, ch-1-y)) for x in range(0, cw, 3) for y in range(k)])
    print(f"{os.path.basename(p):28s} {str(left):>14s} {str(right):>14s} {str(bottom):>14s} | "
          f"{diff(left,BG2):6d} {diff(right,BG2):6d} {diff(bottom,BG2):6d} {diff(left,right):5d}")
