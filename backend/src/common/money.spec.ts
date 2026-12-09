import { canonicalAmount, formatMinor, parseBidAmount } from './money.js';

describe('parseBidAmount', () => {
  it('accepts exact two-decimal amounts in range', () => {
    expect(parseBidAmount('0.01')).toBe('0.01');
    expect(parseBidAmount('1.35')).toBe('1.35');
    expect(parseBidAmount('99.99')).toBe('99.99');
    expect(parseBidAmount(' 05.50 ')).toBe('5.50');
  });

  it('rejects out-of-range, malformed and non-string input', () => {
    for (const bad of ['0.00', '100.00', '1.3', '1', '1.355', '-1.00', 'abc', '', '1,35']) {
      expect(parseBidAmount(bad)).toBeNull();
    }
    expect(parseBidAmount(1.35)).toBeNull();
    expect(parseBidAmount(null)).toBeNull();
  });
});

describe('formatting', () => {
  it('formats minor units and normalises numerics', () => {
    expect(formatMinor(1)).toBe('0.01');
    expect(formatMinor(9999)).toBe('99.99');
    expect(canonicalAmount('01.30')).toBe('1.30');
    expect(canonicalAmount('7')).toBe('7.00');
  });
});
