part of 'main.dart';

/// The colours of the neon look. The program has one dark appearance.
abstract final class Neon {
  static const night = Color(0xff0c0a1d),
      raised = Color(0xff1c1838),
      violet = Color(0xff8b5cff),
      cyan = Color(0xff22d3ee),
      mint = Color(0xff5eead4),
      amber = Color(0xfffbbf24),
      rose = Color(0xfffda4af),
      text = Color(0xfff1efff),
      quiet = Color(0xffb3acdc),
      glass = Color(0x12ffffff),
      edge = Color(0x1effffff);

  /// Behind white text, so both ends are darker than the ring.
  static const action = LinearGradient(
    colors: [Color(0xff0b7c9c), Color(0xff7440e8)],
  );
}

ThemeData appTheme() {
  final colors =
      ColorScheme.fromSeed(
        seedColor: Neon.violet,
        brightness: Brightness.dark,
      ).copyWith(
        primary: const Color(0xffb9a4ff),
        onPrimary: Neon.night,
        surface: Neon.night,
        surfaceContainerLow: Neon.raised,
        surfaceContainer: Neon.raised,
        surfaceContainerHigh: Neon.raised,
        surfaceContainerHighest: const Color(0xff2a2452),
        secondaryContainer: const Color(0xff3a2f78),
        onSecondaryContainer: Neon.text,
        outline: const Color(0xff6f67a0),
        outlineVariant: const Color(0xff3a345f),
        onSurface: Neon.text,
        onSurfaceVariant: Neon.quiet,
        error: Neon.rose,
      );
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: colors,
    fontFamily: 'Vazirmatn',
  );
  final bold = base.textTheme.titleLarge?.copyWith(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: Neon.text,
  );
  return base.copyWith(
    scaffoldBackgroundColor: Colors.transparent,
    textTheme: base.textTheme.copyWith(
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      titleLarge: bold,
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: bold,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: Neon.glass,
      margin: const EdgeInsets.symmetric(vertical: 4),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Neon.edge),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? Colors.white : Neon.quiet,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? const Color(0xff7440e8)
            : Neon.glass,
      ),
    ),
    tooltipTheme: const TooltipThemeData(
      textStyle: TextStyle(color: Colors.white, fontSize: 12),
      decoration: ShapeDecoration(
        color: Color(0xff2a2247),
        shape: StadiumBorder(side: BorderSide(color: Neon.edge)),
      ),
    ),
    listTileTheme: const ListTileThemeData(iconColor: Neon.quiet),
    navigationBarTheme: NavigationBarThemeData(
      height: 64,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Neon.violet.withValues(alpha: .28),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? Neon.text : Neon.quiet,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => base.textTheme.labelMedium?.copyWith(
          color: states.contains(WidgetState.selected) ? Neon.text : Neon.quiet,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Neon.glass,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}

/// Two soft lights in the dark, behind every page.
class NeonBackdrop extends StatelessWidget {
  const NeonBackdrop({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Neon.night,
    child: Stack(
      fit: StackFit.expand,
      children: [
        const RepaintBoundary(child: CustomPaint(painter: _BackdropPainter())),
        child,
      ],
    ),
  );
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter();
  @override
  void paint(Canvas canvas, Size size) {
    void light(Offset center, double radius, Color color) => canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color,
            color.withValues(alpha: color.a * .45),
            color.withValues(alpha: 0),
          ],
          stops: const [0, .5, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    light(Offset(size.width * .86, 80), 270, const Color(0x8a5b2ee0));
    light(Offset(20, size.height * .67), 260, const Color(0x6b0891b2));
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => false;
}

const _ringColors = [Neon.violet, Neon.cyan, Neon.mint, Neon.violet];

class RingPainter extends CustomPainter {
  const RingPainter({
    required this.lit,
    this.progress,
    this.turn = 0,
    this.partial = false,
    this.stroke = .05,
    this.glow = true,
  });

  /// How bright the full ring is, 0 to 1.
  final double lit;

  /// The share of tested methods while a connection is being made.
  final double? progress;
  final double turn;

  /// Amber instead of the full colours: not everything works.
  final bool partial;
  final double stroke;

  /// Off for the icon, whose edge would cut the light.
  final bool glow;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final width = size.shortestSide * stroke / 2;
    final radius = size.shortestSide / 2 - width / 2;
    final circle = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -.3),
          colors: [
            Color.lerp(const Color(0xff17132f), const Color(0xff2e2566), lit)!,
            const Color(0xff141129),
          ],
        ).createShader(circle),
    );
    Paint line(double alpha) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        colors: [
          for (final c
              in partial
                  ? const [Neon.amber, Color(0xffff9d5c), Neon.amber]
                  : _ringColors)
            c.withValues(alpha: alpha),
        ],
        transform: const GradientRotation(2.1),
      ).createShader(circle);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = const Color(0x24ffffff),
    );
    if (lit > 0) {
      if (glow) {
        canvas.drawCircle(
          center,
          radius,
          line(.75 * lit)
            ..strokeWidth = width * 3
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * .16),
        );
      }
      canvas.drawCircle(center, radius, line(lit));
    }
    if (progress case final done?) {
      const top = -math.pi / 2;
      if (done > 0) {
        canvas.drawArc(circle, top, math.pi * 2 * done, false, line(1));
      }
      // The spark shows that something is happening between two results.
      final spark =
          center + Offset.fromDirection(top + turn * math.pi * 2, radius);
      canvas.drawCircle(
        spark,
        width * 1.6,
        Paint()
          ..color = Neon.cyan
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, width * 1.2),
      );
      canvas.drawCircle(spark, width * .8, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(RingPainter old) =>
      lit != old.lit ||
      progress != old.progress ||
      turn != old.turn ||
      partial != old.partial;
}

