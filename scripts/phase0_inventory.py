#!/usr/bin/env python3
# Phase 0 전수 조사 — 화면 파일 인벤토리 CSV 생성 (코드 수정 없음, 읽기 전용)
import re
import csv
import subprocess

def git_route_map():
    """app_router.dart에서 case '/route': ... Screen(...) 매핑을 best-effort로 추출."""
    text = open('lib/core/router/app_router.dart', encoding='utf-8').read()
    # case 'route': 이후 가장 가까운 XxxScreen( 식별자 추출 (근사치)
    routes_by_screen = {}
    for m in re.finditer(r"case '([^']+)':", text):
        route = m.group(1)
        window = text[m.end():m.end()+600]
        sm = re.search(r'(\w*Screen\w*)\s*\(', window)
        if sm:
            routes_by_screen.setdefault(sm.group(1), []).append(route)
    return routes_by_screen

def main():
    screen_files = subprocess.run(
        ['grep', '-rlE', r'class \w*Screen\w* extends (StatefulWidget|StatelessWidget)', 'lib', '--include=*.dart'],
        capture_output=True, text=True
    ).stdout.strip().split('\n')
    screen_files = sorted(f for f in screen_files if f)

    routes_by_screen = git_route_map()

    rows = []
    for f in screen_files:
        try:
            text = open(f, encoding='utf-8').read()
        except Exception:
            continue
        lines = text.count('\n') + 1

        class_match = re.search(r'class (\w*Screen\w*) extends (StatefulWidget|StatelessWidget)', text)
        class_name = class_match.group(1) if class_match else '?'
        routes = ','.join(routes_by_screen.get(class_name, []))

        uses_canvas = 'WrCanvasScaler' in text
        uses_cliprect = 'ClipRect' in text
        # Positioned(top: ... bottom: ...) 동시 사용 근사 탐지
        pos_top_bottom = False
        for pm in re.finditer(r'Positioned\s*\(([^;]{0,400}?)\)\s*,?\s*(?=\n)', text, re.S):
            block = pm.group(1)
            if 'top:' in block and 'bottom:' in block:
                pos_top_bottom = True
                break
        fixed_wh = bool(re.search(r'width:\s*390|height:\s*844|width:\s*343', text))
        has_scroll = bool(re.search(r'SingleChildScrollView|ListView|CustomScrollView|GridView', text))
        has_safearea = 'SafeArea' in text
        textscale_aware = bool(re.search(r'textScaler|textScaleFactor|TextScaler', text))
        has_fittedbox = 'FittedBox' in text
        has_transform_scale = 'Transform.scale' in text

        # 위험도 heuristic
        risk = 0
        if uses_canvas: risk += 3
        if uses_cliprect: risk += 2
        if pos_top_bottom: risk += 2
        if fixed_wh: risk += 2
        if not has_scroll: risk += 1
        if not has_safearea: risk += 1
        if has_fittedbox: risk += 1
        if has_transform_scale: risk += 1
        risk_label = 'HIGH' if risk >= 5 else ('MED' if risk >= 2 else 'LOW')

        # 분류(A/B/C) heuristic: 캔버스/인트로/시네마틱/스플래시 키워드 -> A, 캔버스 없음 -> B
        classification = 'B'
        if uses_canvas or any(k in f for k in ['intro', 'splash', 'cinematic']):
            classification = 'A(추정)'

        rows.append({
            'file': f,
            'route': routes,
            'lines': lines,
            'uses_canvas': uses_canvas,
            'uses_cliprect': uses_cliprect,
            'fixed_top_bottom': pos_top_bottom,
            'fixed_width_height': fixed_wh,
            'has_scroll': has_scroll,
            'has_safearea': has_safearea,
            'textscale_aware': textscale_aware,
            'has_fittedbox': has_fittedbox,
            'has_transform_scale': has_transform_scale,
            'classification_guess': classification,
            'risk': risk_label,
        })

    with open('docs/phase0_screen_inventory.csv', 'w', newline='', encoding='utf-8') as out:
        writer = csv.DictWriter(out, fieldnames=list(rows[0].keys()))
        writer.writeheader()
        writer.writerows(rows)

    print(f"총 화면 파일: {len(rows)}")
    print(f"WrCanvasScaler 사용: {sum(1 for r in rows if r['uses_canvas'])}")
    print(f"ClipRect 사용: {sum(1 for r in rows if r['uses_cliprect'])}")
    print(f"Positioned(top+bottom): {sum(1 for r in rows if r['fixed_top_bottom'])}")
    print(f"고정 width/height(390/844/343): {sum(1 for r in rows if r['fixed_width_height'])}")
    print(f"스크롤 없음: {sum(1 for r in rows if not r['has_scroll'])}")
    print(f"SafeArea 없음: {sum(1 for r in rows if not r['has_safearea'])}")
    print(f"textScale 대응 코드 있음: {sum(1 for r in rows if r['textscale_aware'])}")
    print(f"FittedBox 사용: {sum(1 for r in rows if r['has_fittedbox'])}")
    print(f"Transform.scale 사용: {sum(1 for r in rows if r['has_transform_scale'])}")
    print(f"HIGH 위험: {sum(1 for r in rows if r['risk']=='HIGH')}")
    print(f"MED 위험: {sum(1 for r in rows if r['risk']=='MED')}")
    print(f"LOW 위험: {sum(1 for r in rows if r['risk']=='LOW')}")

if __name__ == '__main__':
    main()
