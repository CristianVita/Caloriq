import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../data/barcode_scan.dart';
import '../platform/claude_app.dart';
import 'app_scope.dart';
import 'entry_screen.dart';
import 'format.dart';
import 'theme.dart';

/// Reads a product barcode and opens the entry form for meal [mealId].
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, required this.mealId});

  final int mealId;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  late final _scan = BarcodeScan(AppScope.of(context).catalog)..addListener(_scanChanged);
  var _replaced = false;

  @override
  void dispose() {
    _scan.dispose();
    super.dispose();
  }

  void _scanChanged() {
    if (_scan.value case Found(:final foodId, :final barcode)) {
      _replace(EntryScreen(mealId: widget.mealId, foodId: foodId, barcode: barcode));
    }
  }

  /// The form takes the scanner's place, so "back" returns to the search.
  void _replace(Widget screen) {
    if (_replaced || !mounted) return;
    _replaced = true;
    Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    // The camera is off while another tab is shown.
    final visible = TickerMode.valuesOf(context).enabled;
    return visible
        ? _Camera(
            scan: _scan,
            onCreate: (barcode) => _replace(EntryScreen(mealId: widget.mealId, newBarcode: barcode)),
          )
        : const Scaffold();
  }
}

class _Camera extends StatefulWidget {
  const _Camera({required this.scan, required this.onCreate});

  final BarcodeScan scan;
  final ValueChanged<String> onCreate;

  @override
  State<_Camera> createState() => _CameraState();
}

class _CameraState extends State<_Camera> {
  var _controller = _newController();

  static MobileScannerController _newController() => MobileScannerController(
    formats: const [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upcA, BarcodeFormat.upcE],
    // The default analysis size is too small for thin bars held at a distance.
    cameraResolution: const Size(1280, 720),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// A new controller asks for the permission again.
  void _restart() {
    final old = _controller;
    setState(() => _controller = _newController());
    old.dispose();
  }

  void _detected(BarcodeCapture capture) {
    for (final code in capture.barcodes) {
      final raw = code.rawValue;
      if (raw != null) {
        widget.scan.detected(raw, isUpcE: code.format == BarcodeFormat.upcE);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Scan barcode'),
      actions: [
        ValueListenableBuilder(
          valueListenable: _controller,
          builder: (context, camera, _) {
            if (!camera.isRunning || camera.torchState == TorchState.unavailable) return const SizedBox.shrink();
            final on = camera.torchState == TorchState.on;
            return IconButton(
              onPressed: _controller.toggleTorch,
              tooltip: on ? 'Turn torch off' : 'Turn torch on',
              icon: Icon(on ? Icons.flash_on : Icons.flash_off),
            );
          },
        ),
      ],
    ),
    body: MobileScanner(
      key: ValueKey(_controller),
      controller: _controller,
      onDetect: _detected,
      errorBuilder: (context, error) => error.errorCode == MobileScannerErrorCode.permissionDenied
          ? _noPermission()
          : _message('The camera could not be started. You can search by typing the barcode instead.', const []),
      overlayBuilder: (context, constraints) => Stack(
        fit: StackFit.expand,
        children: [
          // Aiming aid only: the whole picture is analysed.
          Center(
            child: FractionallySizedBox(
              widthFactor: 0.75,
              child: AspectRatio(
                aspectRatio: 1.8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: context.colors.primary, width: Spacing.xxs),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.all(Spacing.md),
              child: ValueListenableBuilder(valueListenable: widget.scan, builder: (_, state, _) => _panel(state)),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _noPermission() {
    final android = defaultTargetPlatform == TargetPlatform.android;
    return _message(
      'Caloriq needs the camera to read barcodes. Images are processed on your phone and never stored or sent '
      'anywhere.${android ? '' : ' Allow it in Settings > Caloriq.'}',
      [
        if (android) ...[
          FilledButton(onPressed: _restart, child: const Text('Allow camera')),
          // After two refusals Android no longer shows the request dialog.
          const TextButton(onPressed: openAppSettings, child: Text('Open app settings')),
        ],
      ],
    );
  }

  Widget _message(String text, List<Widget> actions) => ColoredBox(
    color: context.colors.surface,
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Spacing.screen),
        child: Column(
          spacing: Spacing.md,
          children: [
            Text(text, style: context.text.bodyLarge, textAlign: TextAlign.center),
            ...actions,
          ],
        ),
      ),
    ),
  );

  /// Status of the current lookup, over the camera picture.
  Widget _panel(ScanState state) {
    Widget text(String value) => Text(value, style: context.text.bodyMedium, textAlign: TextAlign.center);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: Spacing.xs,
            children: switch (state) {
              Scanning() => [text('Point the camera at the barcode on the package.')],
              LookingUp(:final barcode) => [const CircularProgressIndicator(), text('Looking up $barcode…')],
              Found() => [const CircularProgressIndicator()],
              Unresolved(:final barcode, :final failure) => [
                text(
                  failure == null
                      ? 'No product found for $barcode. You can create it; it will be recognised next time.'
                      : '$barcode: ${lookupMessage(failure)}',
                ),
                if (failure != null) FilledButton(onPressed: widget.scan.retry, child: const Text('Try again')),
                OutlinedButton(onPressed: () => widget.onCreate(barcode), child: const Text('Create food')),
                TextButton(onPressed: widget.scan.scanAgain, child: const Text('Scan again')),
              ],
            },
          ),
        ),
      ),
    );
  }
}
