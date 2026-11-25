"use client";

import { useActionState, useState } from "react";
import {
  updatePouchProduct,
  deletePouchProduct,
  type PouchProductFormState,
} from "@/app/actions/pouch-products";

interface PouchProductRowProps {
  product: {
    id: number;
    clientId: string;
    name: string;
    baseAmount: number;
    bonusAmount: number;
    priceKrw: number;
    tag: string | null;
    sortOrder: number;
    isActive: boolean;
    googlePlayProductId: string | null;
  };
  canWrite: boolean;
  canDelete: boolean;
}

const initialState: PouchProductFormState = {};

export default function PouchProductRow({ product, canWrite, canDelete }: PouchProductRowProps) {
  const [editing, setEditing] = useState(false);
  const [updateState, updateAction, updatePending] = useActionState(updatePouchProduct, initialState);
  const [deleteState, deleteAction, deletePending] = useActionState(deletePouchProduct, initialState);

  if (editing) {
    return (
      <tr className="border-b border-slate-200/60 bg-white/30">
        <td colSpan={8} className="px-4 py-3">
          <form action={updateAction} className="flex flex-wrap items-start gap-2">
            <input type="hidden" name="id" value={product.id} />
            <input
              type="text"
              name="clientId"
              defaultValue={product.clientId}
              className="w-24 rounded-lg border border-slate-300 bg-white px-2 py-1 text-sm text-slate-900 outline-none focus:border-indigo-500"
            />
            <input
              type="text"
              name="name"
              defaultValue={product.name}
              className="w-28 rounded-lg border border-slate-300 bg-white px-2 py-1 text-sm text-slate-900 outline-none focus:border-indigo-500"
            />
            <input
              type="number"
              name="baseAmount"
              defaultValue={product.baseAmount}
              min={1}
              className="w-20 rounded-lg border border-slate-300 bg-white px-2 py-1 text-sm text-slate-900 outline-none focus:border-indigo-500"
            />
            <input
              type="number"
              name="bonusAmount"
              defaultValue={product.bonusAmount}
              min={0}
              className="w-20 rounded-lg border border-slate-300 bg-white px-2 py-1 text-sm text-slate-900 outline-none focus:border-indigo-500"
            />
            <input
              type="number"
              name="priceKrw"
              defaultValue={product.priceKrw}
              min={1}
              className="w-24 rounded-lg border border-slate-300 bg-white px-2 py-1 text-sm text-slate-900 outline-none focus:border-indigo-500"
            />
            <input
              type="text"
              name="tag"
              defaultValue={product.tag ?? ""}
              placeholder="배지"
              className="w-32 rounded-lg border border-slate-300 bg-white px-2 py-1 text-sm text-slate-900 outline-none focus:border-indigo-500"
            />
            <input
              type="number"
              name="sortOrder"
              defaultValue={product.sortOrder}
              min={0}
              className="w-16 rounded-lg border border-slate-300 bg-white px-2 py-1 text-sm text-slate-900 outline-none focus:border-indigo-500"
            />
            <label className="flex items-center gap-1 text-xs text-slate-600">
              <input type="checkbox" name="isActive" defaultChecked={product.isActive} className="accent-indigo-500" />
              활성화
            </label>
            <input
              type="text"
              name="googlePlayProductId"
              defaultValue={product.googlePlayProductId ?? ""}
              placeholder="Google Play 상품ID"
              className="w-44 rounded-lg border border-slate-300 bg-white px-2 py-1 text-sm text-slate-900 outline-none focus:border-indigo-500"
            />
            <button
              type="submit"
              disabled={updatePending}
              className="rounded-lg bg-indigo-600 px-3 py-1.5 text-xs font-medium text-white hover:bg-indigo-500 disabled:opacity-50"
            >
              저장
            </button>
            <button
              type="button"
              onClick={() => setEditing(false)}
              className="rounded-lg border border-slate-300 px-3 py-1.5 text-xs text-slate-600 hover:bg-slate-100"
            >
              취소
            </button>
            {updateState.error && <p className="w-full text-xs text-red-700">{updateState.error}</p>}
          </form>
        </td>
      </tr>
    );
  }

  return (
    <tr className="border-b border-slate-200/60 hover:bg-slate-100/40 align-top">
      <td className="px-4 py-3 font-mono text-xs text-slate-500">{product.clientId}</td>
      <td className="px-4 py-3 text-slate-700">
        {product.name}
        {product.tag && (
          <span className="ml-2 rounded-full bg-amber-100 px-2 py-0.5 text-[11px] text-amber-700">{product.tag}</span>
        )}
      </td>
      <td className="px-4 py-3 text-slate-600">
        {product.baseAmount.toLocaleString()}개
        {product.bonusAmount > 0 && (
          <span className="ml-1 text-xs text-emerald-700">+{product.bonusAmount.toLocaleString()}</span>
        )}
      </td>
      <td className="px-4 py-3 text-slate-700">{product.priceKrw.toLocaleString()}원</td>
      <td className="px-4 py-3 text-slate-500">{product.sortOrder}</td>
      <td className="px-4 py-3">
        <span
          className={`rounded-full px-2 py-0.5 text-xs ${
            product.isActive ? "bg-emerald-100 text-emerald-700" : "bg-white text-slate-500"
          }`}
        >
          {product.isActive ? "활성" : "비활성"}
        </span>
      </td>
      <td className="px-4 py-3">
        {product.googlePlayProductId ? (
          <p className="font-mono text-[11px] text-indigo-700">{product.googlePlayProductId}</p>
        ) : (
          <p className="text-[11px] text-amber-700">미등록(정책준비중)</p>
        )}
      </td>
      <td className="px-4 py-3">
        <div className="flex gap-2">
          {canWrite && (
            <button
              onClick={() => setEditing(true)}
              className="rounded-lg border border-slate-300 px-3 py-1 text-xs text-slate-600 hover:bg-slate-100"
            >
              수정
            </button>
          )}
          {canDelete && (
            <form action={deleteAction}>
              <input type="hidden" name="id" value={product.id} />
              <button
                type="submit"
                disabled={deletePending}
                className="rounded-lg border border-red-300 px-3 py-1 text-xs text-red-700 hover:bg-red-100 disabled:opacity-50"
              >
                삭제
              </button>
            </form>
          )}
        </div>
        {deleteState.error && <p className="mt-1 text-xs text-red-700">{deleteState.error}</p>}
      </td>
    </tr>
  );
}
