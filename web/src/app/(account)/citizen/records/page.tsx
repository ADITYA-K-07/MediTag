import type { Metadata } from "next";
import { AccountShell } from "@/components/account/AccountShell";
import { Records } from "./Records";

export const metadata: Metadata = { title: "Medical records" };

export default function RecordsPage() {
  return (
    <AccountShell>
      <Records />
    </AccountShell>
  );
}
