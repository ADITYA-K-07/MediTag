import type { Metadata } from "next";
import { AccountShell } from "@/components/account/AccountShell";
import { DoctorHome } from "./DoctorHome";

export const metadata: Metadata = { title: "For doctors" };

export default function DoctorPage() {
  return (
    <AccountShell>
      <DoctorHome />
    </AccountShell>
  );
}
