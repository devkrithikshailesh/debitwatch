import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'format.dart';
import 'l10n.dart';
import 'motion.dart';
import 'models.dart';

/// Brand colours, from docs/07-india-app-design.md, with a dark set.
/// Widgets read these while building, so the app is rebuilt from the top
/// when [dark] changes (see DebitWatchApp).
class Brand {
  static bool dark = false;

  static Color _c(int light, int night) => Color(dark ? night : light);

  static Color get ink => _c(0xFF15211C, 0xFFEAF1EC);
  static Color get body => _c(0xFF3D4A44, 0xFFC3CEC7);
  static Color get muted => _c(0xFF5E6B65, 0xFF93A199);
  static Color get line => _c(0xFFDCE2DB, 0xFF2A3731);
  static Color get ground => _c(0xFFF3F5F1, 0xFF0E1512);
  static Color get surface => _c(0xFFFFFFFF, 0xFF17211C);
  static Color get tile => _c(0xFFEEF2ED, 0xFF223029);

  /// Accent for buttons, links and icons; [onGreen] is text placed on it.
  static Color get green => _c(0xFF0E6B4E, 0xFF5CCFA3);
  static Color get onGreen => _c(0xFFFFFFFF, 0xFF06281C);
  static Color get greenDark => _c(0xFF0A4E39, 0xFF9BE3C4);
  static Color get greenTint => _c(0xFFDCEFE6, 0xFF163A2D);
  static Color get goldTint => _c(0xFFFFF1C7, 0xFF3D3210);
  static Color get goldInk => _c(0xFF6B4A00, 0xFFF7D774);
  static Color get redTint => _c(0xFFFBE3E0, 0xFF45201D);
  static Color get redInk => _c(0xFF8C1D18, 0xFFF4B1AB);
  static Color get neutralTint => _c(0xFFE9EDE8, 0xFF26312C);

  /// The hero cards; light text sits on these in both themes.
  static Color get deep => _c(0xFF0F3D2E, 0xFF14493A);
  static const onDeep = Color(0xFFC4DACF);
  static const mint = Color(0xFF7FD1AE);
  static const gold = Color(0xFFF5B301);
  static const onGold = Color(0xFF15211C);
}

TextStyle heading(double size, {FontWeight weight = FontWeight.w600, Color? color}) =>
    GoogleFonts.spaceGrotesk(
      fontSize: size,
      fontWeight: weight,
      color: color ?? Brand.ink,
      height: 1.25,
    );

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Color(0xFF0E6B4E),
      brightness: Brand.dark ? Brightness.dark : Brightness.light,
      primary: Brand.green,
      onPrimary: Brand.onGreen,
      surface: Brand.surface,
      onSurface: Brand.ink,
      error: Brand.redInk,
    ),
    dividerColor: Brand.line,
    scaffoldBackgroundColor: Brand.ground,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  final label = GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600);
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: GoogleFonts.inter().fontFamily,
      bodyColor: Brand.body,
      displayColor: Brand.ink,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Brand.ground,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Brand.ink,
      elevation: 0,
      titleTextStyle: heading(20, weight: FontWeight.w700),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Brand.green,
        foregroundColor: Brand.onGreen,
        minimumSize: Size(0, 48),
        padding: EdgeInsets.symmetric(horizontal: 20),
        textStyle: label,
        shape: shape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Brand.green,
        side: BorderSide(color: Brand.green),
        minimumSize: Size(0, 48),
        padding: EdgeInsets.symmetric(horizontal: 20),
        textStyle: label,
        shape: shape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Brand.green,
        minimumSize: Size(0, 44),
        textStyle: label.copyWith(fontSize: 14),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Brand.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Brand.line),
      ),
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Brand.green, width: 1.6),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Brand.line),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Color(Brand.dark ? 0xFF2A3731 : 0xFF15211C),
      contentTextStyle: TextStyle(color: Colors.white),
      actionTextColor: Brand.mint,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Brand.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: heading(18),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: Brand.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    // One calm forward-and-fade move between screens on every platform.
    pageTransitionsTheme: PageTransitionsTheme(builders: {
      for (final p in TargetPlatform.values) p: FadeForwardsPageTransitionsBuilder(),
    }),
    splashFactory: InkSparkle.splashFactory,
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Brand.surface,
      indicatorColor: Brand.greenTint,
      surfaceTintColor: Colors.transparent,
      height: 68,
      elevation: 0,
      labelTextStyle: WidgetStatePropertyAll(
        GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500),
      ),
    ),
  );
}

