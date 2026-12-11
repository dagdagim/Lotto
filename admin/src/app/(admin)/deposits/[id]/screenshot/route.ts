import { NextResponse, type NextRequest } from "next/server";
import { getToken } from "@/lib/session";

const BASE = `${process.env.NATI_API_URL ?? "http://127.0.0.1:4100"}/v1`;

/** Streams a deposit's transfer screenshot from the API with the admin's token. */
export async function GET(request: NextRequest, ctx: RouteContext<"/deposits/[id]/screenshot">) {
  const { id } = await ctx.params;
  const token = await getToken();
  if (!token) return NextResponse.redirect(new URL("/login", request.url));
  const res = await fetch(`${BASE}/admin/wallet/deposits/${encodeURIComponent(id)}/screenshot`, {
    headers: { Authorization: `Bearer ${token}` },
    cache: "no-store",
  });
  if (res.status === 401) return NextResponse.redirect(new URL("/auth/expired", request.url));
  if (!res.ok) return new NextResponse("Screenshot not found", { status: res.status });
  return new NextResponse(res.body, {
    headers: {
      "Content-Type": res.headers.get("content-type") ?? "image/jpeg",
      "Cache-Control": "private, no-store",
    },
  });
}
