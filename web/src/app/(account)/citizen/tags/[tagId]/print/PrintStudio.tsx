"use client";

import { doc, onSnapshot } from "firebase/firestore";
import Link from "next/link";
import { useEffect, useMemo, useRef, useState } from "react";
import { useSession } from "@/components/auth/AuthProvider";
import { Icon } from "@/components/Icon";
import { db } from "@/lib/firebase/client";
import { useEmergencyProfile } from "@/lib/profile";
import { qrMatrix, qrPath, QUIET_ZONE, type QrMatrix } from "@/lib/qr/matrix";
import { qrLink } from "@/server/core/ndef";
import { TAG_ID_PATTERN } from "@/server/core/payload";

interface Tag {
  label: string;
  status: "pending" | "active" | "revoked";
  kind?: "nfc" | "qr";
}

type Printable = "card" | "sticker";

/** Wallet card, car sticker and lock-screen wallpaper for one tag's QR link. */
export function PrintStudio({ tagId, baseUrl }: { tagId: string; baseUrl: string }) {
  const { user } = useSession();
  const { profile } = useEmergencyProfile(user?.uid);
  const [tag, setTag] = useState<Tag | "missing" | null>(TAG_ID_PATTERN.test(tagId) ? null : "missing");
  const [showName, setShowName] = useState(false);
  const [printing, setPrinting] = useState<Printable | null>(null);

  useEffect(() => {
    if (!TAG_ID_PATTERN.test(tagId)) return;
    // Firestore rules only let the owner read a tag, so someone else's id lands in the error callback.
    return onSnapshot(
      doc(db(), "tags", tagId),
      (snap) => setTag(snap.exists() ? (snap.data() as Tag) : "missing"),
      () => setTag("missing"),
    );
  }, [tagId]);

  // Print only the chosen item (see the print rules in globals.css), then go back to normal.
  useEffect(() => {
    if (!printing) return;
    const done = () => setPrinting(null);
    window.addEventListener("afterprint", done, { once: true });
    window.print();
    return () => window.removeEventListener("afterprint", done);
  }, [printing]);

  const link = qrLink(baseUrl, tagId);
  const matrix = useMemo(() => qrMatrix(link), [link]);
  const name = showName && profile?.name ? profile.name : null;

  if (tag === null) return <p className="text-sm text-ink-muted">Loading…</p>;
  if (tag === "missing" || tag.status !== "active") {
    const [title, body] =
      tag === "missing"
        ? ["We couldn't find this tag", "It isn't in your account. Go back to the dashboard and pick a tag from the list."]
        : tag.status === "revoked"
          ? ["This tag is revoked", "Its QR code no longer works. Make a new tag or QR code from the dashboard."]
          : ["This tag isn't finished", "Finish programming it in the MediTag app first, then print its QR code."];
    return (
      <div className="flex max-w-[520px] flex-col gap-4">
        <div className="rounded-2xl bg-peach-pastel p-5 text-peach">
          <p className="font-bold">{title}</p>
          <p className="mt-1 text-sm">{body}</p>
        </div>
        <BackLink />
      </div>
    );
  }

  const isQr = tag.kind === "qr";
  const headline = isQr ? "Scan for my medical info" : "Tap or scan for my medical info";

  return (
    <div className="mt-stagger flex flex-col gap-6">
      <div className="flex flex-col gap-2">
        <BackLink />
        <h1 className="font-heading text-[clamp(30px,4vw,42px)] leading-none font-extrabold tracking-[-0.04em] text-navy">
          {isQr ? "Your QR code" : `QR code for your ${tag.label} tag`}
        </h1>
        <p className="max-w-[640px] text-[15px] text-ink-muted">
          {isQr
            ? "Any phone camera opens your emergency page from this code, no app needed. It needs internet. If you lose it, revoke it from the dashboard."
            : `This code opens the same emergency page as your ${tag.label} tag, so phones without NFC can still read it. Print it on the card. Revoking the tag stops both.`}
        </p>
        <p className="w-fit max-w-full truncate rounded-full bg-white px-3 py-1.5 font-mono text-[11px] text-ink-muted sm:text-xs" title={link}>
          {link}
        </p>
      </div>

      <label className="flex items-start gap-2.5 text-sm font-semibold text-navy sm:w-fit sm:items-center">
        <input
          type="checkbox"
          checked={showName}
          disabled={!profile?.name}
          onChange={(e) => setShowName(e.target.checked)}
          className="mt-0.5 size-4 shrink-0 accent-[var(--navy)] sm:mt-0"
        />
        <span>
          Show my name on the card and wallpaper <span className="font-normal text-ink-muted">(off by default, for privacy)</span>
        </span>
      </label>

      <div className="grid grid-cols-[repeat(auto-fit,minmax(min(100%,320px),1fr))] gap-5">
        <Panel title="Wallet card" note="Credit-card size, 85.6 × 54 mm. Cut along the edge.">
          <div className="print-preview flex justify-center py-2">
            <WalletCard matrix={matrix} headline={headline} name={name} printTarget={printing === "card"} />
          </div>
          <PrintButton onClick={() => setPrinting("card")} label="Print wallet card" />
        </Panel>

        <Panel title="Car sticker" note="80 mm square. Stick it inside the windscreen, facing out.">
          <div className="print-preview flex justify-center py-2">
            <CarSticker matrix={matrix} printTarget={printing === "sticker"} />
          </div>
          <PrintButton onClick={() => setPrinting("sticker")} label="Print car sticker" />
        </Panel>

        <Panel title="Lock-screen wallpaper" note="1080 × 2400 PNG. The code sits low, clear of the clock.">
          <Wallpaper matrix={matrix} name={name} />
        </Panel>
      </div>

      <p className="text-sm text-ink-muted">
        <b className="text-navy">Printing tip:</b> set the scale to 100% (not &ldquo;Fit to page&rdquo;) and turn on &ldquo;Background graphics&rdquo; so
        the card comes out the right size and colour. Test the printed code with your phone camera before using it.
      </p>
    </div>
  );
}

