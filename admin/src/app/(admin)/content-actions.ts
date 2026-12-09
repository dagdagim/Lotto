"use server";

import { revalidatePath } from "next/cache";
import { api, attempt, type ActionState } from "@/lib/api";

const text = (fd: FormData, key: string) => String(fd.get(key) ?? "").trim();

// ---------------------------------------------------------------- winners

export async function updateWinner(id: string, _: ActionState, formData: FormData): Promise<ActionState> {
  const body: Record<string, unknown> = {};
  if (formData.has("status")) body.status = text(formData, "status");
  if (formData.has("published")) body.published = text(formData, "published") === "true";
  if (formData.has("winnerDisplayLabel")) body.winnerDisplayLabel = text(formData, "winnerDisplayLabel");
  const result = await attempt(() => api(`/admin/winners/${id}`, { method: "PATCH", body }), "Saved.");
  revalidatePath("/winners");
  return result;
}

// ---------------------------------------------------------------- support

export async function updateSupport(code: string, _: ActionState, formData: FormData): Promise<ActionState> {
  const body: Record<string, string> = { status: text(formData, "status") };
  const reply = text(formData, "adminResponse");
  if (reply) body.adminResponse = reply;
  const result = await attempt(
    () => api(`/admin/support/tickets/${code}`, { method: "PATCH", body }),
    reply ? "Reply sent; the member was notified." : "Status updated.",
  );
  revalidatePath("/support");
  return result;
}

// ---------------------------------------------------------------- faqs

function faqBody(formData: FormData) {
  return {
    question: text(formData, "question"),
    answer: text(formData, "answer"),
    category: text(formData, "category"),
    sortOrder: Number(text(formData, "sortOrder") || 0),
    published: formData.get("published") === "on",
  };
}

export async function createFaq(_: ActionState, formData: FormData): Promise<ActionState> {
  const result = await attempt(() => api("/admin/faqs", { method: "POST", body: faqBody(formData) }), "FAQ added.");
  revalidatePath("/faqs");
  return result;
}

export async function updateFaq(id: string, _: ActionState, formData: FormData): Promise<ActionState> {
  const result = await attempt(() => api(`/admin/faqs/${id}`, { method: "PATCH", body: faqBody(formData) }), "Saved.");
  revalidatePath("/faqs");
  return result;
}

export async function deleteFaq(id: string, _: ActionState): Promise<ActionState> {
  const result = await attempt(() => api(`/admin/faqs/${id}`, { method: "DELETE" }));
  revalidatePath("/faqs");
  return result?.error ? result : undefined;
}

// ---------------------------------------------------------------- broadcast

export async function broadcast(_: ActionState, formData: FormData): Promise<ActionState> {
  let sent = 0;
  const auctionId = text(formData, "auctionId");
  const result = await attempt(async () => {
    const r = await api<{ sent: number }>("/admin/notifications/broadcast", {
      method: "POST",
      body: {
        title: text(formData, "title"),
        body: text(formData, "body"),
        type: text(formData, "type"),
        audience: auctionId ? "auction" : "all",
        ...(auctionId ? { auctionId } : {}),
      },
    });
    sent = r.sent;
  });
  return result?.ok ? { ok: true, message: `Sent to ${sent} member${sent === 1 ? "" : "s"}.` } : result;
}

// ---------------------------------------------------------------- admins

export async function createAdmin(_: ActionState, formData: FormData): Promise<ActionState> {
  const result = await attempt(
    () =>
      api("/admin/admins", {
        method: "POST",
        body: {
          email: text(formData, "email"),
          fullName: text(formData, "fullName"),
          role: text(formData, "role"),
          password: String(formData.get("password") ?? ""),
        },
      }),
    "Admin account created.",
  );
  revalidatePath("/admins");
  return result;
}

export async function updateAdmin(id: string, _: ActionState, formData: FormData): Promise<ActionState> {
  const body: Record<string, unknown> = {};
  if (formData.has("role")) body.role = text(formData, "role");
  if (formData.has("active")) body.active = text(formData, "active") === "true";
  const password = String(formData.get("password") ?? "");
  if (password) body.password = password;
  const result = await attempt(() => api(`/admin/admins/${id}`, { method: "PATCH", body }), "Saved.");
  revalidatePath("/admins");
  return result;
}
