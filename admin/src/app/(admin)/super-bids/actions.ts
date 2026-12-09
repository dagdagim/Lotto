"use server";

import { revalidatePath } from "next/cache";
import { api, attempt, type ActionState } from "@/lib/api";

export async function reorderQueue(_: ActionState, formData: FormData): Promise<ActionState> {
  const ids = String(formData.get("ids") ?? "").split(",").filter(Boolean);
  const result = await attempt(() => api("/admin/super-bids/reorder", { method: "POST", body: { ids } }));
  revalidatePath("/super-bids");
  return result?.error ? result : undefined;
}
