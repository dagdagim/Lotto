import { describe, expect, it } from 'vitest';
import { freeTicketsInOrder, isFreePosition } from './loyalty.js';

describe('every 10th ticket is free', () => {
  it('makes the 10th, 20th and 30th tickets free', () => {
    const free = Array.from({ length: 30 }, (_, i) => i + 1).filter(isFreePosition);
    expect(free).toEqual([10, 20, 30]);
    expect(isFreePosition(0)).toBe(false);
  });

  it('counts free tickets inside one order', () => {
    expect(freeTicketsInOrder(0, 9)).toBe(0);
    expect(freeTicketsInOrder(9, 1)).toBe(1); // the 10th alone: a free order
    expect(freeTicketsInOrder(7, 5)).toBe(1); // tickets 8-12, the 10th is free
    expect(freeTicketsInOrder(0, 10)).toBe(1);
    expect(freeTicketsInOrder(10, 9)).toBe(0); // counting starts again
    expect(freeTicketsInOrder(19, 1)).toBe(1); // the 20th
    expect(freeTicketsInOrder(15, 10)).toBe(1); // 16-25 holds only the 20th
  });
});
