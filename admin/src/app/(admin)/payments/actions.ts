"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { api, ApiError, attempt, type ActionState } from "@/lib/api";

/** Issues the ticket for a captured payment, then shows that payment. */
export async function retryPayment(id: string, _: ActionState): Promise<ActionState> {
  let receiptId: string;
  try {
    ({ receiptId } = await api<{ receiptId: string }>(`/admin/payments/${id}/retry`, { method: "POST" }));
  } catch (error) {
    if (error instanceof ApiError) return { error: error.message };
    throw error;
  }
  revalidatePath("/payments");
  redirect(`/payments?q=${encodeURIComponent(receiptId)}`);
}

export async function refundPayment(id: string, _: ActionState, formData: FormData): Promise<ActionState> {
  const reason = String(formData.get("reason") ?? "").trim();
  const result = await attempt(() => api(`/admin/payments/${id}/refund`, { method: "POST", body: { reason } }), "Refunded.");
  revalidatePath("/payments");
  return result;
}
