"use server";

// [귀인지도 Google Play Billing 실연동 — 2026-11-26] 복주머니 일회성
// 충전상품(pouch_products) CRUD Server Actions.
// RBAC: 기존 "결제/구독 관리"(payments) 메뉴 코드를 그대로 재사용한다
// (복주머니 충전상품도 결제 카탈로그의 일부이므로 별도 메뉴코드를 새로
// 만들지 않음 — subscription-plans.ts와 동일 패턴).
import { z } from "zod";
import { revalidatePath } from "next/cache";
import { prisma } from "@/lib/db";
import { verifyAdminSession } from "@/lib/dal";
import { canWriteMenu, canDeleteMenu } from "@/lib/rbac";

function canWritePouchProducts(roleCode: string): boolean {
  return canWriteMenu(roleCode, "payments");
}

function canDeletePouchProducts(roleCode: string): boolean {
  return canDeleteMenu(roleCode, "payments");
}

export interface PouchProductFormState {
  error?: string;
  success?: boolean;
}

const REVALIDATE_PATH = "/payments/pouch-products";

const PouchProductSchema = z.object({
  clientId: z
    .string()
    .min(1, "클라이언트 ID는 필수입니다.")
    .regex(/^[a-z0-9_]+$/, "클라이언트 ID는 영소문자/숫자/언더스코어만 가능합니다."),
  name: z.string().min(1, "상품명은 필수 입력입니다."),
  baseAmount: z.coerce.number().int().min(1, "기본 개수는 1 이상이어야 합니다."),
  bonusAmount: z.coerce.number().int().min(0, "덤 개수는 0 이상이어야 합니다."),
  priceKrw: z.coerce.number().int().min(1, "가격은 1원 이상이어야 합니다."),
  tag: z.string().optional(),
  sortOrder: z.coerce.number().int().min(0),
  isActive: z.coerce.boolean(),
  googlePlayProductId: z.string().optional(),
});

function normalizeOptional(v: string | undefined): string | null {
  const t = v?.trim();
  return t && t.length > 0 ? t : null;
}

// ── 생성 ──
export async function createPouchProduct(
  _prevState: PouchProductFormState,
  formData: FormData
): Promise<PouchProductFormState> {
  const session = await verifyAdminSession();
  if (!canWritePouchProducts(session.roleCode)) {
    return { error: "이 작업을 수행할 권한이 없습니다." };
  }

  const parsed = PouchProductSchema.safeParse({
    clientId: formData.get("clientId"),
    name: formData.get("name"),
    baseAmount: formData.get("baseAmount"),
    bonusAmount: formData.get("bonusAmount") || 0,
    priceKrw: formData.get("priceKrw"),
    tag: formData.get("tag") ?? undefined,
    sortOrder: formData.get("sortOrder") || 0,
    isActive: formData.get("isActive") === "on",
    googlePlayProductId: formData.get("googlePlayProductId") ?? undefined,
  });
  if (!parsed.success) {
    return { error: parsed.error.issues[0]?.message ?? "입력값이 올바르지 않습니다." };
  }
  const { clientId, name, baseAmount, bonusAmount, priceKrw, tag, sortOrder, isActive, googlePlayProductId } =
    parsed.data;

  const dupClientId = await prisma.pouchProduct.findUnique({ where: { clientId } });
  if (dupClientId) {
    return { error: "이미 존재하는 클라이언트 ID입니다." };
  }
  const gpid = normalizeOptional(googlePlayProductId);
  if (gpid) {
    const dupGpid = await prisma.pouchProduct.findUnique({ where: { googlePlayProductId: gpid } });
    if (dupGpid) {
      return { error: "이미 다른 상품에 등록된 Google Play 상품 ID입니다." };
    }
  }

  const created = await prisma.pouchProduct.create({
    data: {
      clientId,
      name,
      baseAmount,
      bonusAmount,
      priceKrw,
      tag: normalizeOptional(tag),
      sortOrder,
      isActive,
      googlePlayProductId: gpid,
      createdBy: session.email,
      updatedBy: session.email,
    },
  });

  await prisma.operationLog.create({
    data: {
      actorType: "admin",
      actorId: session.adminUserId,
      action: "create",
      targetType: "pouch_product",
      targetId: created.id,
      before: null,
      after: JSON.stringify({ clientId, name, baseAmount, bonusAmount, priceKrw, isActive, googlePlayProductId: gpid }),
    },
  });

  revalidatePath(REVALIDATE_PATH);
  return { success: true };
}

