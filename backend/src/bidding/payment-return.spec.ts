import { describe, expect, it } from 'vitest';
import { BiddingController } from './bidding.controller.js';
import type { BiddingService } from './bidding.service.js';
import type { PaymentGateway } from './payment-gateway.js';

function controller(status: 'paid' | 'pending' | 'failed' | 'unknown') {
  const bidding = { confirmFromProvider: async () => ({ status }) } as unknown as BiddingService;
  return new BiddingController(bidding, {} as PaymentGateway);
}

describe('payment return page', () => {
  it('sends app payments back into the Android app, falling back to the website', async () => {
    const html = await controller('paid').paymentReturn('pay_abc123', 'app');
    expect(html).toContain('Payment received');
    expect(html).toContain('Go back to the Nati Lotto app');
    expect(html).toContain(
      'intent://payment/pay_abc123#Intent;scheme=natilotto;package=com.natilotto.nati_lotto;' +
        'S.browser_fallback_url=https%3A%2F%2Fnatilotto.pro.et%2F%23%2Fmy-bids;end',
    );
    expect(html).toContain('<script>setTimeout(');
    expect(html).not.toContain('href="https://natilotto.pro.et/#/my-bids"');
  });

  it('keeps website payments on the website', async () => {
    const html = await controller('pending').paymentReturn('pay_abc123');
    expect(html).toContain('href="https://natilotto.pro.et/#/my-bids"');
    expect(html).toContain('Go back to the Nati Lotto tab');
    expect(html).not.toContain('intent://');
    expect(html).not.toContain('<script>');
  });
});
