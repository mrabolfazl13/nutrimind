import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/app_database.dart';
import '../core/nutrition/portions.dart';
import 'providers.dart';

/// Portion measures for one food, resolved once and cached.
///
/// The picker opens on tap, so this has to be cheap after the first read:
/// `food_portions` is indexed on `food_id` and typically holds 1–7 rows.
final AutoDisposeFutureProviderFamily<List<PortionMeasure>, int>
    foodPortionsProvider =
    FutureProvider.autoDispose.family<List<PortionMeasure>, int>(
  (Ref ref, int foodId) async {
    final List<FoodPortion> rows =
        await ref.watch(foodRepositoryProvider).portionsOf(foodId);
    return resolvePortions(<({String label, double grams, bool isDefault})>[
      for (final FoodPortion row in rows)
        (label: row.label, grams: row.grams, isDefault: row.isDefault),
    ]);
  },
);
