/**
 * Seeds a realistic demo dataset.
 *
 *   npm run db:seed            # refuses if the database already has users
 *   npm run db:seed -- --reset # wipes every table first
 */
import '../env.js';
import { PasswordHasher } from '@nestjs/authentication';
import { sql } from 'drizzle-orm';
import { drizzle } from 'drizzle-orm/node-postgres';
import { migrate } from 'drizzle-orm/node-postgres/migrator';
import { copyFileSync, existsSync, mkdirSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { newId } from '../common/ids.js';
import { formatMinor } from '../common/money.js';
import { publicWinnerLabel } from '../common/dto.js';
import {
  admins,
  auctions,
  bidEntries,
  faqs,
  notifications,
  paymentIntents,
  supportTickets,
  tickets,
  users,
  winners,
  type PaymentIntentRow,
} from './schema.js';

const db = drizzle(process.env.DATABASE_URL!);
const hasher = new PasswordHasher();
const reset = process.argv.includes('--reset');
const now = Date.now();
const H = 3600_000;
const D = 24 * H;
const at = (offsetMs: number) => new Date(now + offsetMs);

// Deterministic randomness so every seed produces the same market.
let state = 20261208;
function rand() {
  state = (state + 0x6d2b79f5) | 0;
  let t = Math.imul(state ^ (state >>> 15), 1 | state);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}
const pick = <T>(items: T[]) => items[Math.floor(rand() * items.length)];

async function nextval(seq: string): Promise<string> {
  const res = await db.execute<{ n: string }>(sql.raw(`select nextval('${seq}') as n`));
  return res.rows[0].n;
}

// ---------------------------------------------------------------------------

async function main() {
  await migrate(db, { migrationsFolder: join(process.cwd(), 'drizzle') });

  const [{ n: existingUsers }] = (await db.execute<{ n: number }>(sql`select count(*)::int as n from users`)).rows;
  if (existingUsers > 0 && !reset) {
    console.log('Database already has data. Run `npm run db:seed -- --reset` to wipe and reseed.');
    process.exit(1);
  }
  if (reset) {
    await db.execute(sql`truncate audit_logs, notifications, winners, bid_entries, tickets, payment_intents,
      support_tickets, faqs, device_tokens, password_resets, otp_challenges, auctions, admins, users restart identity cascade`);
    for (const seq of ['ticket_ref_seq', 'receipt_ref_seq']) await db.execute(sql.raw(`alter sequence ${seq} restart with 87000`));
    await db.execute(sql.raw(`alter sequence support_ref_seq restart with 100`));
    await db.execute(sql.raw(`alter sequence lot_ref_seq restart with 22`));
  }

  // Product photography from the Flutter app's bundled assets.
  const source = join(process.cwd(), '..', 'assets', 'images', 'products');
  const target = join(process.cwd(), 'uploads', 'products');
  mkdirSync(target, { recursive: true });
  if (existsSync(source)) {
    for (const file of readdirSync(source)) copyFileSync(join(source, file), join(target, file));
  }
  const img = (file: string) => `/uploads/products/${file}`;

  // ------------------------------------------------------------------ admins
  const adminEmail = process.env.ADMIN_EMAIL ?? 'admin@natilotto.et';
  const adminPassword = process.env.ADMIN_PASSWORD;
  if (!adminPassword || adminPassword.length < 10) throw new Error('Set ADMIN_PASSWORD (10+ chars) in .env');
  await db.insert(admins).values([
    { id: newId('adm'), email: adminEmail, fullName: 'Platform Owner', role: 'super_admin', passwordHash: await hasher.hash(adminPassword) },
  ]);

  // ------------------------------------------------------------------- users
  const dawitId = 'usr_demo_dawit';
  const named = [
    { id: dawitId, fullName: 'Dawit Tadesse', phoneE164: '+251911245678', email: 'dawit.tadesse@example.et', password: 'DemoUser123', consent: true },
    { id: newId('usr'), fullName: 'Mekdes Girma', phoneE164: '+251911300401', email: 'mekdes.g@example.et', consent: true },
    { id: newId('usr'), fullName: 'Yohannes Mulugeta', phoneE164: '+251912552210', email: null, consent: true, city: 'Hawassa' },
    { id: newId('usr'), fullName: 'Hanna Tesfaye', phoneE164: '+251912987654', email: 'hanna.tesfaye@example.et', consent: false, city: 'Bahir Dar' },
    { id: newId('usr'), fullName: 'Tsihon Bekele', phoneE164: '+251913004411', email: 'selam.b@example.et', consent: true },
  ];
  const firstNames = ['Abebe', 'Almaz', 'Bereket', 'Biniam', 'Eden', 'Fikirte', 'Getachew', 'Hiwot', 'Kalkidan', 'Lidya', 'Meron', 'Nahom', 'Rahel', 'Robel', 'Saron', 'Tigist', 'Tsion', 'Yared', 'Yonas', 'Zerihun'];
  const lastNames = ['Alemu', 'Assefa', 'Ayele', 'Bekele', 'Desta', 'Gebre', 'Haile', 'Kebede', 'Lemma', 'Mekonnen', 'Negash', 'Tesfaye', 'Wolde', 'Worku'];
  const cities = ['Addis Ababa', 'Addis Ababa', 'Addis Ababa', 'Adama', 'Hawassa', 'Bahir Dar', 'Mekelle', 'Dire Dawa', 'Gondar', 'Jimma'];
  const crowd = Array.from({ length: 36 }, (_, i) => ({
    id: newId('usr'),
    fullName: `${pick(firstNames)} ${pick(lastNames)}`,
    phoneE164: `+2519${String(20000000 + i * 271_3 + Math.floor(rand() * 2000)).padStart(8, '0')}`,
    email: null as string | null,
    consent: rand() > 0.4,
    city: pick(cities),
  }));

  const userRows = [...named, ...crowd].map((u, i) => ({
    id: u.id,
    fullName: u.fullName,
    phoneE164: u.phoneE164,
    email: u.email,
    city: 'city' in u && u.city ? u.city : 'Addis Ababa',
    phoneVerified: true,
    kycStatus: i < 3 ? ('verified' as const) : rand() > 0.3 ? ('verified' as const) : ('pending_review' as const),
    winnerPublicConsent: u.consent,
    createdAt: at(-(5 + Math.floor(rand() * 60)) * D),
  }));
  await db.insert(users).values(userRows);
  await db.execute(sql`update users set password_hash = ${await hasher.hash('DemoUser123')} where id = ${dawitId}`);
  const [mekdes, yohannes, hanna] = [named[1], named[2], named[3]];
  const crowdIds = crowd.map((c) => c.id);

  // ---------------------------------------------------------------- auctions
  type Seed = Omit<typeof auctions.$inferInsert, 'lotCode'> & { lotCode: string };
  const catalogue: Seed[] = [
    {
      id: 'auc_tang_ev_suv', lotCode: 'LOT-2026-021', title: '2026 BYD Tang Flagship EV SUV',
      subtitle: 'AWD Dual-Motor • 7-Seat Executive • 530 km Range',
      description: 'Flagship all-wheel-drive 7-seat luxury electric SUV with panoramic glass roof, Napa leather cabin, duty cleared, and Bole flagship showroom delivery.',
      category: 'vehicles', status: 'live', retailValueEtb: 6_450_000, images: [img('luxury_suv_ev.jpg')],
      condition: 'Brand New, 0 km Odometer', warrantySummary: '6-Year / 150,000 km Battery & Drivetrain Warranty',
      specs: [
        { label: 'Powertrain', value: 'Dual-Motor AWD (510 HP)' }, { label: 'Range', value: '530 km CLTC + Fast DC' },
        { label: 'Interior', value: '7-Seat Napa Leather + Panorama' }, { label: 'Registration', value: 'Duty Cleared in Ethiopia' },
      ],
      opensAt: at(-1 * D), closesAt: at(3 * D + 11 * H), createdAt: at(-1 * D), isFeatured: true, isSuperBid: true, superRunMinutes: 4 * 24 * 60,
    },
    {
      id: 'auc_byd_dolphin', lotCode: 'LOT-2026-015', title: 'BYD Dolphin City EV Hatchback',
      subtitle: '2026 Urban Edition • 405 km CLTC Range',
      description: 'Zero-emission 2026 BYD Dolphin electric hatchback with customs clearance, home charger, and Bole showroom registration.',
      category: 'vehicles', status: 'queued', queuePosition: 1, retailValueEtb: 3_450_000, images: [img('byd_dolphin_ev.jpg')],
      condition: 'Brand New, 0 km Odometer', warrantySummary: '5-Year / 120,000 km Battery & Drivetrain Warranty',
      specs: [
        { label: 'Drivetrain', value: 'Pure Electric (44.9 kWh)' }, { label: 'Range', value: '405 km City/Highway' },
        { label: 'Charging', value: 'DC Fast + 7kW Home Charger' }, { label: 'Registration', value: 'Duty Cleared in Ethiopia' },
      ],
      opensAt: at(0), closesAt: at(3 * D), createdAt: at(-2 * D), isSuperBid: true, superRunMinutes: 3 * 24 * 60,
    },
    {
      id: 'auc_macbook_m3', lotCode: 'LOT-2026-014', title: 'MacBook Air 15" M3 (Midnight)',
      subtitle: '16GB Unified Memory • 512GB SSD',
      description: 'Factory-sealed Apple MacBook Air 15-inch (M3, Midnight) with official warranty and Addis Ababa pickup or insured courier.',
      category: 'electronics', status: 'live', retailValueEtb: 285_000, images: [img('macbook_air_m3.jpg')],
      condition: 'Brand New, Factory Sealed', warrantySummary: '1-Year Apple International Warranty + Nati Care',
      specs: [
        { label: 'Processor', value: 'Apple M3 8-Core CPU' }, { label: 'Memory', value: '16GB Unified RAM' },
        { label: 'Storage', value: '512GB NVMe SSD' }, { label: 'Display', value: '15.3" Liquid Retina' },
        { label: 'Delivery', value: 'Addis Ababa & Regional' },
      ],
      opensAt: at(-2 * D), closesAt: at(4 * H + 38 * 60_000), createdAt: at(-2 * D), isFeatured: true,
    },
    {
      id: 'auc_iphone_16_pm', lotCode: 'LOT-2026-016', title: 'iPhone 16 Pro Max 256GB',
      subtitle: 'Desert Titanium • Dual eSIM Unlocked',
      description: 'Factory unlocked iPhone 16 Pro Max compatible with Ethio Telecom and Safaricom Ethiopia 5G.',
      category: 'electronics', status: 'live', retailValueEtb: 215_000, images: [img('iphone_16_pro_max.jpg'), img('iphone_lineup.jpg')],
      condition: 'Brand New, Sealed Retail Box', warrantySummary: '12-Month Official Replacement Warranty',
      specs: [
        { label: 'Storage', value: '256GB NVMe' }, { label: 'Display', value: '6.9" Super Retina XDR 120Hz' },
        { label: 'Network', value: '5G Unlocked (ET & Safaricom)' }, { label: 'Finish', value: 'Desert Titanium' },
      ],
      opensAt: at(-1 * D), closesAt: at(45 * 60_000), createdAt: at(-1 * D), isAdminFlash: true, flashMinutes: 120,
      preFlashClosesAt: at(2 * D),
    },
    {
      id: 'auc_ps5_slim', lotCode: 'LOT-2026-017', title: 'PlayStation 5 Slim + Extra Controller',
      subtitle: '1TB Disc Edition • Dual Wireless Bundle',
      description: 'Next-generation 4K gaming bundle including two DualSense wireless controllers and official power voltage protection for Ethiopia.',
      category: 'gaming', status: 'live', retailValueEtb: 118_000, images: [img('ps5_slim.jpg')],
      condition: 'Brand New, Sealed Bundle', warrantySummary: '1-Year Hardware Warranty',
      specs: [
        { label: 'Storage', value: '1TB Ultra-High Speed SSD' }, { label: 'Output', value: '4K HDR up to 120Hz' },
        { label: 'Included', value: '2x Wireless Controllers' },
      ],
      opensAt: at(-18 * H), closesAt: at(19 * H + 45 * 60_000), createdAt: at(-18 * H),
    },
    {
      id: 'auc_scooter', lotCode: 'LOT-2026-018', title: 'Niu Commuter Electric Scooter Pro',
      subtitle: 'Midnight Navy • 65 km Range • Dual Disc Brake',
      description: 'Foldable urban commuter electric scooter built for Addis Ababa paved avenues, complete with regenerative braking and helmet.',
      category: 'vehicles', status: 'live', retailValueEtb: 92_000, images: [img('electric_scooter.jpg')],
      condition: 'Brand New, Inspected & Ready', warrantySummary: '18-Month Motor & Battery Warranty',
      specs: [
        { label: 'Top Speed', value: '32 km/h (3 Ride Modes)' }, { label: 'Range', value: 'Up to 65 km per charge' },
        { label: 'Safety', value: 'Front & Rear Disc + LED Halo' },
      ],
      opensAt: at(-10 * H), closesAt: at(1 * D + 8 * H), createdAt: at(-10 * H),
    },
    {
      id: 'auc_espresso', lotCode: 'LOT-2026-019', title: 'Barista Pro Stainless Espresso Station',
      subtitle: 'Dual-Boiler • Built-In Conical Burr Grinder',
      description: 'Dual-boiler stainless espresso station built for 220V–240V local power with commercial 58mm portafilter.',
      category: 'home_living', status: 'live', retailValueEtb: 145_000, images: [img('espresso_machine.jpg')],
      condition: 'Brand New, 220V–240V Local Spec', warrantySummary: '2-Year Authorized Service Warranty',
      specs: [
        { label: 'Pressure', value: '15-Bar Italian Pump' }, { label: 'Power', value: '220V–240V / 50Hz Ethiopia Spec' },
        { label: 'Grinder', value: '18-Step Conical Steel Burr' },
      ],
      opensAt: at(-1 * D), closesAt: at(1 * H + 35 * 60_000), createdAt: at(-4 * D), isAdminFlash: true, flashMinutes: 360,
      preFlashClosesAt: at(3 * D),
    },
    {
      id: 'auc_oled_tv', lotCode: 'LOT-2026-020', title: 'Samsung 65" S95D 4K OLED Smart TV',
      subtitle: 'Glare-Free Display • Dolby Atmos • 144Hz',
      description: 'Cinema-grade 65-inch 4K OLED television with wall bracket and surge protection.',
      category: 'electronics', status: 'upcoming', retailValueEtb: 310_000, images: [img('oled_tv_65.jpg')],
      condition: 'Brand New, Factory Sealed', warrantySummary: '2-Year Panel & Electronics Warranty',
      specs: [
        { label: 'Panel', value: '65" 4K Self-Lit OLED' }, { label: 'Audio', value: '70W 4.2.2ch Dolby Atmos' },
        { label: 'Warranty', value: '2 Years Official Service' },
      ],
      opensAt: at(14 * H), closesAt: at(4 * D), createdAt: at(-3 * H),
    },
    {
      id: 'auc_watch_closed', lotCode: 'LOT-2026-011', title: 'Tissot Heritage Gold Chronograph',
      subtitle: 'Swiss Automatic • Sapphire Crystal', description: 'Settled lot verified by Nati Lotto audit closure.',
      category: 'luxury', status: 'completed', retailValueEtb: 165_000, images: [img('chronograph_watch.jpg')],
      condition: 'Brand New, Box & Papers', warrantySummary: '2-Year Swiss Manufacturer Warranty',
      specs: [
        { label: 'Movement', value: 'Swiss Automatic Chronograph' }, { label: 'Case', value: '42mm Brushed Steel & 18k PVD' },
        { label: 'Water Resist', value: '100m / 10 ATM' },
      ],
      opensAt: at(-7 * D), closesAt: at(-1 * D), createdAt: at(-7 * D), settledAt: at(-1 * D),
    },
    {
      id: 'auc_prev_mac', lotCode: 'LOT-2026-009', title: 'MacBook Air 15" M3',
      subtitle: 'Previous drop • 8GB / 256GB', description: 'Earlier MacBook Air drop, settled and collected.',
      category: 'electronics', status: 'completed', retailValueEtb: 280_000, images: [img('macbook_air_m3.jpg')],
      condition: 'Brand New', warrantySummary: '1-Year Apple Warranty', specs: [],
      opensAt: at(-12 * D), closesAt: at(-5 * D), createdAt: at(-12 * D), settledAt: at(-5 * D),
    },
    {
      id: 'auc_prev_ps5', lotCode: 'LOT-2026-006', title: 'PlayStation 5 Slim Bundle',
      subtitle: 'Previous drop • Disc Edition', description: 'Earlier PlayStation drop, settled and verified.',
      category: 'gaming', status: 'completed', retailValueEtb: 118_000, images: [img('ps5_slim.jpg')],
      condition: 'Brand New', warrantySummary: '1-Year Hardware Warranty', specs: [],
      opensAt: at(-16 * D), closesAt: at(-9 * D), createdAt: at(-16 * D), settledAt: at(-9 * D),
    },
  ];
  await db.insert(auctions).values(catalogue);

  // -------------------------------------------------------------------- bids
  const methods: PaymentIntentRow['method'][] = ['telebirr', 'telebirr', 'telebirr', 'cbe_birr', 'chapa', 'bank_card'];
  type Placed = { bidId: string; userId: string; minor: number; createdAt: Date; ref: string };
  const placedByAuction = new Map<string, Placed[]>();

  async function place(auctionId: string, userId: string, minor: number, when: Date, method = pick(methods)) {
    const [r, t] = [await nextval('receipt_ref_seq'), await nextval('ticket_ref_seq')];
    const intentId = newId('pay');
    const prefix = { telebirr: 'TELEBIRR', cbe_birr: 'CBEBIRR', chapa: 'CHAPA', bank_card: 'CARD', wallet: 'WALLET' }[method];
    await db.insert(paymentIntents).values({
      id: intentId, userId, auctionId, idempotencyKey: `seed_${intentId}`, method, amountMinor: 5000,
      bidAmount: formatMinor(minor), status: 'verified', receiptId: `RCP-2026-${r}`,
      providerReference: `${prefix}-${r}`, verifiedAt: when, createdAt: when,
    });
    const ticketId = newId('tkt');
    const ref = `NL-TKT-${t}`;
    await db.insert(tickets).values({ id: ticketId, reference: ref, userId, auctionId, paymentIntentId: intentId, issuedAt: when });
    const bidId = newId('bid');
    await db.insert(bidEntries).values({
      id: bidId, ticketId, userId, auctionId, amount: formatMinor(minor), status: 'currently_unique', createdAt: when,
    });
    const list = placedByAuction.get(auctionId) ?? [];
    list.push({ bidId, userId, minor, createdAt: when, ref });
    placedByAuction.set(auctionId, list);
    return ref;
  }

  /** A member who hasn't used this number on this lot yet (one use each). */
  const fresh = (auctionId: string, minor: number) => {
    const taken = new Set(
      (placedByAuction.get(auctionId) ?? []).filter((p) => p.minor === minor).map((p) => p.userId),
    );
    const free = crowdIds.filter((id) => !taken.has(id));
    return pick(free.length ? free : crowdIds);
  };

  /** A crowd that piles onto small amounts, the way real players do. */
  async function market(
    auction: Seed,
    bids: number,
    hot: Record<number, number> = {},
    opts: { min?: number; exclude?: number[] } = {},
  ) {
    const start = (auction.opensAt as Date).getTime();
    const end = Math.min((auction.closesAt as Date).getTime(), now - 60_000);
    const when = () => new Date(start + rand() * Math.max(end - start, 60_000));
    for (const [minor, count] of Object.entries(hot)) {
      for (let i = 0; i < count; i++) await place(auction.id!, fresh(auction.id!, Number(minor)), Number(minor), when());
    }
    for (let i = 0; i < bids; i++) {
      const r = rand();
      let minor = r < 0.55 ? 1 + Math.floor(rand() * 60) : r < 0.85 ? 60 + Math.floor(rand() * 440) : 500 + Math.floor(rand() * 9499);
      if (opts.min && minor < opts.min) minor = opts.min + Math.floor(rand() * 400);
      while (opts.exclude?.includes(minor)) minor += 1;
      minor = Math.min(minor, 9999);
      await place(auction.id!, fresh(auction.id!, minor), minor, when());
    }
  }

  const byId = Object.fromEntries(catalogue.map((a) => [a.id!, a]));
  await market(byId.auc_tang_ev_suv, 120, { 1: 9, 2: 6, 3: 4, 5: 3 });
  await market(byId.auc_macbook_m3, 70, { 1: 14, 2: 9, 5: 6, 10: 5, 15: 3, 25: 4 }, { exclude: [135] });
  await market(byId.auc_iphone_16_pm, 55, { 1: 19, 2: 12, 10: 5, 88: 2, 240: 1 });
  await market(byId.auc_ps5_slim, 28, { 1: 7, 15: 2 });
  await market(byId.auc_scooter, 22);
  await market(byId.auc_espresso, 30);
  await market(byId.auc_watch_closed, 60, { 1: 6, 2: 4, 36: 2 }, { min: 38 });
  await market(byId.auc_prev_mac, 70, { 1: 8, 2: 5 }, { min: 115 });
  await market(byId.auc_prev_ps5, 45, { 1: 5 }, { min: 64 });

  // Dawit's own story: unique on the MacBook, matched on the iPhone, lost the watch.
  await place('auc_macbook_m3', dawitId, 135, at(-3 * H), 'telebirr');
  await place('auc_iphone_16_pm', dawitId, 240, at(-6 * H), 'cbe_birr');
  await place('auc_watch_closed', dawitId, 84, at(-2 * D), 'chapa');
  // The watch, MacBook and PS5 winners' bids.
  await place('auc_watch_closed', mekdes.id, 37, at(-3 * D));
  await place('auc_prev_mac', yohannes.id, 114, at(-6 * D));
  await place('auc_prev_ps5', hanna.id, 63, at(-10 * D));

  // Statuses: live lots are provisional, completed lots are settled.
  for (const auction of catalogue) {
    const placed = placedByAuction.get(auction.id!) ?? [];
    const counts = new Map<number, number>();
    for (const p of placed) counts.set(p.minor, (counts.get(p.minor) ?? 0) + 1);
    const participants = new Set(placed.map((p) => p.userId)).size;
    await db.execute(sql`update auctions set tickets_issued = ${placed.length}, participants_count = ${participants} where id = ${auction.id}`);

    if (auction.status === 'completed') {
      const winningMinor = [...counts.entries()].filter(([, c]) => c === 1).map(([m]) => m).sort((a, b) => a - b)[0];
      const winning = placed.find((p) => p.minor === winningMinor)!;
      await db.execute(sql`update bid_entries set status = 'not_won', status_updated_at = ${auction.closesAt as Date} where auction_id = ${auction.id}`);
      await db.execute(sql`update bid_entries set status = 'won' where id = ${winning.bidId}`);
      const [w] = (await db.execute<{ full_name: string; city: string; winner_public_consent: boolean }>(
        sql`select full_name, city, winner_public_consent from users where id = ${winning.userId}`,
      )).rows;
      const amount = formatMinor(winningMinor);
      const status = auction.id === 'auc_watch_closed' ? 'delivered' : auction.id === 'auc_prev_mac' ? 'collected' : 'audited';
      await db.insert(winners).values({
        id: newId('win'), auctionId: auction.id!, bidEntryId: winning.bidId, userId: winning.userId,
        winningAmount: amount, status, published: true, winnerDisplayLabel: publicWinnerLabel(w.full_name),
        winnerCity: w.city, publicConsent: w.winner_public_consent, totalVerifiedEntries: placed.length,
        closedAt: auction.closesAt as Date,
      });
      await db.execute(sql`update auctions set winner_summary_text = ${`Settled at ${amount} ETB • Winner Verified`} where id = ${auction.id}`);
      continue;
    }
    // Live: earliest of a duplicated amount was once unique.
    const firstOf = new Map<number, Placed>();
    for (const p of [...placed].sort((a, b) => a.createdAt.getTime() - b.createdAt.getTime())) {
      if (!firstOf.has(p.minor)) firstOf.set(p.minor, p);
    }
    for (const [minor, count] of counts) {
      if (count < 2) continue;
      await db.execute(sql`update bid_entries set status = 'duplicate', status_updated_at = now() - interval '40 minutes'
        where auction_id = ${auction.id} and amount = ${formatMinor(minor)}`);
      await db.execute(sql`update bid_entries set was_previously_unique = true where id = ${firstOf.get(minor)!.bidId}`);
    }
  }

  // ------------------------------------------------------- notifications etc.
  const dawitBids = (await db.execute<{ ref: string; auction_id: string; amount: string }>(sql`
    select t.reference as ref, b.auction_id, b.amount from bid_entries b join tickets t on t.id = b.ticket_id
    where b.user_id = ${dawitId}`)).rows;
  const refFor = (auctionId: string) => dawitBids.find((b) => b.auction_id === auctionId)?.ref ?? null;
  await db.insert(notifications).values([
    { id: newId('ntf'), userId: dawitId, type: 'bid_status_changed', title: 'Bid Status Changed: 2.40 ETB',
      body: `Another participant matched 2.40 ETB on iPhone 16 Pro Max 256GB. Ticket ${refFor('auc_iphone_16_pm')} is now DUPLICATE.`,
      auctionId: 'auc_iphone_16_pm', ticketReference: refFor('auc_iphone_16_pm'), createdAt: at(-42 * 60_000) },
    { id: newId('ntf'), userId: dawitId, type: 'auction_closing_soon', title: 'Closing Soon: iPhone 16 Pro Max',
      body: 'Less than 3 hours left before bid finalization on LOT-2026-016.', auctionId: 'auc_iphone_16_pm', createdAt: at(-2 * H) },
    { id: newId('ntf'), userId: dawitId, type: 'payment_success', title: '50 ETB Telebirr Receipt Confirmed',
      body: `Ticket ${refFor('auc_macbook_m3')} is active on MacBook Air 15" M3.`, auctionId: 'auc_macbook_m3',
      ticketReference: refFor('auc_macbook_m3'), isRead: true, createdAt: at(-3 * H) },
    { id: newId('ntf'), userId: dawitId, type: 'bid_accepted', title: 'Bid Accepted: 1.35 ETB',
      body: 'Your entry on MacBook Air 15" M3 is CURRENTLY UNIQUE. Remember: status can change until closure.',
      auctionId: 'auc_macbook_m3', ticketReference: refFor('auc_macbook_m3'), isRead: true, createdAt: at(-3 * H) },
    { id: newId('ntf'), userId: dawitId, type: 'winner_announced', title: 'Official Winner Announced: Tissot Chronograph',
      body: 'Auction LOT-2026-011 closed and audited. Winning unique lowest bid was 0.37 ETB.', auctionId: 'auc_watch_closed',
      isRead: true, createdAt: at(-1 * D) },
    { id: newId('ntf'), userId: dawitId, type: 'delivery_update', title: 'Addis Ababa Pickup Desk Hours',
      body: 'Bole Medhanialem prize collection desk is open Monday–Saturday 9:00 AM–5:30 PM EAT.', isRead: true, createdAt: at(-2 * D) },
  ]);

  await db.insert(faqs).values([
    { id: newId('faq'), sortOrder: 1, category: 'Auction Rules', question: 'How is a winner selected in Nati Lotto?',
      answer: 'After an auction closes and all payments finalize, the backend counts every accepted bid amount globally across the entire auction. The participant holding the lowest bid amount between 0.01 ETB and 99.99 ETB submitted exactly once wins.' },
    { id: newId('faq'), sortOrder: 2, category: 'Privacy & Fairness', question: 'Why can I not see if a number is unique before paying?',
      answer: 'To keep auctions strictly fair and prevent manipulation, bid frequency is private before submission. Your status (CURRENTLY UNIQUE or DUPLICATE) is calculated and revealed only after your ticket payment is verified and accepted.' },
    { id: newId('faq'), sortOrder: 3, category: 'Payments', question: 'What happens if Telebirr or CBE Birr debits me during a timeout?',
      answer: 'Every checkout uses an idempotency key and server-side verification. If payment succeeds while ticket issuance is interrupted, our reconciliation service safely retries ticket assignment or triggers a full ticket refund.' },
    { id: newId('faq'), sortOrder: 4, category: 'Status Changes', question: 'Why did my CURRENTLY UNIQUE bid change to DUPLICATE?',
      answer: 'Uniqueness is provisional until the auction closes. If another participant later submits an accepted bid for the exact same ETB amount, both bids become DUPLICATE and you receive an immediate alert.' },
    { id: newId('faq'), sortOrder: 5, category: 'Prizes', question: 'Is there any guarantee of winning an auction?',
      answer: 'No. Nati Lotto never guarantees a win. If no bid amount appears exactly once when the auction closes, no winner is declared unless an explicit fallback rule is published for that lot.' },
    { id: newId('faq'), sortOrder: 6, category: 'Super Bid', question: 'What is the Super Bid?',
      answer: 'The Super Bid is our headline lot, usually a car. Only one runs at a time; when it closes, the next Super Bid in the queue opens immediately.' },
  ]);

  await db.insert(supportTickets).values([
    { id: newId('sup'), code: 'SUP-2026-104', userId: dawitId, category: 'winner_or_delivery', subject: 'Regional courier delivery question',
      description: 'Do you cover insured delivery to Hawassa if I win the MacBook?', status: 'resolved',
      adminResponse: 'Yes — insured courier delivery covers Hawassa, Bahir Dar, Adama, Mekelle and Dire Dawa at no cost to winners.',
      respondedAt: at(-3 * D + 2 * H), createdAt: at(-3 * D) },
    { id: newId('sup'), code: 'SUP-2026-105', userId: crowdIds[3], category: 'payment_issue', subject: 'Telebirr charged but no ticket',
      description: 'I paid 50 ETB through Telebirr but the app showed an error. Please check receipt.', status: 'open', createdAt: at(-5 * H) },
  ]);

  await db.execute(sql.raw(`alter sequence support_ref_seq restart with 200`));

  // One payment stuck in reconciliation, for the admin queue.
  const [{ n: r }] = [{ n: await nextval('receipt_ref_seq') }];
  await db.insert(paymentIntents).values({
    id: newId('pay'), userId: crowdIds[3], auctionId: 'auc_ps5_slim', idempotencyKey: 'seed_recon_1', method: 'telebirr',
    amountMinor: 5000, bidAmount: '7.77', status: 'reconciliation_pending', receiptId: `RCP-2026-${r}`,
    providerReference: `TELEBIRR-${r}`, verifiedAt: at(-5 * H), createdAt: at(-5 * H),
  });

  const summary = (await db.execute<{ users: number; auctions: number; bids: number }>(sql`
    select (select count(*)::int from users) as users, (select count(*)::int from auctions) as auctions,
           (select count(*)::int from bid_entries) as bids`)).rows[0];
  console.log(`Seeded ${summary.users} users, ${summary.auctions} auctions, ${summary.bids} bids.`);
  console.log(`Admin sign-in: ${adminEmail} (password from ADMIN_PASSWORD in .env)`);
  console.log('Demo customer: dawit.tadesse@example.et / DemoUser123');
  process.exit(0);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});

