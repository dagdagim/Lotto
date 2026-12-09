"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { api, ApiError, attempt, type ActionState } from "@/lib/api";
import { fromLocalInput } from "@/lib/format";
import type { Auction } from "@/lib/types";

function readAuction(formData: FormData) {
  const str = (k: string) => String(formData.get(k) ?? "").trim();
  const images = JSON.parse(str("images") || "[]") as string[];
  const specs = (JSON.parse(str("specs") || "[]") as { label: string; value: string }[]).filter(
    (s) => s.label.trim() && s.value.trim(),
  );
  const run = str("superRunHours");
  return {
    title: str("title"),
    subtitle: str("subtitle"),
    description: str("description"),
    category: str("category"),
    retailValueEtb: Number(str("retailValueEtb").replace(/,/g, "")),
    ticketPriceEtb: Number(str("ticketPriceEtb")),
    images,
    condition: str("condition"),
    warrantySummary: str("warrantySummary"),
    specs,
    opensAt: fromLocalInput(str("opensAt")),
    closesAt: fromLocalInput(str("closesAt")),
    isFeatured: formData.get("isFeatured") === "on",
    isSuperBid: formData.get("isSuperBid") === "on",
    ...(run ? { superRunMinutes: Math.round(Number(run) * 60) } : {}),
  };
}

export async function createAuction(_: ActionState, formData: FormData): Promise<ActionState> {
  let created: Auction;
  try {
    const body = readAuction(formData);
    if (body.images.length === 0) return { error: "Add at least one product photo." };
    created = await api<Auction>("/admin/auctions", { method: "POST", body: { ...body, mode: formData.get("mode") } });
  } catch (error) {
    if (error instanceof ApiError) return { error: error.message };
    if (error instanceof RangeError) return { error: "Check the opening and closing times." };
    throw error;
  }
  revalidatePath("/auctions");
  redirect(`/auctions/${created.id}`);
}

export async function updateAuction(id: string, locked: boolean, _: ActionState, formData: FormData): Promise<ActionState> {
  const body: Record<string, unknown> = readAuction(formData);
  if (locked) {
    delete body.retailValueEtb;
    delete body.ticketPriceEtb;
    delete body.category;
    delete body.opensAt;
  }
  const result = await attempt(() => api(`/admin/auctions/${id}`, { method: "PATCH", body }), "Changes saved.");
  revalidatePath(`/auctions/${id}`);
  return result;
}

export async function uploadImage(formData: FormData): Promise<{ url?: string; error?: string }> {
  try {
    return await api<{ url: string }>("/admin/uploads", { method: "POST", form: formData });
  } catch (error) {
    if (error instanceof ApiError) return { error: error.message };
    throw error;
  }
}

async function auctionAction(id: string, path: string, body: unknown, success: string) {
  const result = await attempt(() => api(`/admin/auctions/${id}/${path}`, { method: "POST", body }), success);
  revalidatePath(`/auctions/${id}`);
  revalidatePath("/auctions");
  revalidatePath("/super-bids");
  return result;
}

export async function publishAuction(id: string, _: ActionState, formData: FormData) {
  return auctionAction(id, "publish", { mode: formData.get("mode") }, "Published.");
}

export async function closeAuction(id: string, _: ActionState) {
  return auctionAction(id, "close", {}, "Closed and settled.");
}

export async function cancelAuction(id: string, _: ActionState, formData: FormData) {
  return auctionAction(id, "cancel", { reason: String(formData.get("reason") ?? "") }, "Cancelled; tickets refunded.");
}

export async function setFlash(id: string, _: ActionState, formData: FormData) {
  const enabled = formData.get("enabled") === "true";
  const minutes = Number(formData.get("minutes") ?? 45);
  return auctionAction(id, "flash", { enabled, minutes }, enabled ? `Flash on for ${minutes} minutes.` : "Flash ended.");
}

export async function deleteAuction(id: string, _: ActionState): Promise<ActionState> {
  try {
    await api(`/admin/auctions/${id}`, { method: "DELETE" });
  } catch (error) {
    if (error instanceof ApiError) return { error: error.message };
    throw error;
  }
  revalidatePath("/auctions");
  redirect("/auctions");
}
