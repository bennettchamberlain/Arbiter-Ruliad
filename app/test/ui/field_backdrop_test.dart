import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruliad_app/config/field_cubit.dart';
import 'package:ruliad_app/home/view/settings_page.dart';
import 'package:ruliad_app/ui/field_backdrop.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FieldCubit', () {
    test('is on when nothing has been saved', () {
      expect(FieldCubit().state, isTrue);
    });

    test('keeps an explicit off', () async {
      SharedPreferences.setMockInitialValues({
        'ruliad.field_background': false,
      });
      final prefs = await SharedPreferences.getInstance();
      expect(FieldCubit(prefs: prefs).state, isFalse);
    });
  });

  testWidgets(
    'fresh settings show the background, pinned while the page scrolls',
    (tester) async {
      tester.view.physicalSize = const Size(800, 320);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        BlocProvider(
          create: (_) => FieldCubit(),
          child: ShadApp(
            home: FieldLayer(child: SettingsPage(onClose: () {})),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      final checkbox = tester.widget<ShadCheckbox>(find.byType(ShadCheckbox));
      expect(checkbox.value, isTrue);

      final backdrop = find.byKey(const Key('field-backdrop'));
      expect(backdrop, findsOneWidget);
      final before = tester.getRect(backdrop);
      final viewport = tester.getSize(find.byType(FieldLayer));
      expect(before.left, 0);
      expect(before.right, viewport.width);
      expect(before.bottom, viewport.height);
      expect(before.height, viewport.height);

      await tester.drag(find.byType(ListView), const Offset(0, -240));
      await tester.pump();

      expect(tester.getRect(backdrop), before);
      expect(tester.takeException(), isNull);
    },
  );
}
