import { describe, expect, it } from 'vitest';
import { byDateDesc, entryProblems } from '../server/core/records';
import { ageFrom, tagIdFromUrl } from './doctors';

describe('medical records', () => {
  const ok = { type: 'surgery' as const, title: 'Appendix removed', date: '2024-03-02' };
  it('accepts a normal entry', () => expect(entryProblems(ok, '2026-12-10')).toEqual([]));
  it('needs a title and a past date', () => {
    expect(entryProblems({ ...ok, title: ' ' }, '2026-12-10')).toHaveLength(1);
    expect(entryProblems({ ...ok, date: '2027-01-01' }, '2026-12-10')).toEqual(["The date can't be in the future."]);
    expect(entryProblems({ ...ok, date: '' }, '2026-12-10')).toEqual(['Add the date.']);
  });
  it('limits attachments', () => {
    const f = { path: 'u/x', name: 'x.pdf', type: 'application/pdf', size: 1 };
    expect(entryProblems({ ...ok, fileRefs: Array(6).fill(f) }, '2026-12-10')).toHaveLength(1);
  });
  it('sorts newest first', () => {
    expect([{ date: '2020-01-01' }, { date: '2025-05-05' }, { date: '2022-02-02' }].sort(byDateDesc).map((e) => e.date)).toEqual([
      '2025-05-05',
      '2022-02-02',
      '2020-01-01',
    ]);
  });
});

describe('doctor tap', () => {
  it('reads the tag id from the tag link, with or without ?via=qr', () => {
    expect(tagIdFromUrl('https://meditag-lovat.vercel.app/e/k8Fq2xLm9Pz4Rt7W')).toBe('k8Fq2xLm9Pz4Rt7W');
    expect(tagIdFromUrl('https://meditag-lovat.vercel.app/e/k8Fq2xLm9Pz4Rt7W?via=qr')).toBe('k8Fq2xLm9Pz4Rt7W');
    expect(tagIdFromUrl('https://example.com/other')).toBeNull();
    expect(tagIdFromUrl(undefined)).toBeNull();
  });
  it('works out age from date of birth', () => {
    expect(ageFrom('2000-01-01')).toBeGreaterThanOrEqual(26);
    expect(ageFrom(undefined)).toBeNull();
  });
});
