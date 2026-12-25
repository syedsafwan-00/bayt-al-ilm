import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../models/provenance.dart';
import '../theme/bayt_theme.dart';
import 'bayt_icon.dart';

/// Subtle Islamic 8-pointed star (Khatam) geometric pattern painter.
class IslamicPatternBackground extends StatelessWidget {
  final Widget child;
  final double opacity;
  final Color? patternColor;

  const IslamicPatternBackground({
    super.key,
    required this.child,
    this.opacity = 0.045,
    this.patternColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = (patternColor ?? (isDark ? BaytColors.antiqueGold : BaytColors.deepEmerald))
        .withValues(alpha: opacity);
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: _KhatamPatternPainter(color)),
          ),
        ),
        child,
      ],
    );
  }
}

class _KhatamPatternPainter extends CustomPainter {
  final Color color;
  _KhatamPatternPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    const step = 64.0;
    for (double y = 0; y < size.height + step; y += step) {
      for (double x = 0; x < size.width + step; x += step) {
        _drawStar(canvas, Offset(x, y), 18, paint);
      }
    }
  }

  void _drawStar(Canvas canvas, Offset c, double r, Paint paint) {
    final path = Path();
    for (int i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final p = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);

    final inner = Path();
    for (int i = 0; i < 8; i++) {
      final a = i * math.pi / 4 + math.pi / 8;
      final p = Offset(c.dx + r * 0.72 * math.cos(a), c.dy + r * 0.72 * math.sin(a));
      if (i == 0) {
        inner.moveTo(p.dx, p.dy);
      } else {
        inner.lineTo(p.dx, p.dy);
      }
    }
    inner.close();
    canvas.drawPath(inner, paint);
  }

  @override
  bool shouldRepaint(covariant _KhatamPatternPainter oldDelegate) => oldDelegate.color != color;
}

/// Transparent provenance status badge — never obscures pending/disputed/unavailable statuses!
class StatusBadge extends StatelessWidget {
  final ContentStatus status;
  final bool compact;

  const StatusBadge({super.key, required this.status, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: status.description,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 9, vertical: compact ? 2 : 4),
        decoration: BoxDecoration(
          color: status.color.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: status.color.withValues(alpha: 0.45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            BaytIcon(status.icon, size: compact ? 12 : 13, color: status.color),
            const SizedBox(width: 4),
            Text(
              status.label,
              style: TextStyle(
                fontSize: compact ? 10 : 11,
                fontWeight: FontWeight.w600,
                color: status.color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Simple, accessible custom bar chart for My Learning activity reports.
class ActivityBarChart extends StatelessWidget {
  final List<MapEntry<String, int>> data;
  final Color barColor;

  const ActivityBarChart({super.key, required this.data, this.barColor = BaytColors.deepEmerald});

  @override
  Widget build(BuildContext context) {
    final maxVal = data.fold<int>(1, (m, e) => e.value > m ? e.value : m);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = isDark ? BaytColors.antiqueGold : barColor;
    return SizedBox(
      height: 130,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: data.map((e) {
          final frac = e.value / maxVal;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('${e.value}', style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7))),
                  const SizedBox(height: 4),
                  Flexible(
                    child: FractionallySizedBox(
                      heightFactor: frac.clamp(0.06, 1.0),
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: e.value > 0 ? activeColor : activeColor.withValues(alpha: 0.16),
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(e.key, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Reusable modal to submit a correction report directly from any verse, Hadith, or scholar record.
Future<void> showCorrectionReportDialog(
  BuildContext context, {
  required String contentType,
  required String reference,
  required Future<void> Function(String issue, String source) onSubmit,
}) async {
  final issueCtrl = TextEditingController();
  final srcCtrl = TextEditingController();
  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Report Correction'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$contentType • $reference', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 12),
            TextField(
              controller: issueCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Describe the possible error or concern',
                hintText: 'e.g. Typo, missing diacritic, attribution check...',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: srcCtrl,
              decoration: const InputDecoration(
                labelText: 'Reference or authoritative source (optional)',
                hintText: 'e.g. Tanzil v1.1 / Medina Mushaf / edition page',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () async {
            if (issueCtrl.text.trim().isEmpty) return;
            await onSubmit(issueCtrl.text.trim(), srcCtrl.text.trim());
            if (ctx.mounted) {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Correction report logged in editorial queue.')),
              );
            }
          },
          child: const Text('Submit Report'),
        ),
      ],
    ),
  );
}
