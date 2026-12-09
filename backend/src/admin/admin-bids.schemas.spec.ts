import { bidsQuerySchema } from './admin.schemas.js';

describe('bidsQuerySchema sorting', () => {
  it('defaults to ascending bid amount order', () => {
    expect(bidsQuerySchema.parse({}).sort).toBe('amountAsc');
  });

  it('accepts descending bid amount order', () => {
    expect(bidsQuerySchema.parse({ sort: 'amountDesc' }).sort).toBe('amountDesc');
  });
});
