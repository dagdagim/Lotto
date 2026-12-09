"use server";

import { revalidatePath } from "next/cache";
import { api, attempt, type ActionState } from "@/lib/api";

export async function updateUser(id: string, _: ActionState, formData: FormData): Promise<ActionState> {
  const body: Record<string, string> = {};
  for (const key of ["status", "kycStatus"]) {
    const value = formData.get(key);
    if (typeof value === "string" && value) body[key] = value;
  }
  const result = await attempt(() => api(`/admin/users/${id}`, { method: "PATCH", body }), "Saved.");
  revalidatePath(`/users/${id}`);
  revalidatePath("/users");
  return result;
}