/// The app's card: a rounded surface that lifts off the page with a soft
/// shadow in light mode and a hairline in dark mode. A [color] makes it a
/// flat tinted panel instead.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color});
  final Widget child;
  final EdgeInsets padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: color ?? Brand.surface,
          borderRadius: BorderRadius.circular(20),
          border: color == null ? Border.all(color: Brand.line.withValues(alpha: Brand.dark ? 1 : 0.7)) : null,
          boxShadow: color == null && !Brand.dark
              ? [BoxShadow(color: Color(0x0D15211C), blurRadius: 18, offset: Offset(0, 6))]
              : null,
        ),
        child: child,
      );
}

/// The deep green panel used for the headline figure and the main action:
/// a soft gradient with two faint rings, echoing the logo.
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Brand.deep, Color.lerp(Brand.deep, Color(0xFF1C7A5A), 0.55)!],
          ),
          boxShadow: [BoxShadow(color: Color(0x330F3D2E), blurRadius: 24, offset: Offset(0, 10))],
        ),
        child: Stack(children: [
          for (final (double size, double right, double top) in [(190.0, -70.0, -80.0), (120.0, -34.0, -44.0)])
            Positioned(
              right: right,
              top: top,
              child: ExcludeSemantics(
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withValues(alpha: 0.07), width: 18),
                  ),
                ),
              ),
            ),
          Padding(padding: EdgeInsets.all(20), child: child),
        ]),
      );
}

enum TagTone { warn, negative, positive, neutral }

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.tone = TagTone.neutral});
  final String text;
  final TagTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      TagTone.warn => (Brand.goldTint, Brand.goldInk),
      TagTone.negative => (Brand.redTint, Brand.redInk),
      TagTone.positive => (Brand.greenTint, Brand.greenDark),
      TagTone.neutral => (Brand.neutralTint, Brand.body),
    };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
    );
  }
}

/// A tappable rounded option, used for sort orders and quick choices.
class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, required this.onTap, this.selected = false});
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: AnimatedContainer(
          duration: Motion.quick,
          curve: Motion.curve,
          decoration: ShapeDecoration(
            color: selected ? Brand.greenTint : Brand.surface,
            shape: StadiumBorder(side: BorderSide(color: selected ? Brand.green : Brand.line)),
          ),
          child: Material(
            type: MaterialType.transparency,
            shape: StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                Motion.tick();
                onTap();
              },
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Text(label,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: selected ? Brand.greenDark : Brand.body)),
              ),
            ),
          ),
        ),
      );
}

TagTone railTone(Rail r) => switch (r) {
      Rail.upi => TagTone.positive,
      Rail.nach => TagTone.warn,
      _ => TagTone.neutral,
    };

IconData kindIcon(Kind k) => switch (k) {
      Kind.investment => Icons.account_balance_outlined,
      Kind.insurance => Icons.shield_outlined,
      Kind.loan => Icons.request_quote_outlined,
      _ => Icons.autorenew,
    };

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: Text(title, style: heading(17))),
            ?trailing,
          ],
        ),
      );
}

String cycleShort(Cycle c) => switch (c) {
      Cycle.weekly => 'a week',
      Cycle.monthly => 'a month',
      Cycle.quarterly => 'per 3 months',
      Cycle.halfYearly => 'per 6 months',
      Cycle.yearly => 'a year',
    }
        .tr;

const _avatarTones = <(int, int)>[
  (0xFFDCEFE6, 0xFF0A4E39),
  (0xFFFFF1C7, 0xFF6B4A00),
  (0xFFE1ECF7, 0xFF1F4B7A),
  (0xFFF0E6F6, 0xFF5B2A7A),
  (0xFFFBE9DD, 0xFF8A4310),
  (0xFFE0F1F1, 0xFF0F5458),
];
const _avatarTonesDark = <(int, int)>[
  (0xFF163A2D, 0xFF9BE3C4),
  (0xFF3D3210, 0xFFF7D774),
  (0xFF1B2F45, 0xFFA9CBEF),
  (0xFF35233F, 0xFFDDB8F0),
  (0xFF40281A, 0xFFF3BE98),
  (0xFF14383A, 0xFF9ADDE0),
];

/// A rounded square with the payee's initial, tinted by name so the same
/// payee always gets the same colour. Non-subscriptions show an icon.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.kind = Kind.subscription, this.size = 40});
  final String name;
  final Kind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final lettered = kind == Kind.subscription || kind == Kind.bundled;
    final seed = name.toLowerCase().codeUnits.fold(0, (a, b) => a + b);
    final (b, f) = (Brand.dark ? _avatarTonesDark : _avatarTones)[seed % _avatarTones.length];
    final (bg, fg) = (Color(b), Color(f));
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * 0.3)),
        child: lettered
            ? Text(name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(),
                style: TextStyle(fontSize: size * 0.4, fontWeight: FontWeight.w700, color: fg))
            : Icon(kindIcon(kind), size: size * 0.5, color: fg),
      ),
    );
  }
}

