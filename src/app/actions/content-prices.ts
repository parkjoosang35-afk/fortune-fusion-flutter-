"use server";

// 콘텐츠 이용료(복주머니) 관리 Server Actions.
// [배경] 사용자 요구: "콘텐츠 이용 시 모든 메뉴의 복주머니 가격을 관리자에서
// 바꿀 수 있는 폼을 하나 만들어달라". 값 저장소는 기존 point_policies 테이블을
// 그대로 쓰되(새 테이블 금지 원칙), content-price-meta.ts 화이트리스트에 등록된
// 항목만 대상으로 "금액"만 간단히 수정하는 전용 액션을 제공한다(범용
// point-policies.ts CRUD와 달리 source_type 변경/신규 임의 생성은 막아
// 화이트리스트 밖 오타 생성을 방지한다).
import { z } from "zod";
import { revalidatePath } from "next/cache";
import { prisma } from "@/lib/db";
import { verifyAdminSession } from "@/lib/dal";
import { canWriteMenu } from "@/lib/rbac";
import { CONTENT_PRICE_META, findContentPriceMeta } from "@/lib/content-price-meta";

function canWriteReward(roleCode: string): boolean {
  return canWriteMenu(roleCode, "reward");
}

export interface ContentPriceFormState {
  error?: string;
  success?: boolean;
}

const UpdateSchema = z.object({
  sourceType: z.string().min(1),
  amount: z.coerce.number().int().min(0, "0 이상의 값을 입력해주세요."),
  dailyLimit: z.coerce.number().int().min(0).optional().nullable(),
  isActive: z.coerce.boolean().optional().default(true),
});

// ── 금액 수정(없으면 생성) ──
// 화이트리스트(CONTENT_PRICE_META)에 등록된 sourceType만 허용한다.
export async function updateContentPrice(
  _prevState: ContentPriceFormState,
  formData: FormData,
): Promise<ContentPriceFormState> {
  const session = await verifyAdminSession();
  if (!canWriteReward(session.roleCode)) {
    return { error: "이 작업을 수행할 권한이 없습니다." };
  }

  const dailyLimitRaw = formData.get("dailyLimit");
  const parsed = UpdateSchema.safeParse({
    sourceType: formData.get("sourceType"),
    amount: formData.get("amount"),
    dailyLimit: dailyLimitRaw === "" ? null : dailyLimitRaw,
    isActive: formData.get("isActive") === "on" || formData.get("isActive") === "true",
  });
  if (!parsed.success) {
    return { error: parsed.error.issues[0]?.message ?? "입력값이 올바르지 않습니다." };
  }

  const meta = findContentPriceMeta(parsed.data.sourceType);
  if (!meta) {
    return { error: "등록되지 않은 콘텐츠입니다(content-price-meta.ts 확인 필요)." };
  }

  const existing = await prisma.pointPolicy.findUnique({
    where: { sourceType: parsed.data.sourceType },
  });

  const data = {
    amount: parsed.data.amount,
    dailyLimit: parsed.data.dailyLimit ?? null,
    isActive: parsed.data.isActive,
  };

  if (existing) {
    const after = await prisma.pointPolicy.update({
      where: { sourceType: parsed.data.sourceType },
      data: { ...data, updatedBy: session.email },
    });
    await prisma.operationLog.create({
      data: {
        actorType: "admin",
        actorId: session.adminUserId,
        action: "update",
        targetType: "point_policy",
        targetId: after.id,
        before: JSON.stringify({
          amount: existing.amount,
          dailyLimit: existing.dailyLimit,
          isActive: existing.isActive,
        }),
        after: JSON.stringify(data),
      },
    });
  } else {
    const created = await prisma.pointPolicy.create({
      data: {
        sourceType: parsed.data.sourceType,
        ...data,
        createdBy: session.email,
        updatedBy: session.email,
      },
    });
    await prisma.operationLog.create({
      data: {
        actorType: "admin",
        actorId: session.adminUserId,
        action: "create",
        targetType: "point_policy",
        targetId: created.id,
        before: null,
        after: JSON.stringify({ sourceType: parsed.data.sourceType, ...data }),
      },
    });
  }

  revalidatePath("/reward/policies");
  return { success: true };
}

// ── 화이트리스트 중 아직 point_policies에 없는 항목을 기본값으로 일괄 생성 ──
// (신규 기능 추가 직후 "콘텐츠 이용료" 섹션에 바로 행이 보이도록 하는 초기화용)
export async function ensureContentPricesSeeded(): Promise<void> {
  const session = await verifyAdminSession();
  if (!canWriteReward(session.roleCode)) return;

  for (const meta of CONTENT_PRICE_META) {
    const existing = await prisma.pointPolicy.findUnique({ where: { sourceType: meta.sourceType } });
    if (existing) continue;
    const created = await prisma.pointPolicy.create({
      data: {
        sourceType: meta.sourceType,
        amount: meta.defaultAmount,
        dailyLimit: meta.defaultDailyLimit,
        isActive: true,
        createdBy: "system_content_price_init",
        updatedBy: "system_content_price_init",
      },
    });
    await prisma.operationLog.create({
      data: {
        actorType: "admin",
        actorId: session.adminUserId,
        action: "create",
        targetType: "point_policy",
        targetId: created.id,
        before: null,
        after: JSON.stringify({ sourceType: meta.sourceType, amount: meta.defaultAmount }),
      },
    });
  }
  revalidatePath("/reward/policies");
}
