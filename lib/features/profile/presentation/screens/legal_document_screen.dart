import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/widgets/nati_card.dart';

enum LegalDocumentKind { terms, privacy }

class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({super.key, required this.kind});

  final LegalDocumentKind kind;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isTerms = kind == LegalDocumentKind.terms;

    final sections = isTerms
        ? const [
            (
              '1. Eligibility & Participation',
              'Geez Bid is available to residents in Ethiopia aged 18 years or older with a verified +251 mobile number or email account.',
            ),
            (
              '2. Ticket Purchase & Pricing',
              'Every entry ticket costs the price shown on its auction, set per prize and fixed for everyone in that draw, paid directly via authorized payment providers (Telebirr, CBE Birr, Chapa, or card). Each ticket authorizes exactly one accepted bid between 0.01 ETB and 99.99 ETB (two decimals).',
            ),
            (
              '3. Unique Lowest-Bid Determination',
              'A bid is provisionally unique only while exactly one accepted ticket across the entire auction holds that amount. Final winner calculation occurs exclusively on Geez Bid servers after auction closure. Outcomes are never guaranteed; if no unique bid exists, no winner is declared unless stated otherwise for that lot.',
            ),
            (
              '4. Payment Verification & Reconciliation',
              'Tickets are issued only after server-side webhook verification. If a payment succeeds while ticket issuance encounters an interruption, our idempotent reconciliation pipeline either completes ticket issuance or issues an automatic refund of the full ticket price.',
            ),
          ]
        : const [
            (
              '1. Information We Collect',
              'We collect your name, +251 mobile number, email address, payment provider confirmation references, and KYC details solely for account security, receipt issuance, and prize delivery.',
            ),
            (
              '2. Sealed Bid Confidentiality',
              'Individual participant bid amounts and global bid frequency tables are kept strictly confidential. No customer can query bid availability or competitor bid histories before or after an auction.',
            ),
            (
              '3. Winner Announcements',
              'Public winner cards show only initials, city, product prize, and winning bid amount—and only when you opt in to Public Winner Initials Consent in Profile.',
            ),
            (
              '4. Account Deletion',
              'You may request account deletion from Profile at any time. Financial audit records required under Ethiopian commercial regulations are retained strictly in anonymized audit logs.',
            ),
          ];

    return Scaffold(
      appBar: AppBar(
        title: Text(isTerms ? 'Terms & Conditions' : 'Privacy Policy'),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPad = NatiSpacing.pageHorizontalPadding(
              constraints.maxWidth,
            );

            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPad,
                vertical: NatiSpacing.md,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: sections
                        .map(
                          (s) => Padding(
                            padding: const EdgeInsets.only(
                              bottom: NatiSpacing.sm,
                            ),
                            child: NatiCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s.$1, style: textTheme.titleMedium),
                                  const SizedBox(height: NatiSpacing.xs),
                                  Text(s.$2, style: textTheme.bodyLarge),
                                ],
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
