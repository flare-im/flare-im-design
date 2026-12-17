import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../models/message_card_presentation.dart';
import '../models/message_data.dart';
import '../models/message_intent.dart';
import '../tokens/flare_tokens.dart';
import 'flare_avatar.dart';
import 'flare_button.dart';
import 'flare_icon.dart';
import 'flare_media_image.dart';
import 'flare_message_card_shell.dart';

class FlareMessageCardActions extends InheritedWidget {
  const FlareMessageCardActions({
    super.key,
    required this.available,
    required this.invoke,
    required super.child,
  });

  final Set<FlareMessageIntentAction> available;
  final ValueChanged<FlareMessageIntent> invoke;

  static FlareMessageCardActions? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FlareMessageCardActions>();

  @override
  bool updateShouldNotify(FlareMessageCardActions oldWidget) =>
      available != oldWidget.available || invoke != oldWidget.invoke;
}

class FlareProjectedMessageCard extends StatelessWidget {
  const FlareProjectedMessageCard({
    super.key,
    required this.message,
    required this.selecting,
  });

  final FlareMessageData message;
  final bool selecting;

  FlareMessageCardPresentation get _card => message.cardPresentation!;

  bool get _discussion => _card.actions.any(
    (item) => item.action == FlareMessageIntentAction.openDiscussion,
  );

  String? get _icon => switch (_card.kind) {
    FlareMessageCardKind.chain || FlareMessageCardKind.task => 'multi-select',
    FlareMessageCardKind.schedule => 'calendar',
    FlareMessageCardKind.announcement => 'announcement',
    FlareMessageCardKind.draft => 'rich-text',
    FlareMessageCardKind.miniProgram => 'mini-app',
    FlareMessageCardKind.topic => 'chats',
    FlareMessageCardKind.application => 'folder',
    FlareMessageCardKind.payment => 'file',
    FlareMessageCardKind.groupInvitation => 'people',
    null => _discussion ? 'chats' : null,
  };