function BackLink() {
  return (
    <Link href="/citizen" className="flex w-fit items-center gap-1.5 text-sm font-semibold text-lavender">
      <Icon name="back" size={16} /> Dashboard
    </Link>
  );
}

function Panel({ title, note, children }: { title: string; note: string; children: React.ReactNode }) {
  return (
    <section className="flex min-w-0 flex-col gap-3 rounded-[28px] bg-white p-4 sm:p-6">
      <div>
        <h2 className="font-bold">{title}</h2>
        <p className="text-sm text-ink-muted">{note}</p>
      </div>
      {children}
    </section>
  );
}

function PrintButton({ onClick, label }: { onClick: () => void; label: string }) {
  return (
    <button onClick={onClick} className="mt-press mt-auto h-11 rounded-full bg-navy px-5 text-sm font-bold text-white hover:bg-[#262A45]">
      {label}
    </button>
  );
}

/** Navy modules on white with the quiet zone: pastel QR codes scan badly, so the code itself stays plain. */
function QrSvg({ matrix, className }: { matrix: QrMatrix; className?: string }) {
  const n = matrix.size + 2 * QUIET_ZONE;
  const d = useMemo(() => qrPath(matrix), [matrix]);
  return (
    <svg viewBox={`0 0 ${n} ${n}`} className={className} role="img" aria-label="QR code for the emergency page" shapeRendering="crispEdges">
      <rect width={n} height={n} fill="#fff" />
      <path d={d} fill="var(--navy)" />
    </svg>
  );
}

