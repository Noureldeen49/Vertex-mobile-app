import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vertex/main.dart';
import 'package:vertex/models/vertex_models.dart';
import 'package:vertex/screens/field_details.dart';
import 'package:vertex/screens/owner_editors.dart';
import 'package:vertex/theme/vertex_theme.dart';
import 'package:vertex/widgets/common.dart';

import 'support/demo_data.dart';
import 'support/demo_repository.dart';

void main() {
  test('ThemeController persists and restores dark/light preference', () async {
    String? stored = 'dark';
    final controller = ThemeController(
      reader: () async => stored,
      writer: (value) async => stored = value,
    );
    addTearDown(controller.dispose);

    expect(controller.mode, ThemeMode.light);
    await controller.load();
    expect(controller.isDark, isTrue);
    expect(controller.mode, ThemeMode.dark);

    controller.toggle();
    expect(controller.isDark, isFalse);
    await Future<void>.delayed(Duration.zero);
    expect(stored, 'light');

    controller.setMode(ThemeMode.dark);
    expect(controller.isDark, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(stored, 'dark');
  });

  testWidgets(
    'unified header hides role labels and toggles Light/Dark instantaneously across all three roles',
    (tester) async {
      String? stored = 'light';
      final controller = ThemeController(
        reader: () async => stored,
        writer: (value) async => stored = value,
      );
      addTearDown(controller.dispose);

      final repo = DemoRepository(clock: () => DateTime.utc(2026, 12, 13, 7));
      addTearDown(repo.dispose);
      await tester.binding.setSurfaceSize(const Size(1280, 860));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        VertexApp(
          repository: repo,
          themeController: controller,
          splashDuration: Duration.zero,
        ),
      );
      await tester.pumpAndSettle();

      // Auth screen starts in light mode with moon icon.
      expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);
      expect(find.byIcon(Icons.light_mode_outlined), findsNothing);

      for (final role in Role.values) {
        await repo.login(demoEmails[role]!, demoPassword);
        await tester.pumpAndSettle();

        // Role badge text is gone from the header across all three roles.
        expect(find.text('Field owner'), findsNothing);
        expect(find.text('Admin'), findsNothing);

        // Both theme toggle and notification bell are present.
        expect(find.byType(ThemeToggleButton), findsOneWidget);
        expect(find.byTooltip('Notifications'), findsOneWidget);

        // Toggle into dark mode if currently light, or back to light.
        final wasDark = controller.isDark;
        await tester.tap(find.byType(ThemeToggleButton));
        await tester.pumpAndSettle();
        expect(controller.isDark, !wasDark);
        expect(
          find.byIcon(
            controller.isDark
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'Field Details and Facility Editor render cleanly in Dark Mode with zero exceptions',
    (tester) async {
      final repo = DemoRepository(clock: () => DateTime.utc(2026, 12, 13, 7));
      addTearDown(repo.dispose);
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await repo.login(demoEmails[Role.player]!, demoPassword);
      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          darkTheme: vertexDarkTheme(),
          themeMode: ThemeMode.dark,
          home: FieldDetails(
            repo: repo,
            fieldId: 'f2',
            initialDate: DateTime.utc(2026, 12, 14),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Venue deposit · EGP 150'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await repo.login(demoEmails[Role.owner]!, demoPassword);
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('owner-editor-dark'),
          theme: vertexTheme(),
          darkTheme: vertexDarkTheme(),
          themeMode: ThemeMode.dark,
          home: FacilityEditor(
            repo: repo,
            facility: repo.ownedFacilities.first,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Location selected'), findsOneWidget);
      expect(find.text('Amenities'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Brand uses transparent dark logo without a white container pill in Dark Mode',
    (tester) async {
      String? stored = 'dark';
      final controller = ThemeController(
        reader: () async => stored,
        writer: (value) async => stored = value,
      );
      addTearDown(controller.dispose);
      await controller.load();

      final repo = DemoRepository(clock: () => DateTime.utc(2026, 12, 13, 7));
      addTearDown(repo.dispose);
      await tester.binding.setSurfaceSize(const Size(1280, 860));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        VertexApp(
          repository: repo,
          themeController: controller,
          splashDuration: Duration.zero,
        ),
      );
      await tester.pumpAndSettle();

      AssetImage brandAsset() {
        final image = tester.widget<Image>(
          find.descendant(of: find.byType(Brand), matching: find.byType(Image)).first,
        );
        return image.image as AssetImage;
      }

      bool hasWhiteContainerAncestor() {
        final ancestors = find.ancestor(
          of: find.byType(Brand).first,
          matching: find.byType(Container),
        );
        for (final container in tester.widgetList<Container>(ancestors)) {
          final dec = container.decoration;
          if (container.color == Colors.white ||
              (dec is BoxDecoration && dec.color == Colors.white)) {
            return true;
          }
        }
        return false;
      }

      expect(brandAsset().assetName, 'assets/branding/vertex-lockup-dark.png');
      expect(hasWhiteContainerAncestor(), isFalse);

      for (final role in Role.values) {
        await repo.login(demoEmails[role]!, demoPassword);
        await tester.pumpAndSettle();
        expect(brandAsset().assetName, 'assets/branding/vertex-lockup-dark.png');
        expect(hasWhiteContainerAncestor(), isFalse);
        expect(tester.takeException(), isNull);
      }

      // Admin has 4 tabs: Dashboard, Users, Fields, Profile in Dark Mode.
      for (final label in ['Dashboard', 'Users', 'Fields', 'Profile']) {
        final target = find.text(label).last;
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      // Switching back to Light Mode swaps to the original light logo asset.
      await tester.tap(find.byType(ThemeToggleButton));
      await tester.pumpAndSettle();
      expect(brandAsset().assetName, 'assets/branding/vertex-lockup.png');
    },
  );
}
