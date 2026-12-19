import 'package:material_ui/material_ui.dart';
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
                                hintText: 'GB-TKT-89241 or RCP-2026-88412',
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
                          children: [
                            for (final t in tickets)
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: NatiSpacing.xs,
                                ),
                                child: _SupportTicketCard(
                                  key: ValueKey(t.id),
                                  ticket: t,
                                ),
                              ),
                          ],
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

/// One support request: the question, the conversation with the support team,
/// and a box to answer in the same place.
class _SupportTicketCard extends ConsumerStatefulWidget {
  const _SupportTicketCard({super.key, required this.ticket});

  final SupportTicket ticket;

  @override
  ConsumerState<_SupportTicketCard> createState() => _SupportTicketCardState();
}

class _SupportTicketCardState extends ConsumerState<_SupportTicketCard> {
  final _replyController = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _replyController.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(supportTicketsProvider.notifier)
          .reply(ticketId: widget.ticket.id, body: body);
      _replyController.clear();
      if (mounted) FocusScope.of(context).unfocus();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Your message was not sent. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final t = widget.ticket;

    return NatiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(t.subject, style: textTheme.titleMedium)),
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
            style: textTheme.labelSmall?.copyWith(color: colors.accentText),
          ),
          const SizedBox(height: NatiSpacing.sm),
          _MessageBubble(
            fromSupport: false,
            body: t.description,
            sentAt: t.createdAt,
          ),
          for (final m in t.thread)
            _MessageBubble(
              fromSupport: m.fromSupport,
              body: m.body,
              sentAt: m.createdAt,
            ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _replyController,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 4000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: t.thread.any((m) => m.fromSupport)
                        ? 'Reply to support'
                        : 'Add more details',
                    counterText: '',
                    isDense: true,
                  ),
                  onSubmitted: (_) => _send(),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                tooltip: 'Send',
                onPressed: _sending ? null : _send,
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.send, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A chat-style message: the member on the right, the support team on the left.
class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.fromSupport,
    required this.body,
    required this.sentAt,
  });

  final bool fromSupport;
  final String body;
  final DateTime sentAt;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    return Align(
      alignment: fromSupport ? Alignment.centerLeft : Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.75,
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(12, 9, 12, 7),
          decoration: BoxDecoration(
            color: fromSupport ? colors.successTint : colors.surfaceMuted,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(14),
              topRight: const Radius.circular(14),
              bottomLeft: Radius.circular(fromSupport ? 4 : 14),
              bottomRight: Radius.circular(fromSupport ? 14 : 4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                fromSupport ? 'Geez Bid Support' : 'You',
                style: textTheme.labelSmall?.copyWith(
                  color: fromSupport
                      ? colors.onSuccessTint
                      : colors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                body,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                EtbFormatter.formatDateTime(sentAt),
                style: textTheme.labelSmall?.copyWith(
                  fontSize: 10.5,
                  color: colors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