// The card and sticker are laid out in millimetres, so on paper they come out at their real size.
function WalletCard({ matrix, headline, name, printTarget }: { matrix: QrMatrix; headline: string; name: string | null; printTarget: boolean }) {
  return (
    <div
      data-print-target={printTarget}
      style={{ width: "85.6mm", height: "54mm" }}
      className="flex shrink-0 overflow-hidden rounded-[3.2mm] border-[0.25mm] border-periwinkle-strong bg-periwinkle-pastel text-navy shadow-card"
    >
      <div className="flex min-w-0 flex-1 flex-col py-[4mm] pr-[1.5mm] pl-[4.2mm]">
        <div className="flex items-center gap-[1.5mm]">
          <span className="flex size-[5.6mm] items-center justify-center rounded-[1.5mm] bg-navy text-white">
            <Icon name="heartPulse" size={12} />
          </span>
          <span className="font-heading text-[3.4mm] font-extrabold tracking-tight">MediTag</span>
        </div>
        <p className="mt-[3.2mm] text-[2.1mm] font-bold tracking-[0.1em] text-rose uppercase">In an emergency</p>
        <p className="mt-[0.6mm] font-heading text-[4.4mm] leading-[1.04] font-extrabold tracking-[-0.03em]">{headline}</p>
        {name && <p className="mt-[1.4mm] truncate text-[2.6mm] font-semibold">{name}</p>}
        <p className="mt-auto flex w-fit items-center gap-[1mm] rounded-full bg-rose px-[2.4mm] py-[1mm] text-[2.3mm] font-bold text-white">
          <Icon name="phone" size={9} strokeWidth={2.5} /> Call 108 · 112
        </p>
      </div>
      <div className="flex w-[33mm] shrink-0 flex-col items-center justify-center gap-[1mm] pr-[3.6mm]">
        <QrSvg matrix={matrix} className="block size-[29.4mm] rounded-[1.8mm]" />
        <p className="text-[1.9mm] font-semibold text-ink-muted">Phone camera · no app</p>
      </div>
    </div>
  );
}

function CarSticker({ matrix, printTarget }: { matrix: QrMatrix; printTarget: boolean }) {
  return (
    <div
      data-print-target={printTarget}
      style={{ width: "80mm", height: "80mm" }}
      className="flex shrink-0 flex-col overflow-hidden rounded-[5mm] border-[0.3mm] border-periwinkle-strong bg-white text-navy shadow-card"
    >
      <div className="flex items-center justify-center gap-[2mm] bg-navy py-[3.2mm] text-white">
        <Icon name="heartPulse" size={20} />
        <span className="font-heading text-[5.4mm] font-extrabold tracking-[-0.02em]">Medical info</span>
      </div>
      <div className="flex flex-1 items-center justify-center">
        <QrSvg matrix={matrix} className="block size-[52mm]" />
      </div>
      <p className="pb-[3.6mm] text-center text-[3.1mm] font-semibold">
        Scan with your phone camera · <span className="text-rose">Call 108</span>
      </p>
    </div>
  );
}

const WALL_W = 1080;
const WALL_H = 2400;

/** Lock-screen wallpaper drawn on a canvas (no images), then saved as a PNG. */
function Wallpaper({ matrix, name }: { matrix: QrMatrix; name: string | null }) {
  const canvas = useRef<HTMLCanvasElement>(null);
  const [ready, setReady] = useState(false);

  useEffect(() => {
    const el = canvas.current;
    if (!el) return;
    let cancelled = false;
    drawWallpaper(el, matrix, name).then(() => !cancelled && setReady(true));
    return () => {
      cancelled = true;
    };
  }, [matrix, name]);

  function download() {
    canvas.current?.toBlob((blob) => {
      if (!blob) return;
      const a = document.createElement("a");
      a.href = URL.createObjectURL(blob);
      a.download = "meditag-lock-screen.png";
      a.click();
      setTimeout(() => URL.revokeObjectURL(a.href), 1000);
    }, "image/png");
  }

  return (
    <>
      <div className="flex justify-center py-2">
        <canvas
          ref={canvas}
          width={WALL_W}
          height={WALL_H}
          className="h-[400px] w-[180px] rounded-[22px] border-[5px] border-navy shadow-card"
          aria-label="Lock-screen wallpaper preview"
        />
      </div>
      <button
        onClick={download}
        disabled={!ready}
        className="mt-press mt-auto h-11 rounded-full bg-navy px-5 text-sm font-bold text-white hover:bg-[#262A45] disabled:opacity-50"
      >
        Download wallpaper
      </button>
      <p className="text-xs text-ink-muted">
        Then set it as your lock screen: iPhone: Photos → Share → Use as Wallpaper. Android: Gallery → ⋮ → Set as wallpaper.
      </p>
    </>
  );
}

