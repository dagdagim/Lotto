import '../../../core/constants/auction_rules.dart';
import '../domain/models/auction.dart';

/// Clearly labeled development/demo catalog of Ethiopian consumer prizes.
abstract final class DemoCatalog {
  static List<Auction> buildAuctions({DateTime? referenceNow}) {
    final now = referenceNow ?? DateTime.now();

    return [
      Auction(
        id: 'auc_tang_ev_suv',
        lotCode: 'LOT-2026-021',
        title: '2026 BYD Tang Flagship EV SUV',
        subtitle: 'AWD Dual-Motor • 7-Seat Executive • 530 km Range',
        description:
            'Flagship all-wheel-drive 7-seat luxury electric SUV with panoramic glass roof, Napa leather cabin, duty cleared, and Bole flagship showroom delivery.',
        category: AuctionCategory.vehicles,
        status: AuctionStatus.live,
        retailValueEtb: 6450000,
        ticketPriceEtb: AuctionRules.ticketPriceEtb,
        imageAssets: const ['assets/images/products/luxury_suv_ev.jpg'],
        condition: 'Brand New, 0 km Odometer',
        warrantySummary: '6-Year / 150,000 km Battery & Drivetrain Warranty',
        specs: const [
          ProductSpec(label: 'Powertrain', value: 'Dual-Motor AWD (510 HP)'),
          ProductSpec(label: 'Range', value: '530 km CLTC + Fast DC'),
          ProductSpec(
            label: 'Interior',
            value: '7-Seat Napa Leather + Panorama',
          ),
          ProductSpec(label: 'Registration', value: 'Duty Cleared in Ethiopia'),
        ],
        opensAt: now.subtract(const Duration(days: 1)),
        closesAt: now.add(const Duration(days: 3, hours: 11)),
        createdAt: now.subtract(const Duration(days: 1)),
        aggregateStats: const AuctionAggregateStats(
          totalTicketsIssued: 5840,
          uniqueParticipantsCount: 2310,
          isDemoEstimate: true,
        ),
        isFeatured: true,
        isSuperBid: true,
      ),
      Auction(
        id: 'auc_macbook_m3',
        lotCode: 'LOT-2026-014',
        title: 'MacBook Air 15" M3 (Midnight)',
        subtitle: '16GB Unified Memory • 512GB SSD',
        description:
            'Factory-sealed Apple MacBook Air 15-inch (M3, Midnight) with official warranty and Addis Ababa pickup or insured courier.',
        category: AuctionCategory.electronics,
        status: AuctionStatus.live,
        retailValueEtb: 285000,
        ticketPriceEtb: AuctionRules.ticketPriceEtb,
        imageAssets: const ['assets/images/products/macbook_air_m3.jpg'],
        condition: 'Brand New, Factory Sealed',
        warrantySummary: '1-Year Apple International Warranty + Nati Care',
        specs: const [
          ProductSpec(label: 'Processor', value: 'Apple M3 8-Core CPU'),
          ProductSpec(label: 'Memory', value: '16GB Unified RAM'),
          ProductSpec(label: 'Storage', value: '512GB NVMe SSD'),
          ProductSpec(label: 'Display', value: '15.3" Liquid Retina'),
          ProductSpec(label: 'Delivery', value: 'Addis Ababa & Regional'),
        ],
        opensAt: now.subtract(const Duration(days: 2)),
        closesAt: now.add(const Duration(hours: 4, minutes: 38)),
        createdAt: now.subtract(const Duration(days: 2)),
        aggregateStats: const AuctionAggregateStats(
          totalTicketsIssued: 1482,
          uniqueParticipantsCount: 614,
          isDemoEstimate: true,
        ),
        isFeatured: true,
      ),
      Auction(
        id: 'auc_iphone_16_pm',
        lotCode: 'LOT-2026-016',
        title: 'iPhone 16 Pro Max 256GB',
        subtitle: 'Desert Titanium • Dual eSIM Unlocked',
        description:
            'Factory unlocked iPhone 16 Pro Max compatible with Ethio Telecom and Safaricom Ethiopia 5G.',
        category: AuctionCategory.electronics,
        status: AuctionStatus.live,
        retailValueEtb: 215000,
        ticketPriceEtb: AuctionRules.ticketPriceEtb,
        imageAssets: const [
          'assets/images/products/iphone_16_pro_max.jpg',
          'assets/images/products/iphone_lineup.jpg',
        ],
        condition: 'Brand New, Sealed Retail Box',
        warrantySummary: '12-Month Official Replacement Warranty',
        specs: const [
          ProductSpec(label: 'Storage', value: '256GB NVMe'),
          ProductSpec(label: 'Display', value: '6.9" Super Retina XDR 120Hz'),
          ProductSpec(label: 'Network', value: '5G Unlocked (ET & Safaricom)'),
          ProductSpec(label: 'Finish', value: 'Desert Titanium'),
        ],
        opensAt: now.subtract(const Duration(days: 1)),
        closesAt: now.add(const Duration(minutes: 45)),
        createdAt: now.subtract(const Duration(days: 1)),
        aggregateStats: const AuctionAggregateStats(
          totalTicketsIssued: 1940,
          uniqueParticipantsCount: 790,
          isDemoEstimate: true,
        ),
        isNew: true,
        isAdminFlash: true,
        flashDuration: const Duration(hours: 2),
      ),
      Auction(
        id: 'auc_ps5_slim',
        lotCode: 'LOT-2026-017',
        title: 'PlayStation 5 Slim + Extra Controller',
        subtitle: '1TB Disc Edition • Dual Wireless Bundle',
        description:
            'Next-generation 4K gaming bundle including two DualSense wireless controllers and official power voltage protection for Ethiopia.',
        category: AuctionCategory.gaming,
        status: AuctionStatus.live,
        retailValueEtb: 118000,
        ticketPriceEtb: AuctionRules.ticketPriceEtb,
        imageAssets: const ['assets/images/products/ps5_slim.jpg'],
        condition: 'Brand New, Sealed Bundle',
        warrantySummary: '1-Year Hardware Warranty',
        specs: const [
          ProductSpec(label: 'Storage', value: '1TB Ultra-High Speed SSD'),
          ProductSpec(label: 'Output', value: '4K HDR up to 120Hz'),
          ProductSpec(label: 'Included', value: '2x Wireless Controllers'),
        ],
        opensAt: now.subtract(const Duration(hours: 18)),
        closesAt: now.add(const Duration(hours: 19, minutes: 45)),
        createdAt: now.subtract(const Duration(hours: 18)),
        aggregateStats: const AuctionAggregateStats(
          totalTicketsIssued: 845,
          uniqueParticipantsCount: 388,
          isDemoEstimate: true,
        ),
        isNew: true,
      ),
      Auction(
        id: 'auc_scooter',
        lotCode: 'LOT-2026-018',
        title: 'Niu Commuter Electric Scooter Pro',
        subtitle: 'Midnight Navy • 65 km Range • Dual Disc Brake',
        description:
            'Foldable urban commuter electric scooter built for Addis Ababa paved avenues, complete with regenerative braking and helmet.',
        category: AuctionCategory.vehicles,
        status: AuctionStatus.live,
        retailValueEtb: 92000,
        ticketPriceEtb: AuctionRules.ticketPriceEtb,
        imageAssets: const ['assets/images/products/electric_scooter.jpg'],
        condition: 'Brand New, Inspected & Ready',
        warrantySummary: '18-Month Motor & Battery Warranty',
        specs: const [
          ProductSpec(label: 'Top Speed', value: '32 km/h (3 Ride Modes)'),
          ProductSpec(label: 'Range', value: 'Up to 65 km per charge'),
          ProductSpec(label: 'Safety', value: 'Front & Rear Disc + LED Halo'),
        ],
        opensAt: now.subtract(const Duration(hours: 10)),
        closesAt: now.add(const Duration(days: 1, hours: 8)),
        createdAt: now.subtract(const Duration(hours: 10)),
        aggregateStats: const AuctionAggregateStats(
          totalTicketsIssued: 512,
          uniqueParticipantsCount: 245,
          isDemoEstimate: true,
        ),
        isNew: true,
      ),
      Auction(
        id: 'auc_espresso',
        lotCode: 'LOT-2026-019',
        title: 'Barista Pro Stainless Espresso Station',
        subtitle: 'Dual-Boiler • Built-In Conical Burr Grinder',
        description:
            'Dual-boiler stainless espresso station built for 220V–240V local power with commercial 58mm portafilter.',
        category: AuctionCategory.homeLiving,
        status: AuctionStatus.live,
        retailValueEtb: 145000,
        ticketPriceEtb: AuctionRules.ticketPriceEtb,
        imageAssets: const ['assets/images/products/espresso_machine.jpg'],
        condition: 'Brand New, 220V–240V Local Spec',
        warrantySummary: '2-Year Authorized Service Warranty',
        specs: const [
          ProductSpec(label: 'Pressure', value: '15-Bar Italian Pump'),
          ProductSpec(label: 'Power', value: '220V–240V / 50Hz Ethiopia Spec'),
          ProductSpec(label: 'Grinder', value: '18-Step Conical Steel Burr'),
        ],
        opensAt: now.subtract(const Duration(days: 1)),
        closesAt: now.add(const Duration(hours: 1, minutes: 35)),
        createdAt: now.subtract(const Duration(days: 1)),
        aggregateStats: const AuctionAggregateStats(
          totalTicketsIssued: 630,
          uniqueParticipantsCount: 294,
          isDemoEstimate: true,
        ),
        isAdminFlash: true,
        flashDuration: const Duration(hours: 6),
      ),
      Auction(
        id: 'auc_oled_tv',
        lotCode: 'LOT-2026-020',
        title: 'Samsung 65" S95D 4K OLED Smart TV',
        subtitle: 'Glare-Free Display • Dolby Atmos • 144Hz',
        description:
            'Cinema-grade 65-inch 4K OLED television with wall bracket and surge protection.',
        category: AuctionCategory.electronics,
        status: AuctionStatus.upcoming,
        retailValueEtb: 310000,
        ticketPriceEtb: AuctionRules.ticketPriceEtb,
        imageAssets: const ['assets/images/products/oled_tv_65.jpg'],
        condition: 'Brand New, Factory Sealed',
        warrantySummary: '2-Year Panel & Electronics Warranty',
        specs: const [
          ProductSpec(label: 'Panel', value: '65" 4K Self-Lit OLED'),
          ProductSpec(label: 'Audio', value: '70W 4.2.2ch Dolby Atmos'),
          ProductSpec(label: 'Warranty', value: '2 Years Official Service'),
        ],
        opensAt: now.add(const Duration(hours: 14)),
        closesAt: now.add(const Duration(days: 4)),
        createdAt: now.subtract(const Duration(hours: 3)),
        aggregateStats: const AuctionAggregateStats(
          totalTicketsIssued: 0,
          uniqueParticipantsCount: 0,
          isDemoEstimate: true,
        ),
        isNew: true,
      ),
      Auction(
        id: 'auc_watch_closed',
        lotCode: 'LOT-2026-011',
        title: 'Tissot Heritage Gold Chronograph',
        subtitle: 'Swiss Automatic • Sapphire Crystal',
        description: 'Settled lot verified by Nati Lotto audit closure.',
        category: AuctionCategory.luxury,
        status: AuctionStatus.completed,
        retailValueEtb: 165000,
        ticketPriceEtb: AuctionRules.ticketPriceEtb,
        imageAssets: const ['assets/images/products/chronograph_watch.jpg'],
        condition: 'Brand New, Box & Papers',
        warrantySummary: '2-Year Swiss Manufacturer Warranty',
        specs: const [
          ProductSpec(label: 'Movement', value: 'Swiss Automatic Chronograph'),
          ProductSpec(label: 'Case', value: '42mm Brushed Steel & 18k PVD'),
          ProductSpec(label: 'Water Resist', value: '100m / 10 ATM'),
        ],
        opensAt: now.subtract(const Duration(days: 7)),
        closesAt: now.subtract(const Duration(days: 1)),
        createdAt: now.subtract(const Duration(days: 7)),
        aggregateStats: const AuctionAggregateStats(
          totalTicketsIssued: 1128,
          uniqueParticipantsCount: 472,
          isDemoEstimate: true,
        ),
        winnerSummaryText: 'Settled at 0.37 ETB • Winner Verified',
      ),
    ];
  }

