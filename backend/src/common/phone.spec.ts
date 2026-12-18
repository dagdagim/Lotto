import { maskPhone, normalizeEthiopianPhone } from './phone.js';
import { publicWinnerLabel } from './dto.js';

describe('normalizeEthiopianPhone', () => {
  it('normalises local, national and international forms', () => {
    expect(normalizeEthiopianPhone('0911223344')).toBe('+251911223344');
    expect(normalizeEthiopianPhone('911223344')).toBe('+251911223344');
    expect(normalizeEthiopianPhone('+251 911 22 33 44')).toBe('+251911223344');
    expect(normalizeEthiopianPhone('251711223344')).toBe('+251711223344');
  });

  it('rejects numbers that are not Ethiopian mobiles', () => {
    expect(normalizeEthiopianPhone('0111223344')).toBeNull();
    expect(normalizeEthiopianPhone('+25191122334')).toBeNull();
    expect(normalizeEthiopianPhone('')).toBeNull();
  });
});

describe('publicWinnerLabel', () => {
  it('shows a first name and last initial only', () => {
    expect(publicWinnerLabel('Selamawit Bekele')).toBe('Selamawit B.');
    expect(publicWinnerLabel('Abebe')).toBe('Abebe');
    expect(publicWinnerLabel('  ')).toBe('Verified Winner');
  });
});

describe('maskPhone', () => {
  it('shows an Ethiopian number in local form with the middle hidden', () => {
    expect(maskPhone('+251911223344')).toBe('091****344');
    expect(maskPhone('+251711223344')).toBe('071****344');
  });

  it('masks other numbers and never reveals a short one', () => {
    expect(maskPhone('+447700900123')).toBe('447******123');
    expect(maskPhone('+12345')).toBe('****');
  });
});
