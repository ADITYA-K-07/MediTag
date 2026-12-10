// Small shared pieces for the signed-in pages, in the house style (see the dashboard and profile editor).
import Link from "next/link";
import { Icon } from "@/components/Icon";

export const inputCls =
  "h-12 w-full rounded-xl border border-line bg-surface px-4 outline-none focus:shadow-[0_0_0_3px_rgba(91,75,183,.35)]";
export const textareaCls =
  "min-h-28 w-full rounded-xl border border-line bg-surface px-4 py-3 outline-none focus:shadow-[0_0_0_3px_rgba(91,75,183,.35)]";
export const primaryBtn =
  "mt-press inline-flex h-12 items-center justify-center gap-2 rounded-full bg-navy px-6 font-bold text-white hover:bg-[#262A45] disabled:opacity-50";
export const secondaryBtn =
  "mt-press inline-flex h-11 items-center justify-center gap-2 rounded-full border border-line bg-white px-5 text-sm font-bold text-navy hover:bg-bg disabled:opacity-50";
export const dangerBtn =
  "mt-press inline-flex h-11 items-center justify-center gap-2 rounded-full border border-rose-pastel bg-white px-5 text-sm font-bold text-rose disabled:opacity-50";

export function PageTitle({ title, intro, back }: { title: string; intro?: React.ReactNode; back?: { href: string; label: string } }) {
  return (
    <div className="flex flex-col gap-2">
      {back && (
        <Link href={back.href} className="flex w-fit items-center gap-1.5 text-sm font-semibold text-lavender">
          <Icon name="back" size={16} /> {back.label}
        </Link>
      )}
      <h1 className="font-heading text-[clamp(30px,4vw,42px)] leading-none font-extrabold tracking-[-0.04em] text-navy">{title}</h1>
      {intro && <p className="max-w-[640px] text-[15px] text-ink-muted">{intro}</p>}
    </div>
  );
}

export function Panel({ title, hint, action, children }: { title?: string; hint?: string; action?: React.ReactNode; children: React.ReactNode }) {
  return (
    <section className="flex min-w-0 flex-col gap-4 rounded-[28px] bg-white p-5 sm:p-6">
      {(title || action) && (
        <div className="flex flex-wrap items-start justify-between gap-3">
          <div className="min-w-0">
            {title && <h2 className="font-bold">{title}</h2>}
            {hint && <p className="mt-0.5 text-[13px] text-ink-muted">{hint}</p>}
          </div>
          {action}
        </div>
      )}
      {children}
    </section>
  );
}

export function Notice({ tone = "sky", title, children }: { tone?: "sky" | "peach" | "mint" | "rose" | "lavender"; title?: string; children?: React.ReactNode }) {
  const cls = {
    sky: "bg-sky-pastel text-sky",
    peach: "bg-peach-pastel text-peach",
    mint: "bg-mint-pastel text-mint",
    rose: "bg-rose-pastel text-rose",
    lavender: "bg-lavender-pastel text-lavender",
  }[tone];
  return (
    <div role={tone === "peach" || tone === "rose" ? "alert" : undefined} className={`rounded-2xl p-4 text-sm ${cls}`}>
      {title && <p className="font-bold">{title}</p>}
      {children && <div className={title ? "mt-1" : ""}>{children}</div>}
    </div>
  );
}

export function Field({ label, htmlFor, hint, children }: { label: string; htmlFor?: string; hint?: string; children: React.ReactNode }) {
  return (
    <div className="flex flex-col gap-1.5">
      <label htmlFor={htmlFor} className="text-sm font-semibold">{label}</label>
      {children}
      {hint && <p className="text-xs text-ink-muted">{hint}</p>}
    </div>
  );
}

export function Spinner() {
  return (
    <div className="flex justify-center py-10" aria-label="Loading">
      <span className="size-9 animate-spin rounded-full border-4 border-mint-pastel border-t-mint" />
    </div>
  );
}

export const fmtDate = (iso: string) =>
  new Date(`${iso}T00:00:00`).toLocaleDateString("en-IN", { day: "numeric", month: "short", year: "numeric" });
export const fmtDateTime = (d: Date) =>
  d.toLocaleString("en-IN", { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });
export const todayIso = () => {
  const d = new Date();
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
};
