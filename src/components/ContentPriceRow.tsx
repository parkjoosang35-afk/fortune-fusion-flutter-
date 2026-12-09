"use client";

import { useActionState } from "react";
import { updateContentPrice, type ContentPriceFormState } from "@/app/actions/content-prices";
import type { ContentPriceMeta } from "@/lib/content-price-meta";

interface ContentPriceRowProps {
  meta: ContentPriceMeta;
  policy: { amount: number; dailyLimit: number | null; isActive: boolean } | null;
  canWrite: boolean;
}

const initialState: ContentPriceFormState = {};

export default function ContentPriceRow({ meta, policy, canWrite }: ContentPriceRowProps) {
  const [state, formAction, pending] = useActionState(updateContentPrice, initialState);

  const amount = policy?.amount ?? meta.defaultAmount;
  const dailyLimit = policy?.dailyLimit ?? meta.defaultDailyLimit;
  const isActive = policy?.isActive ?? true;
  const isUnset = policy === null;

  return (
    <tr className="border-b border-slate-200/60 hover:bg-slate-100/40">
      <td className="px-4 py-3">
        <p className="font-medium text-slate-900">{meta.label}</p>
        <p className="mt-0.5 text-xs text-slate-500">{meta.description}</p>
        {isUnset && (
          <span className="mt-1 inline-block rounded-full bg-amber-100 px-2 py-0.5 text-[11px] text-amber-700">
            미등록 — 기본값({meta.defaultAmount}P) 표시 중, 저장 시 생성됨
          </span>
        )}
      </td>
      <td className="px-4 py-3">
        <form action={formAction} className="flex flex-wrap items-center gap-2">
          <input type="hidden" name="sourceType" value={meta.sourceType} />
          <div className="flex items-center gap-1">
            <input
              type="number"
              name="amount"
              defaultValue={amount}
              min={0}
              disabled={!canWrite}
              className="w-24 rounded-lg border border-slate-300 bg-white px-2 py-1 text-sm text-slate-900 outline-none focus:border-indigo-500 disabled:bg-slate-50"
            />
            <span className="text-xs text-slate-500">복주머니</span>
          </div>
          <div className="flex items-center gap-1">
            <input
              type="number"
              name="dailyLimit"
              defaultValue={dailyLimit ?? ""}
              min={0}
              placeholder="무제한"
              disabled={!canWrite}
              className="w-24 rounded-lg border border-slate-300 bg-white px-2 py-1 text-sm text-slate-900 outline-none focus:border-indigo-500 disabled:bg-slate-50"
            />
            <span className="text-xs text-slate-500">1일 한도</span>
          </div>
          <label className="flex items-center gap-1 text-xs text-slate-600">
            <input
              type="checkbox"
              name="isActive"
              defaultChecked={isActive}
              disabled={!canWrite}
              className="accent-indigo-500"
            />
            판매중
          </label>
          {canWrite && (
            <button
              type="submit"
              disabled={pending}
              className="rounded-lg bg-indigo-600 px-3 py-1.5 text-xs font-medium text-white hover:bg-indigo-500 disabled:cursor-not-allowed disabled:opacity-50"
            >
              {pending ? "저장 중..." : "저장"}
            </button>
          )}
          {state.error && <p className="w-full text-xs text-red-700">{state.error}</p>}
          {state.success && <p className="w-full text-xs text-emerald-700">저장되었습니다. 앱은 다음 요청부터 바로 새 가격을 적용합니다.</p>}
        </form>
      </td>
    </tr>
  );
}
