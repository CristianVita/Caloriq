import 'dates.dart';
import 'entry_form.dart';

const minWeightKg = 20.0;
const maxWeightKg = 400.0;

/// The user's weight on one day.
class WeightEntry {
  const WeightEntry(this.date, this.kg);

  final LocalDate date;
  final double kg;

  @override
  bool operator ==(Object other) => other is WeightEntry && other.date == date && other.kg == kg;

  @override
  int get hashCode => Object.hash(date, kg);

  @override
  String toString() => '$date: $kg kg';
}

/// A typed weight ("72,5"), or null when it is not a plausible one.
double? parseWeight(String text) {
  final value = parseDecimal(text);
  return value != null && value >= minWeightKg && value <= maxWeightKg ? value : null;
}

/// How much the latest weight differs from the last one measured at least
/// [days] days before it; null without such a measurement. [entries] are oldest first.
double? changeOver(List<WeightEntry> entries, int days) {
  if (entries.isEmpty) return null;
  final limit = entries.last.date.plusDays(-days);
  for (final entry in entries.reversed) {
    if (!entry.date.isAfter(limit)) return entries.last.kg - entry.kg;
  }
  return null;
}
