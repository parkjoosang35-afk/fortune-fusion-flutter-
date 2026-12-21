// [도완녀 PDF 파이프라인 — TodoWrite #7] render-pdf.ts
// ====================================================================
// [이 파일의 역할] build-report-json.ts가 만든 ReportJson을
// pdf-engine/template/dowanyeo/report.html(Playwright 헤드리스 크로미움)로
// 서버 렌더링해 A4 PDF 바이너리를 만든다. 이 파일은 "리포트 내용"을
// 1바이트도 생성하지 않는다 — report.html/render.js/infographics.js가
// 이미 그리는 방법을 전부 알고 있고(README §6 설계), 이 파일은 그
// 템플릿에 데이터를 주입하고 완료 신호를 기다렸다가 PDF를 뽑아내는
// "실행기(orchestrator)"일 뿐이다.
//
// [포팅 출처 — 발명 없음] /tmp/pdftest/test_render_final.py가 이미 실제
// mock_report.json으로 end-to-end 검증을 마친 Python Playwright 프로토타입이다.
// 아래 로직은 그 파일의 각 단계(요청/대기/검사/PDF 추출 순서와 옵션값)를
// 그대로 TypeScript로 옮긴 것이며, 임의로 단계를 추가/생략하지 않았다.
//
// [report.html/render.js와의 계약 — 직접 파일 읽기로 확인]
//   1) report.html은 window.__REPORT__를 읽는다(boot() 함수, render.js
//      325~346행) — <script id="report-data"> 태그 텍스트 치환 경로는
//      실제로 구현되어 있지 않으므로 반드시 page.addInitScript()로
//      네비게이션 "이전에" window.__REPORT__를 심어야 한다.
//   2) render.js의 run(R)이 render(R) 완료 직후 window.__READY__ = true를
//      세팅한다(348~355행) — 이것은 "DOM 조립(페이지네이션) 완료"만을
//      뜻하므로, 폰트/이미지 로딩 완료는 별도로 document.fonts.ready를
//      기다려야 한다(test_render_final.py와 동일).
//   3) report.html은 ../saju/fonts.css를 참조하고(상대경로), render.js의
//      ART_DIR도 '../saju/art/v3/'이다 — 즉 dowanyeo/와 saju/는 반드시
//      "형제 디렉터리"로 같은 정적 서버 루트 아래 존재해야 한다. 이 파일은
//      pdf-engine/template/ 전체(두 디렉터리를 모두 포함하는 상위 폴더)를
//      정적 서버 루트로 서빙한다.
//
// [file:// 대신 로컬 HTTP 서버를 쓰는 이유] test_render_final.py도
// file://이 아니라 http://localhost:8777/을 썼다(httpserver.log로 확인) —
// Chromium의 file:// 프로토콜은 동일 디렉터리 트리 하위라도 일부 리소스
// 로딩 정책(특히 폰트 @font-face src 상대경로, 또는 CSP 유사 제약)이
// http(s)와 다르게 동작해 실제로 깨지는 사례가 보고되어 있고, 이미 검증된
// 프로토타입의 방식을 그대로 재현하는 것이 "발명 금지" 원칙에 부합한다.
// 외부 패키지(express/serve-handler 등) 없이 Node 내장 http/fs만으로
// 최소 정적 서버를 구현해 포트 0(OS 임의 할당)으로 띄우고 작업 종료 후
// 반드시 close한다.

import { createServer, type Server } from "node:http";
import { readFile } from "node:fs/promises";
import path from "node:path";
import { chromium, type Browser, type ConsoleMessage } from "playwright";
import type { ReportJson } from "./build-report-json";

export class RenderPdfError extends Error {
  constructor(message: string, readonly cause?: unknown) {
    super(message);
    this.name = "RenderPdfError";
  }
}

/** pdf-engine/template/ 아래의 dowanyeo/report.html을 서빙하는 정적 서버
 * 루트. process.cwd() 기준 — bokju-coupon-image-service.ts의 PUBLIC_DIR과
 * 동일 관례(배포 시 디렉터리가 바뀌어도 __dirname이 아닌 cwd 기준으로
 * 고정 경로를 잡는다). */
const TEMPLATE_ROOT = path.join(process.cwd(), "pdf-engine", "template");

const MIME_BY_EXT: Record<string, string> = {
  ".html": "text/html; charset=utf-8",
  ".js": "application/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".woff2": "font/woff2",
  ".jpg": "image/jpeg",
  ".jpeg": "image/jpeg",
  ".png": "image/png",
  ".svg": "image/svg+xml",
};

