"use server";

import { redirect } from "next/navigation";
import { api, ApiError, type ActionState } from "@/lib/api";
import { clearSession, setSession } from "@/lib/session";

export async function login(_: ActionState, formData: FormData): Promise<ActionState> {
  const email = String(formData.get("email") ?? "").trim();
  const password = String(formData.get("password") ?? "");
  const next = String(formData.get("next") ?? "/");
  if (!email || !password) return { error: "Enter your email and password." };
  try {
    const result = await api<{ accessToken: string; expiresIn: number }>("/admin/auth/login", {
      method: "POST",
      body: { email, password },
      anonymous: true,
    });
    await setSession(result.accessToken, result.expiresIn);
  } catch (error) {
    if (error instanceof ApiError) return { error: error.status === 401 ? "Invalid email or password." : error.message };
    throw error;
  }
  redirect(next.startsWith("/") && !next.startsWith("//") ? next : "/");
}

export async function logout() {
  await clearSession();
  redirect("/login");
}
