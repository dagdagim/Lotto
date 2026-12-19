// One-off setup of the player bot as a Telegram Mini App.
//
//   TELEGRAM_MINIAPP_BOT_TOKEN=... TELEGRAM_MINIAPP_WEBHOOK_SECRET=... \
//   node scripts/telegram-miniapp-setup.mjs https://nati-lotto-api.vercel.app https://nati-lotto.vercel.app/
//
// Sets the chat menu button to open the Mini App, the bot's descriptions and
// /start command, and points the webhook at the API (with the secret Telegram
// will send back on every update). Safe to run again.
const [apiBase, appUrl] = process.argv.slice(2);
const token = process.env.TELEGRAM_MINIAPP_BOT_TOKEN;
const secret = process.env.TELEGRAM_MINIAPP_WEBHOOK_SECRET;
if (!apiBase || !appUrl || !token || !secret) {
  console.error('Usage: TELEGRAM_MINIAPP_BOT_TOKEN=.. TELEGRAM_MINIAPP_WEBHOOK_SECRET=.. node scripts/telegram-miniapp-setup.mjs <api base> <app url>');
  process.exit(1);
}

async function call(method, body) {
  const res = await fetch(`https://api.telegram.org/bot${token}/${method}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });
  const json = await res.json();
  console.log(method.padEnd(24), json.ok ? 'ok' : `FAILED: ${json.description}`);
  if (!json.ok) process.exitCode = 1;
  return json;
}

const me = await call('getMe', {});
await call('setMyName', { name: 'Geez Bid' });
await call('setChatMenuButton', { menu_button: { type: 'web_app', text: 'Play', web_app: { url: appUrl } } });
await call('setMyCommands', { commands: [{ command: 'start', description: 'Open Geez Bid' }] });
await call('setMyShortDescription', { short_description: 'Win prizes with the lowest unique bid. Play right inside Telegram.' });
await call('setMyDescription', {
  description:
    'Geez Bid: pick a prize, choose a bid between 0.01 and 99.99 ETB, and win it if your bid is the lowest that nobody else chose. Tap Play to start.',
});
await call('setWebhook', {
  url: `${apiBase.replace(/\/+$/, '')}/v1/telegram/webhook`,
  secret_token: secret,
  allowed_updates: ['message'],
  drop_pending_updates: true,
});
if (me.ok) console.log(`\nOpen https://t.me/${me.result.username} and tap Play.`);
