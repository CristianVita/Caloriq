import 'package:flutter/foundation.dart';

import '../domain/barcodes.dart';
import '../network/food_database_api.dart';
import 'food_catalog_repository.dart';

/// What the scanner is doing with the code in front of the camera.
sealed class ScanState {
  const ScanState();
}

final class Scanning extends ScanState {
  const Scanning();
}

final class LookingUp extends ScanState {
  const LookingUp(this.barcode);

  final String barcode;
}

/// The entry form can be opened: a saved food ([foodId]) or an online product ([barcode]).
final class Found extends ScanState {
  const Found({this.foodId, this.barcode});

  final int? foodId;
  final String? barcode;
}

/// Neither saved nor online ([failure] is null), or the lookup failed.
final class Unresolved extends ScanState {
  const Unresolved(this.barcode, [this.failure]);

  final String barcode;
  final FoodLookupException? failure;
}

class BarcodeScan extends ValueNotifier<ScanState> {
  BarcodeScan(this._catalog) : super(const Scanning());

  final FoodCatalogRepository _catalog;
  var _disposed = false;

  /// A code seen by the camera. Ignored unless the scanner is waiting for one,
  /// so the same package in front of the lens is looked up only once; invalid
  /// codes are ignored and scanning goes on.
  Future<void> detected(String raw, {bool isUpcE = false}) async {
    if (value is! Scanning) return;
    final barcode = Barcodes.canonical(raw, isUpcE: isUpcE);
    if (barcode != null) await _lookUp(barcode);
  }

  Future<void> retry() async {
    if (value case Unresolved(:final barcode)) await _lookUp(barcode);
  }

  void scanAgain() => value = const Scanning();

  /// Saved foods first (works offline), then Open Food Facts.
  Future<void> _lookUp(String barcode) async {
    value = LookingUp(barcode);
    ScanState result;
    try {
      final saved = await _catalog.getFoodByBarcode(barcode);
      if (saved != null) {
        result = Found(foodId: saved.id);
      } else if (await _catalog.findOnline(barcode) != null) {
        result = Found(barcode: barcode);
      } else {
        result = Unresolved(barcode);
      }
    } on FoodLookupException catch (failure) {
      result = Unresolved(barcode, failure);
    }
    if (!_disposed) value = result;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