/** pdf-engine/template/ 디렉터리 트리 밖으로 벗어나는 경로 요청(경로 순회
 * 공격, 예: "/../../etc/passwd")을 차단하는 최소 정적 파일 서버. 외부
 * 라이브러리 없이 Node 내장 http/fs만 사용한다(이 서버는 PDF 렌더 1회당
 * 잠깐 떴다가 즉시 닫히는 임시 서버이며, 외부에 노출되지 않는다 —
 * listen(0, '127.0.0.1')로 루프백 전용 임의 포트만 사용). */
function startStaticServer(): Promise<{ server: Server; port: number }> {
  return new Promise((resolve, reject) => {
    const server = createServer((req, res) => {
      void (async () => {
        try {
          const urlPath = decodeURIComponent((req.url ?? "/").split("?")[0]);
          const relPath = urlPath === "/" ? "/index.html" : urlPath;
          const resolved = path.normalize(path.join(TEMPLATE_ROOT, relPath));
          if (!resolved.startsWith(TEMPLATE_ROOT)) {
            res.writeHead(403);
            res.end("Forbidden");
            return;
          }
          const ext = path.extname(resolved).toLowerCase();
          const contentType = MIME_BY_EXT[ext] ?? "application/octet-stream";
          const data = await readFile(resolved);
          res.writeHead(200, { "Content-Type": contentType, "Content-Length": data.length });
          res.end(data);
        } catch {
          res.writeHead(404);
          res.end("Not Found");
        }
      })();
    });
    server.on("error", reject);
    server.listen(0, "127.0.0.1", () => {
      const addr = server.address();
      if (addr === null || typeof addr === "string") {
        reject(new RenderPdfError("정적 서버 포트 할당 실패(server.address()가 비정상)"));
        return;
      }
      resolve({ server, port: addr.port });
    });
  });
}

function closeServer(server: Server): Promise<void> {
  return new Promise((resolve) => server.close(() => resolve()));
}

export interface RenderPdfResult {
  /** 생성된 A4 PDF 바이너리. */
  pdfBuffer: Buffer;
  /** render.js 실행 중 브라우저 콘솔에 찍힌 error 레벨 메시지(정상 렌더라면
   * 0개여야 한다 — qa-check.ts(TodoWrite #8)가 이 값을 1차 합격 기준으로
   * 사용할 수 있도록 그대로 반환한다. 이 파일 자체는 이 값으로 렌더를
   * 실패시키지 않는다 — "렌더 실행"과 "QA 판정"의 책임을 분리한다). */
  consoleErrors: string[];
  /** 4xx/5xx로 응답한 리소스 URL과 상태 코드(폰트/이미지 누락 등 조용히
   * 묻히기 쉬운 실패를 노출하기 위함). */
  failedResponses: Array<{ url: string; status: number }>;
  /** document.querySelectorAll('.pg').length — 실제로 생성된 페이지 수. */
  numPages: number;
  /** [...document.querySelectorAll('.bd')].filter(bd => bd.scrollHeight >
   * bd.clientHeight + 1).length — README §4 규칙8 "넘치는 페이지 0"을
   * qa-check.ts가 그대로 판정할 수 있도록 test_render_final.py와 동일한
   * 계산식을 포팅했다. */
  overflowPages: number;
  /** cover를 제외한 .pg 중 .bd 자식이 0개인 페이지 수(README §4 규칙8
   * "빈 페이지 0"). cover는 .bd 밖(.art/.ct)에 내용이 들어가는 전용
   * 레이아웃이라 제외한다(test_render_final.py와 동일 판정 기준). */
  emptyPages: number;
  /** #book의 전체 렌더 텍스트(innerText) — qa-check.ts가 한자 0자(README
   * §2 규칙2)/'AI' 0회(README §2 규칙5) 검사를 직접 수행할 수 있도록
   * 원문 그대로 반환한다. */
  bodyText: string;
  /** #toc의 렌더된 innerHTML — 목차 쪽번호가 실제 섹션 시작 페이지와
   * 일치하는지(README §7 "챕터 9개 모두 새 페이지 시작, 목차 쪽 번호와
   * 일치") qa-check.ts가 대조할 수 있도록 반환한다. */
  tocHtml: string;
  /** [...document.fonts].map(f=>({family,weight,status})) — @font-face로
   * 선언된 폰트가 실제로 "loaded" 상태인지(CDN 의존 없이 로컬 woff2가
   * 정상 로드됐는지) qa-check.ts가 검사할 수 있도록 반환한다. */
  fontsLoaded: Array<{ family: string; weight: string; status: string }>;
}