// ── 수정 ──
const UpdatePouchProductSchema = PouchProductSchema.extend({ id: z.coerce.number().int().positive() });

export async function updatePouchProduct(
  _prevState: PouchProductFormState,
  formData: FormData
): Promise<PouchProductFormState> {
  const session = await verifyAdminSession();
  if (!canWritePouchProducts(session.roleCode)) {
    return { error: "이 작업을 수행할 권한이 없습니다." };
  }

  const parsed = UpdatePouchProductSchema.safeParse({
    id: formData.get("id"),
    clientId: formData.get("clientId"),
    name: formData.get("name"),
    baseAmount: formData.get("baseAmount"),
    bonusAmount: formData.get("bonusAmount") || 0,
    priceKrw: formData.get("priceKrw"),
    tag: formData.get("tag") ?? undefined,
    sortOrder: formData.get("sortOrder") || 0,
    isActive: formData.get("isActive") === "on",
    googlePlayProductId: formData.get("googlePlayProductId") ?? undefined,
  });
  if (!parsed.success) {
    return { error: parsed.error.issues[0]?.message ?? "입력값이 올바르지 않습니다." };
  }
  const { id, clientId, name, baseAmount, bonusAmount, priceKrw, tag, sortOrder, isActive, googlePlayProductId } =
    parsed.data;

  const before = await prisma.pouchProduct.findUnique({ where: { id } });
  if (!before) {
    return { error: "존재하지 않는 상품입니다." };
  }

  const dupClientId = await prisma.pouchProduct.findFirst({ where: { clientId, NOT: { id } } });
  if (dupClientId) {
    return { error: "이미 존재하는 클라이언트 ID입니다." };
  }
  const gpid = normalizeOptional(googlePlayProductId);
  if (gpid) {
    const dupGpid = await prisma.pouchProduct.findFirst({
      where: { googlePlayProductId: gpid, NOT: { id } },
    });
    if (dupGpid) {
      return { error: "이미 다른 상품에 등록된 Google Play 상품 ID입니다." };
    }
  }

  await prisma.pouchProduct.update({
    where: { id },
    data: {
      clientId,
      name,
      baseAmount,
      bonusAmount,
      priceKrw,
      tag: normalizeOptional(tag),
      sortOrder,
      isActive,
      googlePlayProductId: gpid,
      updatedBy: session.email,
    },
  });

  await prisma.operationLog.create({
    data: {
      actorType: "admin",
      actorId: session.adminUserId,
      action: "update",
      targetType: "pouch_product",
      targetId: id,
      before: JSON.stringify({
        clientId: before.clientId,
        name: before.name,
        baseAmount: before.baseAmount,
        bonusAmount: before.bonusAmount,
        priceKrw: before.priceKrw,
        isActive: before.isActive,
        googlePlayProductId: before.googlePlayProductId,
      }),
      after: JSON.stringify({ clientId, name, baseAmount, bonusAmount, priceKrw, isActive, googlePlayProductId: gpid }),
    },
  });

  revalidatePath(REVALIDATE_PATH);
  return { success: true };
}

// ── 삭제 (soft delete, super_admin 전용) ──
const DeletePouchProductSchema = z.object({ id: z.coerce.number().int().positive() });

export async function deletePouchProduct(
  _prevState: PouchProductFormState,
  formData: FormData
): Promise<PouchProductFormState> {
  const session = await verifyAdminSession();
  if (!canDeletePouchProducts(session.roleCode)) {
    return { error: "삭제 권한은 super_admin만 보유합니다." };
  }

  const parsed = DeletePouchProductSchema.safeParse({ id: formData.get("id") });
  if (!parsed.success) {
    return { error: "입력값이 올바르지 않습니다." };
  }
  const { id } = parsed.data;

  const before = await prisma.pouchProduct.findUnique({ where: { id } });
  if (!before) {
    return { error: "존재하지 않는 상품입니다." };
  }

  await prisma.pouchProduct.update({
    where: { id },
    data: { deletedAt: new Date(), isActive: false, updatedBy: session.email },
  });

  await prisma.operationLog.create({
    data: {
      actorType: "admin",
      actorId: session.adminUserId,
      action: "delete",
      targetType: "pouch_product",
      targetId: id,
      before: JSON.stringify({ clientId: before.clientId, name: before.name, isActive: before.isActive }),
      after: JSON.stringify({ isActive: false, deleted: true }),
    },
  });

  revalidatePath(REVALIDATE_PATH);
  return { success: true };
}