  /// Super Bid lots waiting their turn. Only ONE Super Bid runs at a time:
  /// when the live one finishes, the next lot in this list opens.
  static List<Auction> buildSuperBidQueue({DateTime? referenceNow}) {
    final now = referenceNow ?? DateTime.now();

    return [
      Auction(
        id: 'auc_byd_dolphin',
        lotCode: 'LOT-2026-015',
        title: 'BYD Dolphin City EV Hatchback',
        subtitle: '2026 Urban Edition • 405 km CLTC Range',
        description:
            'Zero-emission 2026 BYD Dolphin electric hatchback with customs clearance, home charger, and Bole showroom registration.',
        category: AuctionCategory.vehicles,
        status: AuctionStatus.upcoming,
        retailValueEtb: 3450000,
        ticketPriceEtb: AuctionRules.ticketPriceEtb,
        imageAssets: const ['assets/images/products/byd_dolphin_ev.jpg'],
        condition: 'Brand New, 0 km Odometer',
        warrantySummary: '5-Year / 120,000 km Battery & Drivetrain Warranty',
        specs: const [
          ProductSpec(label: 'Drivetrain', value: 'Pure Electric (44.9 kWh)'),
          ProductSpec(label: 'Range', value: '405 km City/Highway'),
          ProductSpec(label: 'Charging', value: 'DC Fast + 7kW Home Charger'),
          ProductSpec(label: 'Registration', value: 'Duty Cleared in Ethiopia'),
        ],
        // Only the run length (closesAt - opensAt) matters here: the lot is
        // re-timed to open the moment the previous Super Bid finishes.
        opensAt: now,
        closesAt: now.add(const Duration(days: 3)),
        createdAt: now,
        aggregateStats: const AuctionAggregateStats(
          totalTicketsIssued: 0,
          uniqueParticipantsCount: 0,
          isDemoEstimate: true,
        ),
        isSuperBid: true,
      ),
    ];
  }
}
