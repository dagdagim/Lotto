import { NextResponse, type NextRequest } from "next/server";

/**
 * Optimistic check only: no cookie, no admin pages. Every API call is still
 * authorised by the backend with the token inside the cookie.
 */
export function proxy(request: NextRequest) {
  if (!request.cookies.has("nl_admin")) {
    const url = new URL("/login", request.url);
    if (request.nextUrl.pathname !== "/") url.searchParams.set("next", request.nextUrl.pathname);
    return NextResponse.redirect(url);
  }
  return NextResponse.next();
}

export const config = {
  matcher: ["/((?!login|auth|uploads|_next/static|_next/image|favicon.ico|icon.png|apple-icon.png).*)"],
};