async function drawWallpaper(canvas: HTMLCanvasElement, matrix: QrMatrix, name: string | null) {
  const root = getComputedStyle(document.documentElement);
  const color = (v: string, fallback: string) => root.getPropertyValue(v).trim() || fallback;
  const heading = root.getPropertyValue("--font-jakarta").trim() || "system-ui, sans-serif";
  const body = root.getPropertyValue("--font-inter").trim() || "system-ui, sans-serif";
  await Promise.all([document.fonts.load(`800 80px ${heading}`), document.fonts.load(`600 32px ${body}`)]).catch(() => {});

  const navy = color("--navy", "#171A2E");
  const rose = color("--rose-strong", "#B4233C");
  const muted = color("--ink-muted", "#667085");
  const ctx = canvas.getContext("2d");
  if (!ctx) return;

  ctx.fillStyle = color("--periwinkle-pastel", "#E8ECFB");
  ctx.fillRect(0, 0, WALL_W, WALL_H);

  // Floating white card in the lower half; the top stays clear for the clock and widgets.
  const card = { x: 120, y: 1130, w: 840, h: 1030 };
  ctx.save();
  ctx.shadowColor = "rgba(23, 26, 46, 0.10)";
  ctx.shadowBlur = 60;
  ctx.shadowOffsetY = 18;
  ctx.fillStyle = "#fff";
  ctx.beginPath();
  ctx.roundRect(card.x, card.y, card.w, card.h, 64);
  ctx.fill();
  ctx.restore();

  ctx.textAlign = "center";
  ctx.textBaseline = "alphabetic";
  const cx = WALL_W / 2;

  ctx.fillStyle = rose;
  ctx.font = `700 32px ${body}`;
  ctx.letterSpacing = "4px";
  ctx.fillText("IN AN EMERGENCY", cx, card.y + 110);
  ctx.letterSpacing = "-2px";
  ctx.fillStyle = navy;
  ctx.font = `800 76px ${heading}`;
  ctx.fillText("Scan for my", cx, card.y + 200);
  ctx.fillText("medical info", cx, card.y + 280);
  ctx.letterSpacing = "0px";

  // Whole pixels per module keep the edges sharp.
  const modules = matrix.size + 2 * QUIET_ZONE;
  const cell = Math.floor(540 / modules);
  const qrSize = cell * modules;
  const qx = Math.round(cx - qrSize / 2);
  const qy = card.y + 330;
  ctx.fillStyle = "#fff";
  ctx.fillRect(qx, qy, qrSize, qrSize);
  ctx.fillStyle = navy;
  for (let y = 0; y < matrix.size; y++) {
    for (let x = 0; x < matrix.size; x++) {
      if (matrix.dark(x, y)) ctx.fillRect(qx + (x + QUIET_ZONE) * cell, qy + (y + QUIET_ZONE) * cell, cell, cell);
    }
  }

  // Rose "Call 108 · 112" pill.
  const pillY = qy + qrSize + 40;
  ctx.font = `700 36px ${body}`;
  const pillText = "Call 108 · 112";
  const pillW = ctx.measureText(pillText).width + 96;
  ctx.fillStyle = rose;
  ctx.beginPath();
  ctx.roundRect(cx - pillW / 2, pillY, pillW, 80, 40);
  ctx.fill();
  ctx.fillStyle = "#fff";
  ctx.fillText(pillText, cx, pillY + 53);

  ctx.fillStyle = muted;
  ctx.font = `600 32px ${body}`;
  ctx.fillText(name ? `${name} · MediTag` : "MediTag · no app needed", cx, card.y + card.h + 90);
}
