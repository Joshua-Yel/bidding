import { createServerClient } from "@supabase/ssr";
import { NextResponse, type NextRequest } from "next/server";

export async function middleware(request: NextRequest) {
  const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const supabaseKey = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
  const pathname = request.nextUrl.pathname;
  const isAuthPage = pathname === "/login" || pathname === "/register";
  const isProtectedPage =
    pathname === "/account" || pathname.startsWith("/account/") ||
    pathname === "/messages" || pathname.startsWith("/messages/") ||
    pathname === "/watchlist" ||
    pathname === "/seller" || pathname.startsWith("/seller/") ||
    pathname === "/admin" || pathname.startsWith("/admin/");

  let response = NextResponse.next({ request });
  type CookieOptions = { path?: string; domain?: string; maxAge?: number; expires?: Date; httpOnly?: boolean; secure?: boolean; sameSite?: boolean | "lax" | "strict" | "none"; priority?: "low" | "medium" | "high"; partitioned?: boolean };
  const refreshedCookies: { name: string; value: string; options?: CookieOptions }[] = [];

  const redirectWithCookies = (url: URL) => {
    const redirect = NextResponse.redirect(url);
    refreshedCookies.forEach(({ name, value, options }) => redirect.cookies.set(name, value, options));
    return redirect;
  };

  if (!supabaseUrl || !supabaseKey) {
    if (isProtectedPage) {
      const destination = request.nextUrl.clone();
      destination.pathname = "/login";
      destination.search = "";
      destination.searchParams.set("next", pathname + request.nextUrl.search);
      destination.searchParams.set("reason", "auth-unavailable");
      return redirectWithCookies(destination);
    }
    return response;
  }

  const supabase = createServerClient(supabaseUrl, supabaseKey, {
    cookies: {
      getAll: () => request.cookies.getAll(),
      setAll(cookiesToSet: { name: string; value: string; options?: CookieOptions }[]) {
        cookiesToSet.forEach(({ name, value }) => request.cookies.set(name, value));
        response = NextResponse.next({ request });
        cookiesToSet.forEach(({ name, value, options }) => {
          response.cookies.set(name, value, options);
          refreshedCookies.push({ name, value, options });
        });
      }
    }
  });

  const { data: { user }, error } = await supabase.auth.getUser();
  if (error && isProtectedPage) {
    const destination = request.nextUrl.clone();
    destination.pathname = "/login";
    destination.search = "";
    destination.searchParams.set("next", pathname + request.nextUrl.search);
    return redirectWithCookies(destination);
  }

  if (user && isAuthPage) {
    const destination = request.nextUrl.clone();
    destination.pathname = "/account";
    destination.search = "";
    return redirectWithCookies(destination);
  }

  if (!user && isProtectedPage) {
    const destination = request.nextUrl.clone();
    destination.pathname = "/login";
    destination.search = "";
    destination.searchParams.set("next", pathname + request.nextUrl.search);
    return redirectWithCookies(destination);
  }

  return response;
}

export const config = {
  matcher: ["/account/:path*", "/messages/:path*", "/watchlist", "/seller/:path*", "/admin/:path*", "/login", "/register"]
};
