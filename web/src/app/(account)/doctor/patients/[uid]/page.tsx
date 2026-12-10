import type { Metadata } from "next";
import { Suspense } from "react";
import { AccountShell } from "@/components/account/AccountShell";
import { Spinner } from "@/components/account/ui";
import { PatientView } from "./PatientView";

export const metadata: Metadata = { title: "Patient record", robots: { index: false, follow: false } };

// The shell reads the pathname and the page reads params; both are per request on a dynamic route.
export default function PatientPage(props: PageProps<"/doctor/patients/[uid]">) {
  return (
    <Suspense fallback={<Spinner />}>
      <AccountShell>{props.params.then(({ uid }) => <PatientView patientUid={uid} />)}</AccountShell>
    </Suspense>
  );
}