/// The connect button. The ring fills up while methods are tested and glows
/// while the connection works.
class ConnectionFace extends StatelessWidget {
  const ConnectionFace({
    super.key,
    required this.animation,
    required this.connected,
    required this.partial,
    required this.busy,
    required this.progress,
    required this.onPressed,
    required this.label,
    required this.size,
  });
  final Animation<double> animation;

  /// [partial] is a connection that does not carry everything.
  final bool connected, partial, busy;

  /// The share of methods already tested, 0 to 1.
  final double progress;
  final VoidCallback? onPressed;
  final String label;
  final double size;
  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: connected && !busy ? 1 : 0),
                duration: still
                    ? Duration.zero
                    : const Duration(milliseconds: 600),
                curve: Curves.easeOut,
                builder: (context, lit, _) => AnimatedBuilder(
                  animation: busy && !still
                      ? animation
                      : const AlwaysStoppedAnimation<double>(0),
                  builder: (_, _) => CustomPaint(
                    painter: RingPainter(
                      lit: lit,
                      progress: busy ? progress : null,
                      turn: still ? 0 : animation.value,
                      partial: partial,
                    ),
                  ),
                ),
              ),
            ),
            FilledButton(
              key: const ValueKey('connection-button'),
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.transparent,
                disabledBackgroundColor: Colors.transparent,
                foregroundColor: connected || busy
                    ? Colors.white
                    : const Color(0xffc4bcf2),
                disabledForegroundColor: Neon.quiet.withValues(alpha: .4),
                padding: EdgeInsets.zero,
                shape: const CircleBorder(),
                elevation: 0,
                shadowColor: Colors.transparent,
              ),
              child: Icon(
                busy ? Icons.close_rounded : Icons.power_settings_new_rounded,
                size: size * .27,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The main action of a page.
class NeonButton extends StatelessWidget {
  const NeonButton({
    super.key,
    required this.onPressed,
    required this.label,
    this.icon,
  });
  final VoidCallback? onPressed;
  final String label;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      shape: const StadiumBorder(),
      gradient: onPressed == null ? null : Neon.action,
      color: onPressed == null ? Neon.edge : null,
    ),
    child: TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        disabledForegroundColor: Neon.quiet,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: const Size(64, 40),
      ),
      icon: icon == null ? null : Icon(icon, size: 20),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    ),
  );
}

