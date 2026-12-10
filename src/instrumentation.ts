// [정통종합사주(도완녀) "fetch failed" 버그 수정 — 2026-12]
//
// [버그] Node.js의 전역 fetch()는 내부적으로 undici를 사용하는데, undici의
// 기본 Agent는 headersTimeout/bodyTimeout이 각각 300,000ms(5분)로 고정되어
// 있다. saju-engine-client.ts의 callDowanyeoReport()는 AbortController로
// 10분(600,000ms) 타임아웃을 직접 구현해뒀지만, undici의 내부 기본 타임아웃이
// 그보다 먼저(약 300초 지점) 발동해 "fetch failed"(cause: HeadersTimeoutError)
// 를 던져버린다 — 실측: saju_engine 도완녀 리포트 생성은 ~321초가 걸리는데,
// 301초 시점에 매번 이 내부 타임아웃으로 실패했다(실제 재현 확인됨).
//
// [해결] Next.js의 instrumentation.ts register() 훅(서버 프로세스 시작 시
// 1회만 실행됨 — Next.js 공식 지원 기능)에서 undici.setGlobalDispatcher()로
// 전역 Agent의 headersTimeout/bodyTimeout을 넉넉히(예: 10분) 늘린다. 이렇게
// 하면 Node의 전역 fetch()를 쓰는 모든 코드(callDowanyeoReport 포함)가 이
// Agent 설정을 그대로 물려받는다 — 개별 fetch 호출마다 dispatcher 옵션을
// 넘길 필요가 없다.
//
// [검증 완료] 로컬에서 직접 재현 테스트: setGlobalDispatcher로 짧은
// headersTimeout(500ms)을 주면 2초 걸리는 요청이 정확히 "fetch failed
// Headers Timeout Error"로 실패하고, 긴 타임아웃(600,000ms)을 주면 같은
// 요청이 정상 성공함을 확인했다 — 이 메커니즘이 실제 원인이 맞다.
//
// [엔진 비수정 원칙] saju_engine(Python) 쪽은 전혀 건드리지 않는다 — 이 파일은
// admin_web(Node) 프로세스의 아웃바운드 HTTP 클라이언트 설정일 뿐이다.
export async function register() {
  if (process.env.NEXT_RUNTIME === "nodejs") {
    const { Agent, setGlobalDispatcher } = await import("undici");
    // DOWANYEO_REPORT_TIMEOUT_MS(saju-engine-client.ts)와 동일하거나 그 이상으로
    // 맞춘다 — 그래야 AbortController 타임아웃이 "진짜 최종 가드"로 의미를 갖는다.
    const TIMEOUT_MS = 10 * 60 * 1000; // 10분
    setGlobalDispatcher(
      new Agent({
        headersTimeout: TIMEOUT_MS,
        bodyTimeout: TIMEOUT_MS,
        connectTimeout: 30_000,
      })
    );
    if (process.env.NODE_ENV !== "production") {
      console.log(
        `[instrumentation] undici 전역 dispatcher 타임아웃을 ${TIMEOUT_MS}ms로 설정했습니다 ` +
          `(saju_engine 장시간 응답(dowanyeo-report 등) 처리를 위함).`
      );
    }
  }
}
