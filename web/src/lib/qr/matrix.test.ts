import { create } from 'qrcode';
import { describe, expect, it } from 'vitest';
import { qrLink } from '../../server/core/ndef';
import { qrMatrix, qrPath, QUIET_ZONE } from './matrix';

describe('QR matrix', () => {
  const url = qrLink('https://meditag-lovat.vercel.app', 'k8Fq2xLm9Pz4Rt7W');

  it('encodes exactly the tag link, with damage-tolerant error correction', () => {
    const code = create(url, { errorCorrectionLevel: 'Q' });
    const text = code.segments.map((s) => Buffer.from((s as unknown as { data: Uint8Array }).data).toString()).join('');
    expect(text).toBe(url);
    expect(qrMatrix(url).size).toBe(code.modules.size);
  });

  it('stays small enough to read from a wallet card', () => {
    expect(qrMatrix(url).size).toBeLessThanOrEqual(37); // version 5 or smaller
  });

  it('draws the finder pattern and leaves the quiet zone empty', () => {
    const m = qrMatrix(url);
    expect([0, 1, 2, 3, 4, 5, 6].every((i) => m.dark(i, 0) && m.dark(0, i))).toBe(true);
    expect(qrPath(m).startsWith(`M${QUIET_ZONE} ${QUIET_ZONE}h1`)).toBe(true);
  });
});
