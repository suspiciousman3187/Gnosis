import { createServerClient } from '@supabase/ssr';
import { NextResponse, type NextRequest } from 'next/server';

export async function middleware(request: NextRequest) {
  let supabaseResponse = NextResponse.next({ request });

  const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const supabaseAnonKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  if (!supabaseUrl || !supabaseAnonKey) {
    return supabaseResponse;
  }

  const supabase = createServerClient(
    supabaseUrl,
    supabaseAnonKey,
    {
      cookies: {
        getAll() {
          return request.cookies.getAll();
        },
        setAll(cookiesToSet) {
          cookiesToSet.forEach(({ name, value }) => request.cookies.set(name, value));
          supabaseResponse = NextResponse.next({ request });
          cookiesToSet.forEach(({ name, value, options }) =>
            supabaseResponse.cookies.set(name, value, options)
          );
        },
      },
    }
  );

  // No Supabase session cookie means no user: skip the auth client and its network call.
  const hasSession = request.cookies.getAll().some(({ name }) => name.startsWith('sb-') && name.includes('-auth-token'));
  const user = hasSession ? (await supabase.auth.getUser()).data.user : null;

  const { pathname } = request.nextUrl;
  const isAuthRoute = pathname.startsWith('/login') || pathname.startsWith('/register');
  const isProtected = pathname.startsWith('/my') || pathname.startsWith('/settings') || pathname.startsWith('/admin');

  if (!user && isProtected) {
    const url = request.nextUrl.clone();
    url.pathname = '/login';
    return NextResponse.redirect(url);
  }

  if (user && isAuthRoute) {
    const url = request.nextUrl.clone();
    url.pathname = '/my/encounters';
    return NextResponse.redirect(url);
  }

  return supabaseResponse;
}

export const config = {
  // Static files (including the desktop/addon update manifests) must never invoke middleware.
  matcher: ['/((?!_next/static|_next/image|favicon.ico|api|(?:updates|alexandria|buffs|icons|maps|res)/|[^/]+\\.(?:webp|jpg|png|svg|ico|txt|xml|php)$).*)'],
};