  @override
  Widget build(BuildContext context) {
    final card = _card;
    final controls = FlareMessageCardActions.maybeOf(context);
    final colors = FlareColors.of(context);
    bool available(FlareMessageCardAction item) =>
        !selecting && controls?.available.contains(item.action) == true;
    final actions = card.actions.where(available).toList();
    final headerAction = card.headerAction;
    final headingAction = headerAction != null && available(headerAction)
        ? _button(headerAction, controls!, link: true)
        : null;
    final preview = flareMediaImageProvider(card.previewUrl);
    final schedule = card.kind == FlareMessageCardKind.schedule;
    final draft = card.kind == FlareMessageCardKind.draft;
    final payment = card.kind == FlareMessageCardKind.payment;
    final invite = card.kind == FlareMessageCardKind.groupInvitation;
    final miniProgram = card.kind == FlareMessageCardKind.miniProgram;
    final inline =
        _discussion ||
        card.kind != null &&
            card.kind != FlareMessageCardKind.announcement &&
            !schedule;
    final muted = TextStyle(
      color: colors.textSecondary,
      fontSize: FlareSizes.fontSizeSm,
    );
    final footer = <Widget>[
      if (_discussion && card.participants.isNotEmpty)
        _avatars(card.participants),
      if (miniProgram)
        Text(card.label, style: muted)
      else if (card.status.isNotEmpty &&
          !schedule &&
          !draft &&
          !(_discussion && actions.isNotEmpty))
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: FlareSizes.spacingXs,
          children: [
            if (card.kind == FlareMessageCardKind.task)
              FlareIcon(
                card.done == true ? 'check' : 'clock',
                size: FlareSizes.iconSizeSm,
                color: card.done == true
                    ? colors.successText
                    : colors.textSecondary,
              ),
            Flexible(
              child: Text(
                card.status,
                style: card.done == true
                    ? muted.copyWith(color: colors.successText)
                    : muted,
              ),
            ),
          ],
        ),
      for (final item in actions)
        _button(
          item,
          controls!,
          link: _discussion,
          secondary: schedule,
          block: !inline && !schedule && actions.length == 1,
        ),
    ];
    final title = Text(
      card.title,
      style: TextStyle(
        color: colors.textPrimary,
        fontSize: FlareSizes.fontSizeLg,
        fontWeight: FontWeight.w700,
      ),
    );
    final icon = _icon;
    return FlareMessageCardShell(
      child: SizedBox(
        width: FlareSizes.componentRichCardWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: FlareSizes.spacingSm,
          children: [
            Row(
              spacing: FlareSizes.spacingXs,
              children: [
                if (icon != null)
                  FlareIcon(
                    icon,
                    size: FlareSizes.iconSizeSm,
                    color: payment ? colors.successText : colors.primaryText,
                  ),
                Expanded(
                  child: Text(
                    miniProgram ? card.body : card.label,
                    style: muted.copyWith(
                      color: icon == null
                          ? null
                          : payment
                          ? colors.successText
                          : colors.primaryText,
                      fontSize: payment ? FlareSizes.fontSizeLg : null,
                      fontWeight: icon == null ? null : FontWeight.w600,
                    ),
                  ),
                ),
                if (headingAction != null)
                  headingAction
                else if (draft && card.status.isNotEmpty)
                  Text(card.status, style: muted),
              ],
            ),
            if (preview != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
                child: Image(
                  image: preview,
                  width: double.infinity,
                  height: 120,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            if (card.date case final date?)
              Row(
                spacing: FlareSizes.spacingSm,
                children: [
                  _date(date, colors),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        title,
                        if (card.body.isNotEmpty) Text(card.body, style: muted),
                      ],
                    ),
                  ),
                ],
              )
            else ...[
              if (!draft && !invite && !payment) title,
              if (card.body.isNotEmpty && !miniProgram && !invite && !payment)
                Text(
                  card.body,
                  style: muted.copyWith(
                    color: draft ? colors.textPrimary : null,
                  ),
                ),
            ],
            if (invite)
              Row(
                spacing: FlareSizes.spacingSm,
                children: [
                  if (card.participants.isNotEmpty)
                    SizedBox(
                      width: 42,
                      child: Wrap(
                        spacing: 2,
                        runSpacing: 2,
                        children: [
                          for (final name in card.participants.take(4))
                            FlareAvatar(
                              userId: name,
                              displayName: name,
                              size: 20,
                            ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        title,
                        if (card.body.isNotEmpty) Text(card.body, style: muted),
                      ],
                    ),
                  ),
                ],
              ),
            for (final (index, detail) in card.details.indexed)
              Row(
                spacing: FlareSizes.spacingXs,
                children: [
                  if (card.kind == FlareMessageCardKind.chain) ...[
                    Text('${index + 1}', style: muted),
                    FlareAvatar(
                      userId: detail.label,
                      displayName: detail.label,
                      size: 24,
                    ),
                  ],
                  Expanded(child: Text(detail.label, style: muted)),
                  if (detail.value == card.recipientName)
                    FlareAvatar(
                      userId: detail.value,
                      displayName: detail.value,
                      size: 24,
                    ),
                  Flexible(
                    child: Text(
                      detail.value,
                      textAlign: TextAlign.end,
                      style: detail.label == card.amountLabel
                          ? const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: FlareSizes.fontSizeXl,
                            )
                          : null,
                    ),
                  ),
                ],
              ),
            if (payment && card.body.isNotEmpty) ...[
              Divider(height: 1, thickness: 1, color: colors.borderSecondary),
              Text(card.body, style: muted),
            ],
            if (card.progress case final progress? when progress.total > 0)
              LinearProgressIndicator(
                borderRadius: BorderRadius.circular(FlareSizes.radiusFull),
                value: (progress.completed / progress.total).clamp(0.0, 1.0),
                color: colors.primary,
                backgroundColor: colors.bgTertiary,
                semanticsLabel: progress.label,
              ),
            if (card.note.isNotEmpty ||
                card.progress != null ||
                (schedule && card.status.isNotEmpty))
              Wrap(
                spacing: FlareSizes.spacingSm,
                runSpacing: FlareSizes.spacing2xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (card.note.isNotEmpty) Text(card.note, style: muted),
                  if (card.participants.isNotEmpty) _avatars(card.participants),
                  if (card.progress case final progress?)
                    Text(progress.label, style: muted)
                  else if (schedule)
                    Text(card.status, style: muted),
                ],
              ),
            if (footer.isNotEmpty)
              SizedBox(
                width: double.infinity,
                child: schedule
                    ? Row(
                        spacing: FlareSizes.spacingXs,
                        children: [
                          for (final item in footer) Expanded(child: item),
                        ],
                      )
                    : Wrap(
                        alignment: inline
                            ? WrapAlignment.spaceBetween
                            : WrapAlignment.start,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: FlareSizes.spacingXs,
                        runSpacing: FlareSizes.spacingXs,
                        children: footer,
                      ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _date(({String month, String day}) date, FlareColors colors) =>
      Container(
        decoration: BoxDecoration(
          color: colors.primary.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: FlareSizes.spacingSm,
          vertical: FlareSizes.spacingXs,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              date.month,
              style: TextStyle(
                color: colors.primaryText,
                fontSize: FlareSizes.fontSizeSm,
              ),
            ),
            Text(
              date.day,
              style: TextStyle(
                color: colors.primaryText,
                fontSize: FlareSizes.fontSizeXl,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );

  Widget _avatars(List<String> participants) => Wrap(
    spacing: FlareSizes.spacing2xs,
    children: [
      for (final name in participants)
        FlareAvatar(userId: name, displayName: name, size: 22),
    ],
  );

  Widget _button(
    FlareMessageCardAction item,
    FlareMessageCardActions controls, {
    bool link = false,
    bool secondary = false,
    bool block = false,
  }) => FlareButton(
    label: item.label,
    size: FlareControlSize.sm,
    block: block,
    variant:
        secondary ||
            item.appearance == FlareMessageCardActionAppearance.secondary
        ? FlareButtonVariant.secondary
        : FlareButtonVariant.primary,
    appearance: link || item.appearance == FlareMessageCardActionAppearance.link
        ? FlareButtonAppearance.text
        : FlareButtonAppearance.standard,
    maintainTouchTarget: true,
    onPressed: () => controls.invoke(FlareRowIntent(item.action, message)),
  );
}
