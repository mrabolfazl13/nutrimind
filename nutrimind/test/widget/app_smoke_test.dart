import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrimind/app/app.dart';
import 'package:nutrimind/app/preferences.dart';
import 'package:nutrimind/app/providers.dart';
import 'package:nutrimind/app/theme/app_theme.dart';
import 'package:nutrimind/app/ui/app_card.dart';
import 'package:nutrimind/app/ui/nutrition_ring.dart';
import 'package:nutrimind/core/database/app_database.dart';
import 'package:nutrimind/core/database/repositories/food_repository.dart';
import 'package:nutrimind/features/foods/presentation/food_search_page.dart';

void main() {
  testWidgets('design system renders Persian text right to left', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Column(
              children: <Widget>[
                AppCard(
                  child: Text('کالری امروز'),
                ),
                const NutritionRing(
                  value: 0.5,
                  size: 80,
                  strokeWidth: 8,
                  colors: <Color>[Color(0xFF0F766E), Color(0xFF14B8A6)],
                  trackColor: Color(0xFFE6E9E8),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('کالری امروز'), findsOneWidget);
    expect(find.byType(NutritionRing), findsOneWidget);
  });

  testWidgets('app boots into onboarding when no profile exists', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          initialPreferencesProvider.overrideWithValue(const Preferences()),
        ],
        child: const NutriMindApp(onboardingCompleted: false),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('نوتری‌مایند'), findsWidgets);
    expect(find.textContaining('تغذیه‌ات را بشناس'), findsWidgets);
    expect(find.byType(PageView), findsOneWidget);
  });

  testWidgets('a custom food can be created from the search screen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          initialPreferencesProvider.overrideWithValue(const Preferences()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const FoodSearchPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    expect(find.text('ساخت غذای من'), findsWidgets);

    await tester.enterText(find.byType(TextFormField).at(0), 'املت خانگی');
    await tester.enterText(find.byType(TextFormField).at(2), '220');
    await tester.ensureVisible(find.text('ذخیرهٔ غذا'));
    await tester.tap(find.text('ذخیرهٔ غذا'));
    await tester.pumpAndSettle();

    expect(find.text('ساخت غذای من'), findsNothing);
    expect(await FoodRepository(db).count(), 1);
    expect(find.text('غذای من ساخته شد و در فهرست است.'), findsOneWidget);
  });
}