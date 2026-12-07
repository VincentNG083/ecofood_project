import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../main.dart';

/// Avatar minh họa thực phẩm chuẩn xác: ưu tiên vẽ vector Soft-Flat cho 5 món Việt chuẩn
/// (hoặc ảnh mạng có fallback vector sắc nét, không phụ thuộc thư viện ngoài).
class FoodArtworkAvatar extends StatelessWidget {
  final String foodName;
  final String category;
  final String? thumbnailUrl;
  final double size;
  final double borderRadius;
  final bool preferVector;

  const FoodArtworkAvatar({
    super.key,
    required this.foodName,
    required this.category,
    this.thumbnailUrl,
    this.size = 56,
    this.borderRadius = 16,
    this.preferVector = true,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = _bgForFood(foodName, category);

    if (!preferVector && thumbnailUrl != null && thumbnailUrl!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: SizedBox(
          width: size,
          height: size,
          child: Image.network(
            thumbnailUrl!,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _vectorContainer(bgColor),
          ),
        ),
      );
    }

    return _vectorContainer(bgColor);
  }

  Widget _vectorContainer(Color bgColor) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: CustomPaint(
        painter: _FoodVectorPainter(
          foodName: foodName.toLowerCase(),
          category: category.toLowerCase(),
        ),
      ),
    );
  }

  Color _bgForFood(String name, String cat) {
    final n = name.toLowerCase();
    if (n.contains('ba chỉ') || n.contains('thịt')) {
      return const Color(0xFFFCE7E2);
    }
    if (n.contains('rau muống') || n.contains('rau')) {
      return const Color(0xFFDFF4E7);
    }
    if (n.contains('cà rốt')) {
      return const Color(0xFFFFEDD5);
    }
    if (n.contains('trứng')) {
      return const Color(0xFFFEF3C7);
    }
    if (n.contains('cá hồi') || n.contains('cá')) {
      return const Color(0xFFE0F2FE);
    }
    if (cat.contains('thịt')) return const Color(0xFFFCE7E2);
    if (cat.contains('sữa') || cat.contains('trứng')) {
      return const Color(0xFFFEF3C7);
    }
    return const Color(0xFFDFF4E7);
  }
}

class _FoodVectorPainter extends CustomPainter {
  final String foodName;
  final String category;

