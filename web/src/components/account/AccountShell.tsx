"use client";

import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { useEffect } from "react";
import { signOut, useSession } from "@/components/auth/AuthProvider";
import { Logo } from "@/components/Icon";
import { idleTooLong, markActive, noteIdleLogout } from "@/lib/session";

const CITIZEN_NAV = [
  { href: "/citizen", label: "Dashboard" },
  { href: "/citizen/profile", label: "Emergency profile" },
  { href: "/citizen/records", label: "Records" },
  { href: "/citizen/activity", label: "Access log" },
  { href: "/citizen/settings", label: "Settings" },
];
const DOCTOR_NAV = [{ href: "/doctor", label: "Patients" }, ...CITIZEN_NAV];
const ADMIN_NAV = [{ href: "/admin", label: "Admin" }, ...CITIZEN_NAV];

/** Signed-in page frame. Sends visitors who aren't logged in to /login. */
export function AccountShell({ children }: { children: React.ReactNode }) {
  const { user, loading, role, verified } = useSession();
  const nav = role === "admin" ? ADMIN_NAV : role === "doctor" && verified ? DOCTOR_NAV : CITIZEN_NAV;
  const router = useRouter();
  const path = usePathname();

  useEffect(() => {
    // Come back here after logging in (e.g. "Doctor sign-up" → /doctor).
    if (!loading && !user) router.replace(path && path !== "/citizen" ? `/login?next=${encodeURIComponent(path)}` : "/login");
  }, [loading, user, router, path]);

  // Log out after 30 idle minutes unless the user chose "Keep me logged in" (see lib/session.ts).
  // Checked on open, when the tab comes back to the front, and every minute while it stays open.
  useEffect(() => {
    if (!user) return;
    const check = () => {
      if (!idleTooLong()) return false;
      noteIdleLogout();
      signOut();
      return true;
    };
    if (!check()) markActive();
    let lastMark = Date.now();
    const onActivity = () => {
      if (Date.now() - lastMark < 15_000) return;
      lastMark = Date.now();
      if (!check()) markActive();
    };
    const onVisible = () => document.visibilityState === "visible" && check();
    const timer = setInterval(check, 60_000);
    window.addEventListener("pointerdown", onActivity);
    window.addEventListener("keydown", onActivity);
    document.addEventListener("visibilitychange", onVisible);
    return () => {
      clearInterval(timer);
      window.removeEventListener("pointerdown", onActivity);
      window.removeEventListener("keydown", onActivity);
      document.removeEventListener("visibilitychange", onVisible);
    };
  }, [user]);

  if (loading || !user) {
    return (
      <div className="flex flex-1 items-center justify-center" aria-label="Loading">
        <span className="size-10 animate-spin rounded-full border-4 border-mint-pastel border-t-mint" />
      </div>
    );
  }

  return (
    <div className="mx-auto flex w-full max-w-[1100px] flex-1 flex-col px-5 sm:px-8">
      <header className="flex flex-wrap items-center justify-between gap-3 py-5">
        <Link href="/citizen" aria-label="MediTag dashboard">
          <Logo />
        </Link>
        <nav aria-label="Account" className="order-3 -mx-1 flex w-full gap-1 overflow-x-auto px-1 pb-1 lg:order-none lg:w-auto lg:pb-0">
          {nav.map((n) => (
            <Link
              key={n.href}
              href={n.href}
              aria-current={path === n.href ? "page" : undefined}
              className={`flex h-10 items-center rounded-full px-4 text-sm font-semibold whitespace-nowrap ${
                path === n.href ? "bg-navy text-white" : "text-[#3D4258] hover:bg-white/70 hover:text-navy"
              }`}
            >
              {n.label}
            </Link>
          ))}
        </nav>
        <button
          onClick={() => signOut().then(() => router.replace("/"))}
          className="mt-press h-10 rounded-full bg-white px-5 text-sm font-semibold text-navy hover:bg-white/80"
        >
          Log out
        </button>
      </header>
      <main className="flex-1 pb-12">{children}</main>
    </div>
  );
}
