import { beforeEach, describe, expect, it } from 'vitest';
import { clearSessionPrefs, IDLE_LIMIT_MS, idleTooLong, keepsSignedIn, markActive, noteIdleLogout, setKeepSignedIn, takeIdleLogoutNote } from './session';

class MemoryStorage {
  private data = new Map<string, string>();
  getItem = (k: string) => this.data.get(k) ?? null;
  setItem = (k: string, v: string) => void this.data.set(k, v);
  removeItem = (k: string) => void this.data.delete(k);
}

describe('login session rules', () => {
  beforeEach(() => {
    Object.assign(globalThis, { localStorage: new MemoryStorage(), sessionStorage: new MemoryStorage() });
  });

  it('does not stay logged in unless asked', () => {
    expect(keepsSignedIn()).toBe(false);
    setKeepSignedIn(true);
    expect(keepsSignedIn()).toBe(true);
  });

  it('logs out after 30 idle minutes', () => {
    markActive();
    const now = Date.now();
    expect(idleTooLong(now + IDLE_LIMIT_MS - 1000)).toBe(false);
    expect(idleTooLong(now + IDLE_LIMIT_MS + 1000)).toBe(true);
  });

  it('never times out when "Keep me logged in" is on', () => {
    setKeepSignedIn(true);
    markActive();
    expect(idleTooLong(Date.now() + 10 * IDLE_LIMIT_MS)).toBe(false);
  });

  it('starts the clock for logins made before this existed', () => {
    expect(idleTooLong()).toBe(false);
    expect(idleTooLong(Date.now() + IDLE_LIMIT_MS + 1000)).toBe(true);
  });

  it('forgets the choice on log out and shows the idle note once', () => {
    setKeepSignedIn(true);
    clearSessionPrefs();
    expect(keepsSignedIn()).toBe(false);
    noteIdleLogout();
    expect(takeIdleLogoutNote()).toBe(true);
    expect(takeIdleLogoutNote()).toBe(false);
  });
});
