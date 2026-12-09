import { Icon } from "@/components/Icon";

/**
 * The hero's illustration: an emergency profile as a bystander sees it after tapping a tag.
 * Drawn in HTML from the real card's parts (no photos). Sample person only.
 *
 * It behaves like a picture: every size inside is a share of the card's own width (container query
 * units, `cqw`), so it looks the same on a 360-wide Redmi, a 390-wide iPhone or a desktop, whatever the
 * phone's font-size setting. Without this, Android's larger default text wrapped lines inside the card
 * and pushed it off centre. Designed at 380 px wide: `u(px)` turns a design pixel into card-width units.
 */
const u = (px: number) => `${+(px / 3.8).toFixed(3)}cqw`;

export function ProfileCard() {
  return (
    <div className="@container relative mx-auto w-full max-w-[380px] py-6 [-webkit-text-size-adjust:none] [text-size-adjust:none] sm:max-w-[460px] sm:py-10">
      {/* Soft disc behind the card */}
      <div aria-hidden="true" className="absolute top-1/2 left-1/2 aspect-square w-[108%] -translate-x-1/2 -translate-y-1/2 rounded-full bg-periwinkle sm:w-[118%]" />
      <div aria-hidden="true" className="absolute top-[4%] right-[-4%] aspect-square w-[25%] rounded-full border-2 border-white/70" />

      <figure
        aria-label="Example emergency profile shown after scanning a MediTag"
        className="hero-card relative rotate-[2deg] bg-white whitespace-nowrap shadow-[0_30px_70px_-20px_rgba(23,26,46,.28)] transition-transform duration-500 hover:rotate-0 sm:rotate-[3deg]"
        style={{ padding: u(26), borderRadius: u(32) }}
      >
        <div className="flex items-center justify-between">
          <span
            className="flex items-center rounded-full bg-mint-pastel font-bold text-mint"
            style={{ gap: u(6), padding: `${u(8)} ${u(14)}`, fontSize: u(13) }}
          >
            <Icon name="check" strokeWidth={3} className="size-[3.95cqw]" /> Verified profile
          </span>
          <span className="text-ink-muted" style={{ fontSize: u(13) }}>MT • 4829</span>
        </div>

        <div className="flex items-center" style={{ marginTop: u(24), gap: u(16) }}>
          <span
            className="flex shrink-0 items-center justify-center bg-periwinkle-pastel font-bold text-[#3B4FA8]"
            style={{ width: u(56), height: u(56), borderRadius: u(16), fontSize: u(18) }}
          >
            RS
          </span>
          <div>
            <p className="font-bold tracking-wide text-ink-muted uppercase" style={{ fontSize: u(12) }}>Emergency profile</p>
            <p className="font-heading font-bold tracking-tight" style={{ fontSize: u(22), lineHeight: 1.3 }}>Rahul Sharma</p>
          </div>
        </div>

        <div className="grid grid-cols-[0.95fr_1.25fr]" style={{ marginTop: u(20), gap: u(12) }}>
          <div className="flex flex-col justify-between bg-navy text-white" style={{ padding: u(16), borderRadius: u(24) }}>
            <span className="font-semibold opacity-80" style={{ fontSize: u(13) }}>Blood type</span>
            <span className="font-heading leading-none font-extrabold tracking-tight" style={{ marginTop: u(12), fontSize: u(44) }}>B+</span>
          </div>
          <div className="bg-periwinkle-pastel" style={{ padding: u(16), borderRadius: u(24) }}>
            <span className="font-semibold text-ink-muted" style={{ fontSize: u(13) }}>Emergency contact</span>
            <p className="font-bold" style={{ marginTop: u(12), fontSize: u(15) }}>Priya · Mother</p>
            <p className="font-semibold" style={{ fontSize: u(14) }}>+91 98••• ••210</p>
          </div>
        </div>

        <p className="font-bold tracking-wide text-ink-muted uppercase" style={{ marginTop: u(20), fontSize: u(12) }}>Critical alerts</p>
        <div className="flex flex-wrap" style={{ marginTop: u(8), gap: u(8) }}>
          <span className="bg-rose-pastel font-bold text-rose" style={{ padding: `${u(8)} ${u(12)}`, borderRadius: u(12), fontSize: u(13) }}>
            Severe penicillin allergy
          </span>
          <span className="bg-[#FFF1CC] font-bold text-[#7A5600]" style={{ padding: `${u(8)} ${u(12)}`, borderRadius: u(12), fontSize: u(13) }}>
            Type 1 diabetes
          </span>
        </div>

        <div className="flex items-center bg-bg text-ink-muted" style={{ marginTop: u(20), gap: u(12), padding: `${u(12)} ${u(16)}`, borderRadius: u(16), fontSize: u(13) }}>
          <Icon name="lock" className="size-[4.2cqw] shrink-0" />
          <span className="flex-1">Full record stays private</span>
          <Icon name="arrow" className="size-[4.75cqw] shrink-0 text-ink" />
        </div>
      </figure>

      {/* Floating chip: centred under the card on phones, so it sits the same on every screen width. */}
      <div
        className="hero-chip absolute inset-x-0 bottom-0 mx-auto flex w-fit -rotate-[4deg] items-center bg-navy whitespace-nowrap text-white shadow-[0_18px_40px_-14px_rgba(23,26,46,.55)] sm:right-auto sm:bottom-4 sm:left-[-10%] sm:mx-0"
        style={{ gap: u(12), padding: `${u(14)} ${u(16)}`, borderRadius: u(16) }}
      >
        <span className="flex items-center justify-center bg-white/10" style={{ width: u(36), height: u(36), borderRadius: u(12) }}>
          <Icon name="scan" className="size-[5.25cqw]" />
        </span>
        <span>
          <span className="block font-bold" style={{ fontSize: u(14) }}>Tap or scan</span>
          <span className="block opacity-80" style={{ fontSize: u(12.5) }}>Works with the tag or printed QR</span>
        </span>
      </div>
    </div>
  );
}
