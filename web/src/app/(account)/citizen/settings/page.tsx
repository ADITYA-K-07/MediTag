import type { Metadata } from "next";
import { AccountShell } from "@/components/account/AccountShell";
import { Settings } from "./Settings";

export const metadata: Metadata = { title: "Settings" };

export default function SettingsPage() {
  return (
    <AccountShell>
      <Settings />
    </AccountShell>
  );
}
