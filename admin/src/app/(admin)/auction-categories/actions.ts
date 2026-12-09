"use server";

import { revalidatePath } from "next/cache";
import { api, attempt, type ActionState } from "@/lib/api";

export async function createAuctionCategory(_: ActionState, formData: FormData): Promise<ActionState> {
  const result = await attempt(
    () =>
      api("/admin/auction-categories", {
        method: "POST",
        body: { name: String(formData.get("name") ?? "").trim() },
      }),
    "Category created.",
  );
  revalidatePath("/auction-categories");
  revalidatePath("/auctions/new");
  revalidatePath("/auctions");
  return result;
}
