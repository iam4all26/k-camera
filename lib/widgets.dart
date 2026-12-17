import 'package:flutter/material.dart';

import 'theme.dart';

Route<T> kFadeRoute<T>(Widget page) => PageRouteBuilder<T>(
      pageBuilder: (_, __, ___) => page,
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 160),
      transitionsBuilder: (_, a, __, child) =>
          FadeTransition(opacity: a, child: child),
    );

class KBackground extends StatelessWidget {
  const KBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2A0B5E), KColors.bg, Color(0xFF12052B)],
            stops: [0, 0.55, 1],
          ),
        ),
        child: child,
      ),
    );
  }
}

class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.92 : 1,
        duration: const Duration(milliseconds: 90),
        child: widget.child,
      ),
    );
  }
}

class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 46,
    this.active = false,
    this.dim = false,
    this.square = false,
  });
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final bool active;
  final bool dim;
  final bool square;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Opacity(
        opacity: dim ? 0.4 : 1,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: square ? BoxShape.rectangle : BoxShape.circle,
            borderRadius: square ? BorderRadius.circular(size * 0.3) : null,
            color: KColors.glass,
            border: Border.all(
              color: active ? KColors.goldSoft : KColors.glassBorder,
              width: 1.2,
            ),
          ),
          child: Icon(icon,
              size: size * 0.5, color: active ? KColors.gold : Colors.white),
        ),
      ),
    );
  }
}

class KPrimaryButton extends StatelessWidget {
  const KPrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.filled = true,
  });
  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: filled
              ? const LinearGradient(
                  colors: [KColors.gold, Color(0xFFFF9F1A)])
              : null,
          color: filled ? null : KColors.glass,
          border: filled ? null : Border.all(color: KColors.glassBorder),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: filled ? KColors.ink : Colors.white,
          ),
        ),
      ),
    );
  }
}

class KLogo extends StatelessWidget {
  const KLogo({super.key, this.size = 120});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: Color(0x667C2CFF), blurRadius: 40, spreadRadius: 2),
        ],
      ),
      child: ClipOval(
        child: Image.asset('assets/icon/app_icon.png', fit: BoxFit.cover),
      ),
    );
  }
}

class KProgressBar extends StatefulWidget {
  const KProgressBar({super.key});

  @override
  State<KProgressBar> createState() => _KProgressBarState();
}

class _KProgressBarState extends State<KProgressBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      height: 5,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0x1FFFFFFF)),
            AnimatedBuilder(
              animation: _c,
              builder: (_, __) => Align(
                alignment: Alignment(_c.value * 2 - 1, 0),
                child: FractionallySizedBox(
                  widthFactor: 0.4,
                  heightFactor: 1,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                          colors: [KColors.purple, KColors.gold]),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dark purple dialog used for confirmations and photo info.
Future<T?> showKDialog<T>(
  BuildContext context, {
  required String title,
  required Widget body,
  required List<Widget> actions,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: const Color(0x99000000),
    transitionDuration: const Duration(milliseconds: 160),
    transitionBuilder: (_, a, __, child) =>
        FadeTransition(opacity: a, child: child),
    pageBuilder: (ctx, _, __) {
      return SafeArea(
        child: Center(
          child: Material(
            type: MaterialType.transparency,
            child: Container(
              width: 320,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF2A0B5E), Color(0xFF0E0520)],
                ),
                border: Border.all(color: const Color(0x667C2CFF)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: Colors.white)),
                  const SizedBox(height: 10),
                  DefaultTextStyle(
                    style: const TextStyle(
                        fontSize: 14, height: 1.4, color: KColors.textDim),
                    child: body,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (int i = 0; i < actions.length; i++) ...[
                        if (i > 0) const SizedBox(width: 10),
                        actions[i],
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

Future<bool> kConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
}) async {
  final r = await showKDialog<bool>(
    context,
    title: title,
    body: Text(message),
    actions: [
      Builder(
        builder: (ctx) => KPrimaryButton(
            label: 'Cancel',
            filled: false,
            onTap: () => Navigator.of(ctx).pop(false)),
      ),
      Builder(
        builder: (ctx) => KPrimaryButton(
            label: confirm, onTap: () => Navigator.of(ctx).pop(true)),
      ),
    ],
  );
  return r == true;
}
