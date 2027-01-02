import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../theme/theme.dart';
import 'buttons.dart';

/// How a dialog from [showAppDialog] was answered.
enum DialogAnswer {
  confirmed,

  /// The other button, a tap outside, Esc or back.
  cancelled,

  /// The text link between the text and the buttons.
  link,
}

/// Asks one question in a dialog (design spec 7.5 and section 10).
///
/// ```dart
/// final answer = await showAppDialog(context,
///     title: 'Remove this word?',
///     text: 'Its flags and your note on how it morphed will be deleted. The root note stays.',
///     cancel: 'Keep',
///     confirm: 'Remove',
///     danger: true);
/// if (answer == DialogAnswer.confirmed) …
/// ```
///
/// Leave [cancel] out for a plain message with one button. [link] adds a
/// text link, such as "Replace everything instead".
Future<DialogAnswer> showAppDialog(
  BuildContext context, {
  required String title,
  String? text,
  required String confirm,
  String? cancel,
  bool danger = false,
  String? link,
}) async {
  final answer = await showAppModal<DialogAnswer>(
    context,
    builder: (context) {
      final c = AppColors.of(context);
      void close(DialogAnswer answer) => Navigator.of(context).pop(answer);
      return AppDialog(
        title: title,
        content: text == null ? null : Text(text, style: AppType.body.weight(400).on(c.t2)),
        link: link == null ? null : TextLink(link, onTap: () => close(DialogAnswer.link)),
        actions: [
          if (cancel != null)
            AppButton.outlined(
              cancel,
              height: 46,
              autofocus: true,
              onTap: () => close(DialogAnswer.cancelled),
            ),
          if (danger)
            AppButton.quiet(
              confirm,
              height: 46,
              danger: true,
              onTap: () => close(DialogAnswer.confirmed),
            )
          else
            AppButton.primary(
              confirm,
              height: 46,
              autofocus: cancel == null,
              onTap: () => close(DialogAnswer.confirmed),
            ),
        ],
      );
    },
  );
  return answer ?? DialogAnswer.cancelled;
}

/// Shows [builder] over the whole window, dimmed behind, and returns what it
/// is popped with. Tap outside, Esc and back close it with null.
Future<T?> showAppModal<T>(BuildContext context, {required WidgetBuilder builder}) =>
    showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: l10n.common.close,
      barrierColor: AppColors.of(context).scrim,
      transitionDuration: AppMotion.control.of(context),
      pageBuilder: (context, _, _) => SafeArea(child: Center(child: builder(context))),
      transitionBuilder: (context, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    );

/// The dialog box: `surface`, radius 16, at most [maxWidth] wide. Scrolls
/// when its content is taller than the window.
class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    this.title,
    this.content,
    this.link,
    this.actions = const [],
    this.maxWidth = 360,
  });

  final String? title;
  final Widget? content;
  final Widget? link;

  /// One or two buttons, sharing the width.
  final List<Widget> actions;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final title = this.title;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: title,
      child: Container(
        margin: const EdgeInsets.all(20),
        constraints: BoxConstraints(maxWidth: maxWidth),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border.all(color: c.border),
          borderRadius: BorderRadius.circular(AppRadius.dialog),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null) Text(title, style: AppType.rowTitle.on(c.t1)),
                if (title != null && content != null) const SizedBox(height: 8),
                ?content,
                if (link != null) ...[
                  const SizedBox(height: 16),
                  Align(alignment: Alignment.centerLeft, child: link),
                ],
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Row(spacing: 10, children: [for (final a in actions) Expanded(child: a)]),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
