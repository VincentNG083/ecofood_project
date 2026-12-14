import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../main.dart';
import '../services/food_api_service.dart';
import 'detected_foods_screen.dart';

class FoodScannerScreen extends StatefulWidget {
  final FoodApiService apiService;
  final bool isReceiptMode;

  const FoodScannerScreen({
    super.key,
    required this.apiService,
    required this.isReceiptMode,
  });

  @override
  State<FoodScannerScreen> createState() => _FoodScannerScreenState();
}

class _FoodScannerScreenState extends State<FoodScannerScreen> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _imageBytes;
  bool _isAnalyzing = false;
  final Stopwatch _analysisStopwatch = Stopwatch();
  Timer? _analysisTimer;
  Duration _analysisElapsed = Duration.zero;

  Future<void> _pickAndAnalyze(ImageSource source) async {
    final XFile? file = await _picker.pickImage(
      source: source,
      imageQuality: 85,
    );
    if (file == null) return;

    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _imageBytes = bytes;
      _isAnalyzing = true;
      _analysisElapsed = Duration.zero;
    });
    _analysisStopwatch
      ..reset()
      ..start();
    _analysisTimer?.cancel();
    _analysisTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _analysisElapsed = _analysisStopwatch.elapsed);
    });

    try {
      final detectedList = await widget.apiService.detectFoodsFromImage(
        imageBytes: bytes,
        isReceiptMode: widget.isReceiptMode,
      );
      if (!mounted) return;
      _stopAnalysisTimer();
      setState(() => _isAnalyzing = false);

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => DetectedFoodsScreen(
            apiService: widget.apiService,
            capturedImage: bytes,
            isReceiptMode: widget.isReceiptMode,
            detectedItems: detectedList,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _stopAnalysisTimer();
      setState(() => _isAnalyzing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTokens.danger,
          content: Text('Không thể nhận diện ảnh: $e'),
        ),
      );
    }
  }

  void _stopAnalysisTimer() {
    _analysisTimer?.cancel();
    _analysisTimer = null;
    _analysisStopwatch.stop();
    setState(() => _analysisElapsed = _analysisStopwatch.elapsed);
  }

  @override
  void dispose() {
    _analysisTimer?.cancel();
    _analysisStopwatch.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.isReceiptMode
        ? AppTokens.secondary
        : AppTokens.primary;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isReceiptMode ? 'Quét hóa đơn siêu thị' : 'Chụp bàn thực phẩm',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTokens.tint(accent, 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(Icons.tips_and_updates_outlined, color: accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.isReceiptMode
                          ? 'Đặt hóa đơn phẳng, đủ sáng để Gemini AI lọc ra các nguyên liệu nấu ăn.'
                          : 'Bày các thực phẩm vừa đi chợ lên bàn, giữ camera bao quát toàn bộ các món.',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppTokens.cardOf(context),
                  borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                  border: Border.all(
                    color: AppTokens.borderOf(context),
                    width: 1.5,
                  ),
                ),
                child: _isAnalyzing
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (_imageBytes != null) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                height: 110,
                                width: double.infinity,
                                child: Image.memory(
                                  _imageBytes!,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          CircularProgressIndicator(color: accent),
                          const SizedBox(height: 14),
                          const Text(
                            'Gemini Vision AI đang phân tích hình ảnh...',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.timer_outlined,
                                size: 17,
                                color: AppTokens.subtextOf(context),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Thời gian xử lý API: ${_formatElapsed(_analysisElapsed)}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppTokens.subtextOf(context),
                                ),
                              ),
                            ],
                          ),
                        ],
                      )
                    : _imageBytes != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                        child: Image.memory(_imageBytes!, fit: BoxFit.contain),
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: AppTokens.tint(accent, 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              widget.isReceiptMode
                                  ? Icons.receipt_long_rounded
                                  : Icons.dining_rounded,
                              size: 52,
                              color: accent,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Chọn chụp bằng Camera hoặc tải ảnh từ máy',
                            style: TextStyle(
                              color: AppTokens.subtextOf(context),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      ),
                    ),
                    onPressed: _isAnalyzing
                        ? null
                        : () => _pickAndAnalyze(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_rounded),
                    label: const Text(
                      'Mở Camera',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      ),
                    ),
                    onPressed: _isAnalyzing
                        ? null
                        : () => _pickAndAnalyze(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text(
                      'Chọn ảnh',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatElapsed(Duration elapsed) =>
      '${elapsed.inMinutes.toString().padLeft(2, '0')}:'
      '${(elapsed.inSeconds % 60).toString().padLeft(2, '0')}';
}
