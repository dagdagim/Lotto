"use server";

import { revalidatePath } from "next/cache";
import { api, attempt, type ActionState } from "@/lib/api";

/** Credits the member's wallet with the amount that actually arrived. */
export async function approveDeposit(id: string, _: ActionState, formData: FormData): Promise<ActionState> {
  const raw = String(formData.get("amountEtb") ?? "").trim();
  const amountEtb = raw ? Number(raw) : undefined;
  if (amountEtb !== undefined && !(amountEtb > 0)) return { error: "Enter the amount that arrived." };
  const result = await attempt(
    () => api(`/admin/wallet/deposits/${id}/approve`, { method: "POST", body: { amountEtb } }),
    "Approved. The wallet was credited.",
  );
  revalidatePath("/deposits");
  return result;
}

export async function rejectDeposit(id: string, _: ActionState, formData: FormData): Promise<ActionState> {
  const reason = String(formData.get("reason") ?? "").trim();
  const result = await attempt(() => api(`/admin/wallet/deposits/${id}/reject`, { method: "POST", body: { reason } }), "Rejected.");
  revalidatePath("/deposits");
  return result;
}
