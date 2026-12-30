import 'food.dart';

/// Foods kept under a name, to be logged again together.
class SavedMeal {
  const SavedMeal({required this.id, required this.name, required this.entries});

  final int id;
  final String name;

  /// Snapshots of the portions; their entry and meal ids are not meaningful.
  final List<FoodEntry> entries;
}