/// Icon, title, a line of help and one action, for screens with nothing yet.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.text, this.action});
  final IconData icon;
  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: EdgeInsets.fromLTRB(20, 28, 20, 24),
        child: Column(children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: Brand.greenTint, shape: BoxShape.circle),
            child: Icon(icon, color: Brand.greenDark),
          ),
          SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: heading(17)),
          SizedBox(height: 6),
          Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.4)),
          if (action != null) ...[SizedBox(height: 16), action!],
        ]),
      );
}

/// One payment in a list: avatar, name, a line of detail, amount and cycle.
class PaymentTile extends StatelessWidget {
  const PaymentTile({
    super.key,
    required this.payment,
    required this.detail,
    this.onTap,
    this.tag,
    this.amountNote,
  });
  final Payment payment;
  final String detail;
  final VoidCallback? onTap;
  final Widget? tag;

  /// Shown under the amount; defaults to the cycle.
  final String? amountNote;

  @override
  Widget build(BuildContext context) {
    final p = payment;
    final faded = !p.live;
    final note = amountNote ?? (p.people > 1 ? '${cycleShort(p.cycle)} · 1/${p.people}' : cycleShort(p.cycle));
    final marks = [
      ?tag,
      if (p.trial && p.live) Tag('Free trial'.tr, tone: TagTone.warn),
    ];
    return InkWell(
      onTap: onTap,
      child: Opacity(
        opacity: faded ? 0.6 : 1,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Avatar(name: p.name, kind: p.kind),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Brand.ink)),
                    SizedBox(height: 2),
                    Text(detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: Brand.muted)),
                    if (marks.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Wrap(spacing: 6, runSpacing: 4, children: marks),
                      ),
                  ],
                ),
              ),
              SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(rupees(p.share),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Brand.ink,
                      fontFeatures: [FontFeature.tabularFigures()],
                    )),
                SizedBox(height: 2),
                Text(note, style: TextStyle(fontSize: 11, color: Brand.muted)),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// Stacks tiles inside one card with hairlines between them.
class TileGroup extends StatelessWidget {
  const TileGroup({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) Divider(height: 1, thickness: 1, color: Brand.line),
              children[i],
            ],
          ],
        ),
      );
}

class DebitWatchLogo extends StatelessWidget {
  const DebitWatchLogo({super.key, this.size = 28});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'DebitWatch logo'.tr,
        child: SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _DebitWatchMarkPainter(
              color: Brand.green,
              dot: Brand.gold,
              gap: Brand.ground,
            ),
          ),
        ),
      );
}

class _DebitWatchMarkPainter extends CustomPainter {
  const _DebitWatchMarkPainter({
    required this.color,
    required this.dot,
    required this.gap,
  });

  final Color color;
  final Color dot;
  final Color gap;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final left = s * 0.12;
    final top = s * 0.13;
    final bot = s * 0.90;
    final h = bot - top;
    final rad = h / 2;
    final cx = s * 0.43;
    final stroke = s * 0.155;
    final ir = rad - stroke;

    // Bold geometric D using even-odd fill.
    final outer = Path()
      ..moveTo(left + stroke * 0.35, top)
      ..lineTo(cx, top)
      ..arcTo(Rect.fromCircle(center: Offset(cx, top + rad), radius: rad), -1.5707963, 3.1415926, false)
      ..lineTo(left + stroke * 0.35, bot)
      ..arcToPoint(Offset(left, bot - stroke * 0.35), radius: Radius.circular(stroke * 0.35))
      ..lineTo(left, top + stroke * 0.35)
      ..arcToPoint(Offset(left + stroke * 0.35, top), radius: Radius.circular(stroke * 0.35))
      ..close();

    final inner = Path()
      ..moveTo(left + stroke, top + stroke)
      ..lineTo(cx, top + stroke)
      ..arcTo(Rect.fromCircle(center: Offset(cx, top + rad), radius: ir), -1.5707963, 3.1415926, false)
      ..lineTo(left + stroke, bot - stroke)
      ..close();

    final dPath = Path.combine(PathOperation.difference, outer, inner);
    canvas.drawPath(dPath, Paint()..color = color..isAntiAlias = true);

    // Knockout gap + warm gold alert dot at top-right.
    final dotCenter = Offset(s * 0.78, s * 0.21);
    canvas.drawCircle(dotCenter, s * 0.20, Paint()..color = gap..isAntiAlias = true);
    canvas.drawCircle(dotCenter, s * 0.145, Paint()..color = dot..isAntiAlias = true);
  }

  @override
  bool shouldRepaint(covariant _DebitWatchMarkPainter old) =>
      old.color != color || old.dot != dot || old.gap != gap;
}