/**
 * ReportJson을 report.html에 주입해 A4 PDF로 렌더링한다.
 *
 * [호출부 책임] 이 함수는 ReportJson을 "계산"하지 않는다 — 호출부가
 * build-report-json.ts의 buildReportJson()으로 이미 만든 값을 그대로
 * 전달해야 한다(§4 원칙: 이 파일은 순수 렌더 실행기).
 */
export async function renderReportToPdf(reportJson: ReportJson): Promise<RenderPdfResult> {
  let server: Server | undefined;
  let browser: Browser | undefined;
  try {
    const started = await startStaticServer();
    server = started.server;
    const port = started.port;

    browser = await chromium.launch();
    // test_render_final.py와 동일한 뷰포트(1000x1200) — report.html의 .pg는
    // CSS에서 고정 794x1123(A4 96dpi)로 그려지므로 뷰포트 크기 자체는
    // 레이아웃에 영향을 주지 않지만, 검증된 프로토타입과 동일 조건을
    // 유지해 "발명 없는 포팅" 원칙을 지킨다.
    const page = await browser.newPage({ viewport: { width: 1000, height: 1200 } });

    const consoleErrors: string[] = [];
    const failedResponses: Array<{ url: string; status: number }> = [];
    page.on("console", (msg: ConsoleMessage) => {
      if (msg.type() === "error") consoleErrors.push(`[${msg.type()}] ${msg.text()}`);
    });
    page.on("response", (res) => {
      if (res.status() >= 400) failedResponses.push({ url: res.url(), status: res.status() });
    });

    // [핵심 계약] 네비게이션 "이전에" window.__REPORT__를 심는다 — render.js의
    // boot()가 DOMContentLoaded(또는 그 이전 readyState)에서 즉시
    // window.__REPORT__를 읽으므로, goto() 이후 evaluate()로 심으면 이미
    // boot()가 "주입 안 됨" 오류 분기를 타 버린 뒤일 수 있다.
    await page.addInitScript((reportData: ReportJson) => {
      (window as unknown as { __REPORT__: ReportJson }).__REPORT__ = reportData;
    }, reportJson);

    await page.goto(`http://127.0.0.1:${port}/dowanyeo/report.html`, { waitUntil: "networkidle" });
    await page.waitForFunction("window.__READY__ === true", { timeout: 15_000 });
    await page.evaluate(() => document.fonts.ready);

    // 아래 5개 evaluate()는 test_render_final.py가 PDF 추출 "이전"에
    // 수행하던 진단 수집과 동일 순서·동일 계산식이다(발명 없는 포팅).
    const numPages = await page.evaluate(() => document.querySelectorAll(".pg").length);
    const overflowPages = await page.evaluate(
      () =>
        [...document.querySelectorAll(".bd")].filter(
          (bd) => bd.scrollHeight > bd.clientHeight + 1
        ).length
    );
    const emptyPages = await page.evaluate(
      () =>
        [...document.querySelectorAll(".pg")].filter((pg) => {
          if (pg.className.includes("cover")) return false;
          const bd = pg.querySelector(".bd");
          return bd !== null && bd.children.length === 0;
        }).length
    );
    const bodyText = await page.evaluate(() => document.getElementById("book")?.innerText ?? "");
    const tocHtml = await page.evaluate(() => document.getElementById("toc")?.innerHTML ?? "");
    const fontsLoaded = await page.evaluate(() =>
      [...document.fonts].map((f) => ({ family: f.family, weight: f.weight, status: f.status }))
    );

    const pdfBuffer = await page.pdf({
      format: "A4",
      printBackground: true,
      margin: { top: "0", bottom: "0", left: "0", right: "0" },
    });

    return {
      pdfBuffer,
      consoleErrors,
      failedResponses,
      numPages,
      overflowPages,
      emptyPages,
      bodyText,
      tocHtml,
      fontsLoaded,
    };
  } catch (e) {
    throw new RenderPdfError(
      `render-pdf.ts PDF 렌더 실패: ${e instanceof Error ? e.message : String(e)}`,
      e
    );
  } finally {
    if (browser) await browser.close().catch(() => undefined);
    if (server) await closeServer(server).catch(() => undefined);
  }
}
