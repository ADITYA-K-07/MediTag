import { create } from "qrcode";

/** A QR code as rows of dark (true) / light (false) modules, without the quiet zone. */
export interface QrMatrix {
  size: number;
  dark: (x: number, y: number) => boolean;
}

/** Light border the scanner needs around the code, in modules (QR spec minimum). */
export const QUIET_ZONE = 4;

/**
 * Error correction level Q survives about 25% damage, so a scratched card or a sticker behind a dirty
 * windscreen still scans. The link is short, so the code stays small enough to read from a wallet card.
 */
export function qrMatrix(text: string): QrMatrix {
  const { modules } = create(text, { errorCorrectionLevel: "Q" });
  return { size: modules.size, dark: (x, y) => Boolean(modules.get(y, x)) };
}

/** One SVG path for all dark modules (with the quiet zone as offset): crisp at any print size. */
export function qrPath(m: QrMatrix): string {
  let d = "";
  for (let y = 0; y < m.size; y++) {
    for (let x = 0; x < m.size; x++) {
      if (m.dark(x, y)) d += `M${x + QUIET_ZONE} ${y + QUIET_ZONE}h1v1h-1z`;
    }
  }
  return d;
}
