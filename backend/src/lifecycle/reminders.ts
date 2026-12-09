/**
 * Closing reminders sent to members while a lot is live. Each lot gets each
 * stage at most once, in order; `auctions.reminder_stage` stores the index of
 * the last one sent. The migration 20261210120000_engagement_notifications
 * hard-codes these indexes: keep them in step.
 */
export const REMINDER_STAGES = [
  { beforeCloseMs: 2 * 24 * 3600_000, label: '2 days' },
  { beforeCloseMs: 24 * 3600_000, label: '1 day' },
  { beforeCloseMs: 10 * 3600_000, label: '10 hours' },
  { beforeCloseMs: 3600_000, label: '1 hour' },
  { beforeCloseMs: 30_000, label: '30 seconds' },
] as const;

/**
 * A wake-up scheduled for exactly 30 s before closing can run a moment early
 * by the server's clock; this much slack still counts it as reached.
 */
const CLOCK_SLACK_MS = 2_000;

/**
 * The most urgent stage already reached `remainingMs` before closing, or -1
 * when more than 2 days remain (or the lot has closed).
 */
export function reminderStageFor(remainingMs: number): number {
  if (remainingMs <= 0) return -1;
  let stage = -1;
  REMINDER_STAGES.forEach(({ beforeCloseMs }, index) => {
    if (remainingMs <= beforeCloseMs + CLOCK_SLACK_MS) stage = index;
  });
  return stage;
}

export function reminderText(stage: number, lot: { title: string; lotCode: string }): { title: string; body: string } {
  const { label } = REMINDER_STAGES[stage];
  if (stage === REMINDER_STAGES.length - 1) {
    return {
      title: `30 seconds left: ${lot.title}`,
      body: `Last chance! Bidding on ${lot.lotCode} closes in 30 seconds.`,
    };
  }
  return {
    title: `${label} left: ${lot.title}`,
    body: `Bidding on ${lot.lotCode} closes in ${label}. Pick your lowest unique amount before it ends.`,
  };
}