  const _FoodVectorPainter({
    required this.foodName,
    required this.category,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    if (foodName.contains('ba chỉ') || foodName.contains('heo')) {
      _drawPorkBelly(canvas, w, h);
    } else if (foodName.contains('rau muống')) {
      _drawWaterSpinach(canvas, w, h);
    } else if (foodName.contains('cà rốt')) {
      _drawCarrot(canvas, w, h);
    } else if (foodName.contains('trứng')) {
      _drawEgg(canvas, w, h);
    } else if (foodName.contains('cá hồi') || foodName.contains('cá')) {
      _drawSalmon(canvas, w, h);
    } else {
      _drawGenericLeafBasket(canvas, w, h);
    }
  }

  void _drawPorkBelly(Canvas canvas, double w, double h) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.16, h * 0.24, w * 0.68, h * 0.52),
      Radius.circular(w * 0.16),
    );
    // Lớp nạc hồng đậm
    canvas.drawRRect(rect, Paint()..color = const Color(0xFFD96B6B));
    // Lớp mỡ trắng ngà ở giữa
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.16, h * 0.42, w * 0.68, h * 0.12),
        Radius.circular(w * 0.04),
      ),
      Paint()..color = const Color(0xFFFFF5EB),
    );
    // Lớp bì trên cùng
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.16, h * 0.24, w * 0.68, h * 0.08),
        Radius.circular(w * 0.06),
      ),
      Paint()..color = const Color(0xFFF3C6A5),
    );
    // Đường vân thịt mềm
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.24, h * 0.61, w * 0.46, h * 0.06),
        Radius.circular(w * 0.03),
      ),
      Paint()..color = const Color(0xFFFBE6E0),
    );
  }

  void _drawWaterSpinach(Canvas canvas, double w, double h) {
    final stemPaint = Paint()
      ..color = const Color(0xFF2D8A56)
      ..strokeWidth = w * 0.065
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // 3 thân rau muống chụm gốc
    canvas.drawLine(Offset(w * 0.50, h * 0.80), Offset(w * 0.30, h * 0.30), stemPaint);
    canvas.drawLine(Offset(w * 0.50, h * 0.80), Offset(w * 0.50, h * 0.22), stemPaint);
    canvas.drawLine(Offset(w * 0.50, h * 0.80), Offset(w * 0.70, h * 0.32), stemPaint);

    // Dây buộc bó rau màu rơm
    canvas.drawLine(
      Offset(w * 0.38, h * 0.68),
      Offset(w * 0.62, h * 0.68),
      Paint()
        ..color = const Color(0xFFD97706)
        ..strokeWidth = w * 0.055
        ..strokeCap = StrokeCap.round,
    );

    // Các lá thuôn nhọn đặc trưng rau muống
    final leafPaint = Paint()..color = const Color(0xFF1F6E58);
    void drawLeaf(Offset center, double angle) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      final p = Path()
        ..moveTo(0, -h * 0.14)
        ..quadraticBezierTo(w * 0.11, 0, 0, h * 0.12)
        ..quadraticBezierTo(-w * 0.11, 0, 0, -h * 0.14);
      canvas.drawPath(p, leafPaint);
      canvas.restore();
    }

    drawLeaf(Offset(w * 0.28, h * 0.32), -0.45);
    drawLeaf(Offset(w * 0.50, h * 0.24), 0.0);
    drawLeaf(Offset(w * 0.72, h * 0.34), 0.45);
  }

  void _drawCarrot(Canvas canvas, double w, double h) {
    // Cuống lá xanh
    final leafPaint = Paint()
      ..color = const Color(0xFF1F8A5B)
      ..strokeWidth = w * 0.07
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.66, h * 0.32), Offset(w * 0.76, h * 0.16), leafPaint);
    canvas.drawLine(Offset(w * 0.66, h * 0.32), Offset(w * 0.84, h * 0.26), leafPaint);
    canvas.drawLine(Offset(w * 0.66, h * 0.32), Offset(w * 0.62, h * 0.15), leafPaint);

    // Thân củ cà rốt nghiêng 45 độ
    canvas.save();
    canvas.translate(w * 0.48, h * 0.54);
    canvas.rotate(0.75);
    final body = Path()
      ..moveTo(-w * 0.14, -h * 0.24)
      ..quadraticBezierTo(0, -h * 0.30, w * 0.14, -h * 0.24)
      ..lineTo(w * 0.04, h * 0.26)
      ..quadraticBezierTo(0, h * 0.32, -w * 0.04, h * 0.26)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFFEA6A1F));

    final stripe = Paint()
      ..color = const Color(0xFFFDBA74)
      ..strokeWidth = w * 0.035
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(-w * 0.06, -h * 0.10), Offset(w * 0.06, -h * 0.10), stripe);
    canvas.drawLine(Offset(-w * 0.04, h * 0.04), Offset(w * 0.05, h * 0.04), stripe);
    canvas.restore();
  }

  void _drawEgg(Canvas canvas, double w, double h) {
    // Quả trứng đứng với ĐẦU TO HƯỚNG LÊN TRÊN (đúng mẹo bảo quản!)
    final eggPath = Path()
      ..moveTo(w * 0.50, h * 0.16)
      ..cubicTo(w * 0.74, h * 0.16, w * 0.78, h * 0.52, w * 0.68, h * 0.72)
      ..cubicTo(w * 0.61, h * 0.85, w * 0.39, h * 0.85, w * 0.32, h * 0.72)
      ..cubicTo(w * 0.22, h * 0.52, w * 0.26, h * 0.16, w * 0.50, h * 0.16)
      ..close();
    canvas.drawPath(eggPath, Paint()..color = const Color(0xFFE7B882));
    // Điểm nhấn sáng
    canvas.drawOval(
      Rect.fromLTWH(w * 0.36, h * 0.26, w * 0.11, h * 0.18),
      Paint()..color = const Color(0xFFFFF7ED),
    );
  }

  void _drawSalmon(Canvas canvas, double w, double h) {
    final fillet = Path()
      ..moveTo(w * 0.18, h * 0.64)
      ..quadraticBezierTo(w * 0.35, h * 0.24, w * 0.82, h * 0.32)
      ..quadraticBezierTo(w * 0.85, h * 0.62, w * 0.68, h * 0.74)
      ..quadraticBezierTo(w * 0.36, h * 0.78, w * 0.18, h * 0.64)
      ..close();
    canvas.drawPath(fillet, Paint()..color = const Color(0xFFFA7A55));

    // Vân mỡ trắng đặc trưng cá hồi
    final marble = Paint()
      ..color = const Color(0xFFFFECE5)
      ..strokeWidth = w * 0.04
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (final offset in [0.34, 0.49, 0.64]) {
      canvas.drawLine(
        Offset(w * offset, h * 0.34),
        Offset(w * (offset - 0.08), h * 0.68),
        marble,
      );
    }
  }

  void _drawGenericLeafBasket(Canvas canvas, double w, double h) {
    final leaf = Path()
      ..moveTo(w * 0.24, h * 0.74)
      ..quadraticBezierTo(w * 0.22, h * 0.24, w * 0.76, h * 0.24)
      ..quadraticBezierTo(w * 0.74, h * 0.74, w * 0.24, h * 0.74)
      ..close();
    canvas.drawPath(leaf, Paint()..color = AppTokens.primary);
    canvas.drawLine(
      Offset(w * 0.24, h * 0.74),
      Offset(w * 0.66, h * 0.34),
      Paint()
        ..color = Colors.white
        ..strokeWidth = w * 0.045
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _FoodVectorPainter oldDelegate) =>
      oldDelegate.foodName != foodName || oldDelegate.category != category;
}

