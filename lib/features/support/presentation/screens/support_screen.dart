import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/utils/etb_formatter.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/nati_button.dart';
import '../../../../core/widgets/nati_card.dart';
import '../../../../core/widgets/nati_skeleton.dart';
import '../../../../core/widgets/nati_status_badge.dart';
import '../../../../core/widgets/nati_text_field.dart';
import '../../../../core/widgets/nati_logo_loader.dart';
import '../../domain/models/support_models.dart';
import '../providers/support_providers.dart';

class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController();
  final _referenceController = TextEditingController();
  final _descriptionController = TextEditingController();
  SupportIssueCategory _category = SupportIssueCategory.paymentIssue;
  bool _submitting = false;

  @override
  void dispose() {
    _subjectController.dispose();
    _referenceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submitTicket() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final created = await ref
          .read(supportTicketsProvider.notifier)
          .submitIssue(
            category: _category,
            subject: _subjectController.text,
            description: _descriptionController.text,
            referenceCode: _referenceController.text,
          );
      _subjectController.clear();
      _referenceController.clear();
      _descriptionController.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Support request ${created.id} submitted.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final faqsAsync = ref.watch(supportFaqsProvider);
    final ticketsAsync = ref.watch(supportTicketsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Help & Support')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPad = NatiSpacing.pageHorizontalPadding(
              constraints.maxWidth,
            );
            final maxWidth = NatiSpacing.maxContentWidth(constraints.maxWidth);

            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPad,
                vertical: NatiSpacing.md,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: maxWidth > 760 ? 760 : maxWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      NatiCard(
                        backgroundColor: colors.inkDark,
                        borderColor: colors.inkDark,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Customer Desk • Addis Ababa',
                              style: textTheme.titleLarge?.copyWith(
                                color: colors.onInkDark,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Mon–Sat • 8:30 AM – 6:30 PM EAT',
                              style: textTheme.bodyMedium?.copyWith(
                                color: colors.onInkDark.withValues(alpha: 0.8),
                              ),
                            ),
                            const SizedBox(height: NatiSpacing.sm),
                            Wrap(
                              spacing: NatiSpacing.sm,
                              runSpacing: NatiSpacing.xs,
                              children: [
                                NatiStatusBadge(
                                  label: 'support@natilotto.et',
                                  tone: NatiBadgeTone.cobalt,
                                  icon: LucideIcons.mail,
                                ),
                                NatiStatusBadge(
                                  label: '+251 11 667 8900',
                                  tone: NatiBadgeTone.success,
                                  icon: LucideIcons.phone,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: NatiSpacing.lg),
                      Text(
                        'Frequently Asked Questions',
                        style: textTheme.titleLarge,
                      ),
                      const SizedBox(height: NatiSpacing.sm),
                      faqsAsync.when(
                        loading: () => const NatiPageLoader(size: 44),
                        error: (_, __) => const SizedBox.shrink(),
                        data: (faqs) => Column(
                          children: faqs
                              .map(
                                (faq) => Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: NatiSpacing.xs,
                                  ),
                                  child: NatiCard(
                                    padding: EdgeInsets.zero,
                                    child: ExpansionTile(
                                      trailing: Icon(
                                        LucideIcons.chevronDown,
                                        size: 18,
                                        color: colors.textSecondary,
                                      ),
                                      title: Text(
                                        faq.question,
                                        style: textTheme.titleMedium,
                                      ),
                                      subtitle: Text(
                                        faq.category,
                                        style: textTheme.labelSmall?.copyWith(
                                          color: colors.accentText,
                                        ),
                                      ),
                                      childrenPadding:
                                          const EdgeInsets.fromLTRB(
                                            NatiSpacing.md,
                                            0,
                                            NatiSpacing.md,
                                            NatiSpacing.md,
                                          ),
                                      children: [
                                        Text(
                                          faq.answer,
                                          style: textTheme.bodyMedium?.copyWith(
                                            color: colors.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                      const SizedBox(height: NatiSpacing.lg),
                      Text(
                        'Report Payment, Ticket, or Bid Issue',
                        style: textTheme.titleLarge,
                      ),
                      const SizedBox(height: NatiSpacing.sm),
                      NatiCard(
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Issue Category',
                                style: textTheme.labelLarge,
                              ),
                              const SizedBox(height: NatiSpacing.xs),
                              Wrap(
                                spacing: NatiSpacing.xs,
                                runSpacing: NatiSpacing.xs,
                                children: SupportIssueCategory.values.map((
                                  cat,
                                ) {
                                  final selected = _category == cat;
                                  return ChoiceChip(
                                    label: Text(cat.label),
                                    selected: selected,
                                    onSelected: (_) =>
                                        setState(() => _category = cat),
                                    selectedColor: colors.accentTint,
                                    labelStyle: textTheme.labelSmall?.copyWith(
                                      color: selected
                                          ? colors.onAccentTint
                                          : colors.textSecondary,
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: NatiSpacing.md),
                              NatiTextField(
                                controller: _subjectController,
                                label: 'Subject',
                                hintText:
                                    'e.g. Telebirr payment pending review',
                                validator: (v) =>
                                    Validators.validateRequiredText(
                                      v,
                                      fieldLabel: 'a subject',
                                    ),
                              ),
                              const SizedBox(height: NatiSpacing.md),
                              NatiTextField(
                                controller: _referenceController,
                                label: 'Ticket or Receipt Reference (Optional)',
                                hintText: 'NL-TKT-89241 or RCP-2026-88412',
                                helperText:
                                    'Include a ticket or payment reference if applicable.',
                              ),
                              const SizedBox(height: NatiSpacing.md),
                              NatiTextField(
                                controller: _descriptionController,
                                label: 'Describe What Happened',
                                hintText:
                                    'Share the payment method, approximate time, and issue details.',
                                maxLines: 4,
                                validator: (v) =>
                                    Validators.validateRequiredText(
                                      v,
                                      fieldLabel: 'details',
                                      minLength: 10,
                                    ),
                              ),
                              const SizedBox(height: NatiSpacing.md),
                              NatiButton(
                                label: 'Submit Support Request',
                                icon: LucideIcons.send,
                                isLoading: _submitting,
                                onPressed: _submitTicket,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: NatiSpacing.lg),
                      Text('Your Recent Tickets', style: textTheme.titleLarge),
                      const SizedBox(height: NatiSpacing.sm),
                      ticketsAsync.when(
                        loading: () => const NatiSkeletonBox(height: 80),
                        error: (_, __) => const SizedBox.shrink(),
                        data: (tickets) => Column(
                          children: tickets
                              .map(
                                (t) => Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: NatiSpacing.xs,
                                  ),
                                  child: NatiCard(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                t.subject,
                                                style: textTheme.titleMedium,
                                              ),
                                            ),
                                            NatiStatusBadge(
                                              label: t.id,
                                              tone: NatiBadgeTone.dark,
                                              icon: LucideIcons.tag,
                                              compact: true,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${t.category.label} • ${t.statusLabel}',
                                          style: textTheme.labelSmall?.copyWith(
                                            color: colors.accentText,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          t.description,
                                          style: textTheme.bodyMedium,
                                        ),
                                        if (t.adminResponse != null) ...[
                                          const SizedBox(height: 8),
                                          Container(
                                            width: double.infinity,
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: colors.surfaceMuted,
                                              borderRadius: NatiRadii.borderSm,
                                            ),
                                            child: Text(
                                              'Nati Lotto Support: ${t.adminResponse}',
                                              style: textTheme.bodyMedium
                                                  ?.copyWith(
                                                    color: colors.textPrimary,
                                                  ),
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 4),
                                        Text(
                                          EtbFormatter.formatDateTime(
                                            t.createdAt,
                                          ),
                                          style: textTheme.labelSmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                      const SizedBox(height: NatiSpacing.xl),
                    ],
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