/// One choice out of a few short ones.
class NeonSegments<T> extends StatelessWidget {
  const NeonSegments({
    super.key,
    required this.values,
    required this.selected,
    required this.onSelected,
    this.enabled = true,
    this.available,
  });
  final Map<T, String> values;
  final T selected;
  final ValueChanged<T> onSelected;
  final bool enabled;
  final bool Function(T)? available;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const ShapeDecoration(
      shape: StadiumBorder(side: BorderSide(color: Neon.edge)),
      color: Neon.glass,
    ),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (final MapEntry(:key, :value) in values.entries)
            Expanded(
              child: Semantics(
                button: true,
                selected: key == selected,
                inMutuallyExclusiveGroup: true,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: const StadiumBorder(),
                    gradient: key == selected ? Neon.action : null,
                  ),
                  child: TextButton(
                    onPressed: enabled && (available?.call(key) ?? true)
                        ? () {
                            if (key != selected) onSelected(key);
                          }
                        : null,
                    style: TextButton.styleFrom(
                      foregroundColor: key == selected
                          ? Colors.white
                          : Neon.quiet,
                      disabledForegroundColor: key == selected
                          ? Colors.white70
                          : Neon.quiet.withValues(alpha: .4),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(0, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(value, maxLines: 1, softWrap: false),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Turns the counters of the core into a speed.
class SpeedMeter {
  num _up = 0, _down = 0;
  Duration? _at;

  /// Bytes per second.
  double up = 0, down = 0;

  /// The last download speeds, the newest at the end.
  final List<double> history = [];
  static const historyLength = 40;
  void add(num totalUp, num totalDown, Duration now) {
    final before = _at;
    if (before != null && totalUp >= _up && totalDown >= _down) {
      final seconds = (now - before).inMilliseconds / 1000;
      if (seconds < .2) return; // Two answers at once measure nothing.
      up = (totalUp - _up) / seconds;
      down = (totalDown - _down) / seconds;
      history.add(down);
      if (history.length > historyLength) history.removeAt(0);
    } else {
      up = down = 0;
    }
    _up = totalUp;
    _down = totalDown;
    _at = now;
  }

  void reset() {
    _up = _down = up = down = 0;
    history.clear();
    _at = null;
  }

  static String text(double rate) => rate >= 1024 * 1024
      ? '${(rate / 1024 / 1024).toStringAsFixed(1)} MB/s'
      : '${(rate / 1024).toStringAsFixed(rate > 0 && rate < 10240 ? 1 : 0)} KB/s';
}

/// Always at the bottom of the window.
class SpeedStrip extends StatelessWidget {
  const SpeedStrip({super.key, required this.meter, required this.tr});
  final SpeedMeter meter;
  final Translate tr;
  @override
  Widget build(BuildContext context) {
    Widget side(IconData icon, Color color, String key, double rate) =>
        Expanded(
          child: Semantics(
            label: '${tr(key)} ${SpeedMeter.text(rate)}',
            excludeSemantics: true,
            child: Tooltip(
              message: tr(key),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 18, color: color),
                  const SizedBox(width: 6),
                  Text(
                    SpeedMeter.text(rate),
                    key: ValueKey('speed-$key'),
                    textDirection: TextDirection.ltr,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Container(
          height: 44,
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          decoration: BoxDecoration(
            color: Neon.glass,
            border: Border.all(color: Neon.edge),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              side(
                Icons.arrow_downward_rounded,
                Neon.cyan,
                'download',
                meter.down,
              ),
              side(
                Icons.arrow_upward_rounded,
                const Color(0xffa78bff),
                'upload',
                meter.up,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The download speed of the last minute and a half.
class SpeedGraph extends StatelessWidget {
  const SpeedGraph({super.key, required this.meter});
  final SpeedMeter meter;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 52,
      width: double.infinity,
      child: CustomPaint(painter: _GraphPainter([...meter.history])),
    ),
  );
}

class _GraphPainter extends CustomPainter {
  const _GraphPainter(this.values);
  final List<double> values;
  @override
  void paint(Canvas canvas, Size size) {
    // A quiet line must not look like a busy one, so small values stay low.
    final top = values.fold(64 * 1024.0, math.max);
    final step = size.width / (SpeedMeter.historyLength - 1);
    final first = SpeedMeter.historyLength - values.length;
    Offset at(int i) => Offset(
      (first + i) * step,
      size.height - 2 - values[i] / top * (size.height - 6),
    );
    final base = Offset(0, size.height - 2);
    final line = Path()..moveTo(base.dx, base.dy);
    var last = base;
    if (first > 1) {
      last = Offset((first - 1) * step, base.dy);
      line.lineTo(last.dx, last.dy);
    }
    for (var i = 0; i < values.length; i++) {
      final next = at(i), middle = (last.dx + next.dx) / 2;
      line.cubicTo(middle, last.dy, middle, next.dy, next.dx, next.dy);
      last = next;
    }
    if (values.isEmpty) line.lineTo(size.width, base.dy);
    final box = Offset.zero & size;
    canvas.drawPath(
      Path.from(line)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close(),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x736d7bff), Color(0x006d7bff)],
        ).createShader(box),
    );
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..shader = const LinearGradient(colors: [Neon.violet, Neon.cyan])
            .createShader(box),
    );
  }

  @override
  bool shouldRepaint(_GraphPainter old) => true;
}

/// The sign of the program: the lit ring with the power symbol.
class AppMark extends StatelessWidget {
  const AppMark({super.key, required this.size});
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: const CustomPaint(painter: MarkPainter()),
    ),
  );
}

class MarkPainter extends CustomPainter {
  const MarkPainter({this.small = false, this.glow = true});

  /// For the icon sizes in which a thin line disappears.
  final bool small;
  final bool glow;
  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide, center = size.center(Offset.zero);
    RingPainter(
      lit: 1,
      stroke: small ? .22 : .13,
      glow: glow,
    ).paint(canvas, size);
    final symbol = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = side * (small ? .1 : .065)
      ..color = Colors.white;
    final radius = side * .19;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2 + .75,
      math.pi * 2 - 1.5,
      false,
      symbol,
    );
    canvas.drawLine(
      center - Offset(0, radius * 1.25),
      center - Offset(0, radius * .2),
      symbol,
    );
  }

  @override
  bool shouldRepaint(MarkPainter old) => small != old.small;
}
