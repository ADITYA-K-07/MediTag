import type { Metadata } from "next";
import { AccountShell } from "@/components/account/AccountShell";
import { AccessLog } from "./AccessLog";

export const metadata: Metadata = { title: "Access log" };

export default function ActivityPage() {
  return (
    <AccountShell>
      <AccessLog />
    </AccountShell>
  );
}
