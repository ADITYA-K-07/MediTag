import type { Metadata } from "next";
import { AccountShell } from "@/components/account/AccountShell";
import { AdminHome } from "./AdminHome";

export const metadata: Metadata = { title: "Admin", robots: { index: false, follow: false } };

export default function AdminPage() {
  return (
    <AccountShell>
      <AdminHome />
    </AccountShell>
  );
}
