import { prisma } from "@/lib/db";
import { verifyAdminSession } from "@/lib/dal";
import { canAccessMenu, canWriteMenu, canDeleteMenu } from "@/lib/rbac";
import { redirect } from "next/navigation";
import Link from "next/link";
import PouchProductCreateForm from "@/components/PouchProductCreateForm";
import PouchProductRow from "@/components/PouchProductRow";

// [귀인지도 Google Play Billing 실연동 — 2026-11-26] 복주머니 일회성
// 충전상품(pouch_products) 관리 화면. 지금까지 Flutter 앱 코드
// (pouch_pay_catalog.dart)에 하드코딩되어 있던 가격/수량 6종을 이 화면에서
// 즉시 CRUD할 수 있게 한다. 앱은 GET /api/public/pouch/products로 이
// 테이블을 그대로 읽어와 카탈로그를 렌더링한다(앱 재배포 불필요).
// RBAC: 기존 "결제/구독 관리"(payments) 메뉴 코드를 재사용한다.
export const dynamic = "force-dynamic";

export default async function PouchProductsPage() {
  const session = await verifyAdminSession();
  if (!canAccessMenu(session.roleCode, "payments")) {
    redirect("/dashboard");
  }

  const canWrite = canWriteMenu(session.roleCode, "payments");
  const canDelete = canDeleteMenu(session.roleCode, "payments");

  const products = await prisma.pouchProduct.findMany({
    orderBy: [{ isActive: "desc" }, { sortOrder: "asc" }],
  });

  const activeCount = products.filter((p) => p.isActive).length;
  const registeredCount = products.filter((p) => p.googlePlayProductId).length;

  return (
    <div>
      <div className="mb-6">
        <h1 className="text-2xl font-bold text-slate-900">복주머니·결제·쿠폰 — 복주머니 충전상품 관리</h1>
        <p className="mt-1 text-sm text-slate-500">
          복주머니 일회성 충전상품(가격/수량/덤)을 생성, 수정, 삭제(비활성화)합니다. 앱은 이 테이블을
          실시간으로 읽어오므로 여기서 바꾸면 앱 재배포 없이 즉시 반영됩니다.
        </p>
        <nav className="mt-4 flex gap-2 border-b border-slate-200 text-sm">
          <Link href="/payments/list" className="px-3 py-2 text-slate-500 hover:text-slate-900">
            결제 내역
          </Link>
          <Link href="/payments/refunds" className="px-3 py-2 text-slate-500 hover:text-slate-900">
            환불 처리
          </Link>
          <Link href="/payments/plans" className="px-3 py-2 text-slate-500 hover:text-slate-900">
            구독상품 관리
          </Link>
          <span className="border-b-2 border-indigo-500 px-3 py-2 text-slate-900">복주머니 충전상품 관리</span>
          <Link href="/payments/subscriptions" className="px-3 py-2 text-slate-500 hover:text-slate-900">
            구독 현황
          </Link>
          <Link href="/payments/revenue-report" className="px-3 py-2 text-slate-500 hover:text-slate-900">
            매출 리포트
          </Link>
        </nav>
      </div>

      <div className="mb-6 rounded-xl border border-amber-300 bg-amber-50 p-4">
        <p className="text-sm font-semibold text-amber-900">⚠️ Google Play 상품ID 등록 안내</p>
        <p className="mt-1 text-xs text-amber-800">
          아래 상품의 &quot;Google Play 상품ID&quot;는 Play Console &quot;일회성 제품&quot; 화면에서
          등록한 상품 ID와 정확히 일치해야 실제 결제가 연동됩니다. 등록 전까지는 비워두면 되며, 이 경우
          앱에서 해당 상품의 실제 결제 버튼이 비활성화됩니다. 가격은 이 화면과 Play Console 양쪽에
          동일하게 설정해야 합니다(Play Console 금액이 실제 과금 기준입니다).
        </p>
      </div>

      <section className="mb-4 grid grid-cols-2 gap-4 sm:grid-cols-3">
        <div className="rounded-xl border border-slate-200 bg-white p-4">
          <p className="text-xs text-slate-500">전체 상품</p>
          <p className="mt-1 text-2xl font-bold text-slate-900">{products.length}</p>
        </div>
        <div className="rounded-xl border border-slate-200 bg-white p-4">
          <p className="text-xs text-slate-500">활성 상품</p>
          <p className="mt-1 text-2xl font-bold text-emerald-700">{activeCount}</p>
        </div>
        <div className="rounded-xl border border-slate-200 bg-white p-4">
          <p className="text-xs text-slate-500">Google Play 상품ID 등록 완료</p>
          <p className="mt-1 text-2xl font-bold text-indigo-700">{registeredCount}</p>
        </div>
      </section>

      <PouchProductCreateForm canWrite={canWrite} />

      <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white">
        <table className="w-full text-left text-sm">
          <thead className="border-b border-slate-200 text-xs uppercase text-slate-500">
            <tr>
              <th className="px-4 py-3">클라이언트ID</th>
              <th className="px-4 py-3">상품명</th>
              <th className="px-4 py-3">개수</th>
              <th className="px-4 py-3">가격</th>
              <th className="px-4 py-3">정렬</th>
              <th className="px-4 py-3">상태</th>
              <th className="px-4 py-3">Google Play 상품ID</th>
              <th className="px-4 py-3">관리</th>
            </tr>
          </thead>
          <tbody>
            {products.length === 0 && (
              <tr>
                <td colSpan={8} className="px-4 py-10 text-center text-slate-500">
                  등록된 복주머니 충전상품이 없습니다.
                </td>
              </tr>
            )}
            {products.map((p) => (
              <PouchProductRow
                key={p.id}
                product={{
                  id: p.id,
                  clientId: p.clientId,
                  name: p.name,
                  baseAmount: p.baseAmount,
                  bonusAmount: p.bonusAmount,
                  priceKrw: p.priceKrw,
                  tag: p.tag,
                  sortOrder: p.sortOrder,
                  isActive: p.isActive,
                  googlePlayProductId: p.googlePlayProductId,
                }}
                canWrite={canWrite}
                canDelete={canDelete}
              />
            ))}
          </tbody>
        </table>
      </div>

      <p className="mt-4 text-xs text-slate-500">
        삭제 시 실제 레코드는 유지되며 isActive가 false로 전환됩니다(soft delete).
      </p>
    </div>
  );
}
