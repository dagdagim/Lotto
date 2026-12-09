import "server-only";
import { redirect } from "next/navigation";
import { getToken } from "./session";

const BASE = `${process.env.NATI_API_URL ?? "http://127.0.0.1:4100"}/v1`;

export class ApiError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    message: string,
  ) {
    super(message);
  }
}

type Options = {
  method?: "GET" | "POST" | "PATCH" | "DELETE";
  body?: unknown;
  form?: FormData;
  /** Skip the session (sign-in). */
  anonymous?: boolean;
};

/** Calls the Nati Lotto API with the admin's token. A 401 ends the session. */
export async function api<T>(path: string, options: Options = {}): Promise<T> {
  const headers: Record<string, string> = { Accept: "application/json" };
  if (!options.anonymous) {
    const token = await getToken();
    if (!token) redirect("/login");
    headers.Authorization = `Bearer ${token}`;
  }
  let body: BodyInit | undefined;
  if (options.form) {
    body = options.form;
  } else if (options.body !== undefined) {
    headers["Content-Type"] = "application/json";
    body = JSON.stringify(options.body);
  }

  let res: Response;
  try {
    res = await fetch(`${BASE}${path}`, { method: options.method ?? "GET", headers, body, cache: "no-store" });
  } catch {
    throw new ApiError(503, "API_UNREACHABLE", "The Nati Lotto API is not reachable. Is the backend running?");
  }

  if (res.status === 401 && !options.anonymous) redirect("/auth/expired");
  if (res.status === 204) return undefined as T;

  const text = await res.text();
  const data = text ? JSON.parse(text) : undefined;
  if (!res.ok) {
    const message = Array.isArray(data?.message) ? data.message.join(", ") : (data?.message ?? res.statusText);
    throw new ApiError(res.status, data?.code ?? data?.errorCode ?? "ERROR", message);
  }
  return data as T;
}

/** Result shape for server actions used with useActionState. */
export type ActionState = { ok?: boolean; error?: string; message?: string } | undefined;

export async function attempt(fn: () => Promise<unknown>, success?: string): Promise<ActionState> {
  try {
    await fn();
    return { ok: true, message: success };
  } catch (error) {
    if (error instanceof ApiError) return { error: error.message };
    throw error; // redirects and unexpected errors
  }
}