/// Biểu đồ vòng tròn (Donut Chart) phong cách NoWaste hiển thị tỷ lệ thực phẩm
class PantryDonutChart extends StatelessWidget {
  final int freshCount;
  final int soonCount;
  final int urgentCount;
  final int savedCount;

  const PantryDonutChart({
    super.key,
    required this.freshCount,
    required this.soonCount,
    required this.urgentCount,
    required this.savedCount,
  });

  @override
  Widget build(BuildContext context) {
    final total = freshCount + soonCount + urgentCount + savedCount;
    return SizedBox(
      width: 148,
      height: 148,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(148, 148),
            painter: _DonutPainter(
              segments: [
                _DonutSegment(savedCount.toDouble(), AppTokens.primary),
                _DonutSegment(freshCount.toDouble(), AppTokens.fridgeMint),
                _DonutSegment(soonCount.toDouble(), AppTokens.warning),
                _DonutSegment(urgentCount.toDouble(), AppTokens.danger),
              ],
              trackColor: AppTokens.borderOf(context),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$total',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: AppTokens.textOf(context),
                ),
              ),
              Text(
                'Tổng món',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTokens.subtextOf(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DonutSegment {
  final double value;
  final Color color;
  const _DonutSegment(this.value, this.color);
}

class _DonutPainter extends CustomPainter {
  final List<_DonutSegment> segments;
  final Color trackColor;

  const _DonutPainter({
    required this.segments,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final total = segments.fold<double>(0, (sum, s) => sum + s.value);
    final rect = Rect.fromLTWH(12, 12, size.width - 24, size.height - 24);
    const strokeWidth = 18.0;

    if (total <= 0) {
      canvas.drawArc(
        rect,
        0,
        math.pi * 2,
        false,
        Paint()
          ..color = trackColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth,
      );
      return;
    }

    var startAngle = -math.pi / 2;
    for (final s in segments) {
      if (s.value <= 0) continue;
      final sweep = (s.value / total) * math.pi * 2;
      canvas.drawArc(
        rect,
        startAngle,
        sweep - 0.04 > 0 ? sweep - 0.04 : sweep,
        false,
        Paint()
          ..color = s.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) => true;
}
