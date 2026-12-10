import type { Metadata } from "next";
import { AccountShell } from "@/components/account/AccountShell";
import { DoctorRegister } from "./DoctorRegister";

export const metadata: Metadata = { title: "Register as a doctor" };

export default function DoctorRegisterPage() {
  return (
    <AccountShell>
      <DoctorRegister />
    </AccountShell>
  );
}
