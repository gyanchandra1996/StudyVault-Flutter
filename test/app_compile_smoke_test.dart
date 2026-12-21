import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_vault_flutter/main.dart' as app_main;
import 'package:study_vault_flutter/models/category.dart';
import 'package:study_vault_flutter/screens/main_screen.dart';
import 'package:study_vault_flutter/services/voice_service.dart';
import 'package:study_vault_flutter/widgets/category_visual_picker.dart';
import 'package:study_vault_flutter/widgets/formatted_note_content.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('App entry point and core services are importable and valid', () {
    expect(app_main.main, isA<Function>());
    expect(MainScreen, isNotNull);
    expect(VoiceService.instance, isNotNull);
  });

  testWidgets(
      'FormattedNoteContent renders inline formulas and long bullets cleanly',
      (tester) async {
    const sample = '• 1/2 = 50% | 1/3 = 33.33% | 1/4 = 25%\n'
        '• Profit = SP - CP\n'
        '• First long descriptive item about constitution | Second long descriptive item about fundamental rights';

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: FormattedNoteContent(
              data: sample,
              selectable: false,
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('1/2 = 50% | 1/3 = 33.33% | 1/4 = 25%'),
        findsOneWidget);
    expect(find.textContaining('Profit = SP - CP'), findsOneWidget);
    expect(find.textContaining('First long descriptive item'), findsOneWidget);
    expect(find.textContaining('Second long descriptive item'), findsOneWidget);
  });

  testWidgets('CategoryVisualBadge renders preset icon cleanly',
      (tester) async {
    final cat = Category(
      id: 1,
      title: 'Computer Science',
      color: '#2563EB',
      icon: 'computer',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CategoryVisualBadge(category: cat),
        ),
      ),
    );

    expect(find.byType(CategoryVisualBadge), findsOneWidget);
  });
}
