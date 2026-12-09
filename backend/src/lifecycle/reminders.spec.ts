import { REMINDER_STAGES, reminderStageFor, reminderText } from './reminders.js';

const S = 1000;
const H = 3600 * S;

describe('reminderStageFor', () => {
  it('is -1 while more than 2 days remain or after closing', () => {
    expect(reminderStageFor(3 * 24 * H)).toBe(-1);
    expect(reminderStageFor(0)).toBe(-1);
    expect(reminderStageFor(-5 * S)).toBe(-1);
  });

  it('picks the most urgent stage already reached', () => {
    expect(reminderStageFor(47 * H)).toBe(0); // 2 days
    expect(reminderStageFor(20 * H)).toBe(1); // 1 day
    expect(reminderStageFor(10 * H)).toBe(2); // 10 hours
    expect(reminderStageFor(59 * 60 * S)).toBe(3); // 1 hour
    expect(reminderStageFor(30 * S)).toBe(4); // 30 seconds
    expect(reminderStageFor(5 * S)).toBe(4);
  });

  it('counts a wake-up a moment before the 30-second mark as reached', () => {
    expect(reminderStageFor(31.5 * S)).toBe(4);
    expect(reminderStageFor(40 * S)).toBe(3);
  });
});

describe('reminderText', () => {
  const lot = { title: 'PS5 Slim', lotCode: 'LOT-2026-006' };

  it('names the time left and the lot', () => {
    expect(reminderText(1, lot).title).toBe('1 day left: PS5 Slim');
    expect(reminderText(1, lot).body).toContain('LOT-2026-006');
  });

  it('makes the last stage a last-chance alert', () => {
    expect(reminderText(REMINDER_STAGES.length - 1, lot).body).toMatch(/^Last chance!/);
  });
});
