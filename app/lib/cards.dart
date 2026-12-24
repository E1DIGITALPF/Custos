import 'package:material_ui/material_ui.dart';

/// Space between cards.
const cardGap = 14.0;

const cardRadius = 14.0;

/// Something that needs attention but is not a failure.
const amber = Color(0xFFD29922);

/// A rounded panel. Every block of the app sits in one.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.onTap,
    this.border,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? border;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: cardGap),
    child: Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cardRadius),
        side: border == null ? BorderSide.none : BorderSide(color: border!),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

/// One option or fact: icon and title on the left, its value, switch or arrow on the
/// right, and an explanation below across the whole card.
class OptionCard extends StatelessWidget {
  const OptionCard({
    super.key,
    required this.title,
    this.icon,
    this.value,
    this.bad = false,
    this.trailing,
    this.body,
    this.link,
    this.onTap,
  });

  /// Opens another page.
  const OptionCard.page({
    super.key,
    required this.title,
    this.body,
    required this.onTap,
  }) : icon = null,
       value = null,
       bad = false,
       link = null,
       trailing = const _Chevron();

  final String title;
  final IconData? icon;
  final String? value;

  /// Shows [value] as a problem.
  final bool bad;
  final Widget? trailing;
  final String? body;

  /// What a tap does, shown like a link.
  final String? link;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: Panel(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 22, color: colors.onSurface),
                  const SizedBox(width: 12),
                ],
                // The value drops below a title that needs the whole line.
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 2,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (value != null)
                        Text(
                          value!,
                          style: TextStyle(
                            fontSize: 15,
                            color: bad ? colors.error : colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 12), trailing!],
              ],
            ),
            if (body != null) ...[
              const SizedBox(height: 10),
              Text(
                body!,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.35,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
            if (link != null) ...[
              const SizedBox(height: 10),
              Text(
                link!,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: colors.secondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Chevron extends StatelessWidget {
  const _Chevron();

  @override
  Widget build(BuildContext context) => Icon(
    Icons.arrow_forward_ios_rounded,
    size: 17,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );
}

/// An [OptionCard] that a tap anywhere switches on or off. A null [onChanged] disables it.
class SwitchCard extends StatelessWidget {
  const SwitchCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String body;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => OptionCard(
    icon: icon,
    title: title,
    body: body,
    trailing: Switch(value: value, onChanged: onChanged),
    onTap: onChanged == null ? null : () => onChanged!(!value),
  );
}

/// What the page is about: a large icon beside its title, with an explanation below.
class HeadlineCard extends StatelessWidget {
  const HeadlineCard({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    this.body,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(cardRadius),
              ),
              child: Icon(icon, size: 34, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 24,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        if (body != null) ...[
          const SizedBox(height: 14),
          Text(
            body!,
            style: TextStyle(
              fontSize: 16,
              height: 1.4,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    ),
  );
}
