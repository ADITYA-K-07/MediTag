import type { Metadata } from "next";
import { Suspense } from "react";
import { AccountShell } from "@/components/account/AccountShell";
import { env } from "@/server/env";
import { PrintStudio } from "./PrintStudio";

export const metadata: Metadata = { title: "Print QR code", robots: { index: false, follow: false } };

// The shell reads the pathname and the page reads params; both are only known per request on a dynamic route,
// so the whole page streams in behind one Suspense boundary.
// The tag is read in the browser (Firestore rules: owner only). The server only supplies the public site
// address, so printed codes always point at the live site, even when this page is opened on localhost.
export default function PrintPage(props: PageProps<"/citizen/tags/[tagId]/print">) {
  return (
    <Suspense fallback={<Spinner />}>
      <AccountShell>
        {props.params.then(({ tagId }) => (
          <PrintStudio tagId={tagId} baseUrl={env.publicBaseUrl()} />
        ))}
      </AccountShell>
    </Suspense>
  );
}

function Spinner() {
  return (
    <div className="flex flex-1 items-center justify-center" aria-label="Loading">
      <span className="size-10 animate-spin rounded-full border-4 border-mint-pastel border-t-mint" />
    </div>
  );
}
