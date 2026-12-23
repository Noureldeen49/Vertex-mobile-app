import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vertex/models/vertex_models.dart';
import 'package:vertex/navigation/role_shell.dart';
import 'package:vertex/screens/auth.dart';
import 'package:vertex/screens/location_picker.dart';
import 'package:vertex/screens/owner_editors.dart';
import 'package:vertex/theme/vertex_theme.dart';

import 'support/demo_data.dart';
import 'support/demo_repository.dart';

// Minimal valid 1x1 transparent PNG so FlutterMap tiles finish loading offline.
final Uint8List _transparentTile = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class _FakeTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(_transparentTile);
}

Future<void> _fill(WidgetTester tester, String label, String value) async {
  final target = find.widgetWithText(TextFormField, label);
  await tester.ensureVisible(target);
  await tester.enterText(target, value);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'location picker returns tapped coordinates, confirms selection, validates and saves',
    (tester) async {
      final repo = DemoRepository(clock: () => DateTime.utc(2026, 12, 13, 7));
      addTearDown(repo.dispose);
      await repo.login(demoEmails[Role.owner]!, demoPassword);

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: FacilityEditor(
            repo: repo,
            locationPickerBuilder: (initial) => LocationPicker(
              initial: initial,
              tileProvider: _FakeTileProvider(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _fill(tester, 'Facility name', 'Regression Arena');
      await _fill(tester, 'Governorate', 'Cairo');
      await _fill(tester, 'District', 'Nasr City');
      await _fill(tester, 'Full Address', '10 Abbas El Akkad St');

      // Submitting without selecting a location must fail validation.
      final saveButton = find.widgetWithText(FilledButton, 'Save facility');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();
      expect(
        find.text('Select the facility location on the map.'),
        findsOneWidget,
      );
      expect(
        repo.ownedFacilities.any((f) => f.name == 'Regression Arena'),
        isFalse,
      );

      // Open the real LocationPicker (pre-decoded tile simulates fast network).
      final selectLocation = find.text('Select Location on Map');
      await tester.ensureVisible(selectLocation);
      await tester.tap(selectLocation);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final pickerContext = tester.element(find.byType(LocationPicker));
      await tester.runAsync(
        () => precacheImage(MemoryImage(_transparentTile), pickerContext),
      );
      await tester.pumpAndSettle();

      // Confirm button is disabled before a pin is placed.
      final useLocationFinder = find.widgetWithText(
        FilledButton,
        'Use this location',
      );
      expect(tester.widget<FilledButton>(useLocationFinder).onPressed, isNull);

      final mapFinder = find.byType(FlutterMap);
      expect(mapFinder, findsOneWidget);
      expect(find.bySemanticsLabel('Loading map'), findsNothing);
      expect(find.textContaining('could not load'), findsNothing);
      final mapCenter = tester.getCenter(mapFinder);
      await tester.tapAt(mapCenter + const Offset(24, -18));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      // Confirm button is now enabled and returns the tapped coordinates.
      expect(find.byIcon(Icons.location_pin), findsOneWidget);
      expect(
        tester.widget<FilledButton>(useLocationFinder).onPressed,
        isNotNull,
      );
      await tester.tap(useLocationFinder);
      await tester.pumpAndSettle();

      // Form displays clear confirmation and clears the validation error.
      expect(find.text('Location selected'), findsOneWidget);
      expect(find.text('Change Location on Map'), findsOneWidget);
      expect(
        find.text('Select the facility location on the map.'),
        findsNothing,
      );

      // Select a sport and save.
      final football = find.text('Football');
      await tester.ensureVisible(football);
      await tester.tap(football);
      await tester.pumpAndSettle();
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      final saved = repo.ownedFacilities.singleWhere(
        (f) => f.name == 'Regression Arena',
      );
      expect(saved.hasLocation, isTrue);
      expect(saved.latitude, isNot(0));
      expect(saved.longitude, isNot(0));
      // Should be near Cairo center with our tap offset.
      expect(saved.latitude, greaterThan(29.5));
      expect(saved.latitude, lessThan(30.6));
      expect(saved.longitude, greaterThan(30.7));
      expect(saved.longitude, lessThan(31.8));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'editing an existing facility preserves its saved location on back navigation',
    (tester) async {
      final repo = DemoRepository(clock: () => DateTime.utc(2026, 12, 13, 7));
      addTearDown(repo.dispose);
      await repo.login(demoEmails[Role.owner]!, demoPassword);
      final existing = repo.ownedFacilities.first;

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: FacilityEditor(
            repo: repo,
            facility: existing,
            locationPickerBuilder: (initial) => LocationPicker(
              initial: initial,
              tileProvider: _FakeTileProvider(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final expectedCoords =
          '${existing.latitude.toStringAsFixed(6)}, ${existing.longitude.toStringAsFixed(6)}';
      expect(find.text('Location selected'), findsOneWidget);
      expect(find.text(expectedCoords), findsOneWidget);
      expect(find.text('Change Location on Map'), findsOneWidget);

      // Open map picker, confirm existing pin is pre-selected, then back out.
      await tester.tap(find.text('Change Location on Map'));
      await tester.pumpAndSettle();
      expect(find.text(expectedCoords), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Original coordinates must remain intact.
      expect(find.text('Location selected'), findsOneWidget);
      expect(find.text(expectedCoords), findsOneWidget);

      // Update name and save without changing location.
      await _fill(tester, 'Facility name', '${existing.name} Updated');
      final saveButton = find.widgetWithText(FilledButton, 'Save facility');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      final updated = repo.facility(existing.id);
      expect(updated.name, '${existing.name} Updated');
      expect(updated.latitude, existing.latitude);
      expect(updated.longitude, existing.longitude);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'location picker normalizes wrapped longitudes across the antimeridian',
    (tester) async {
      LatLng? returned;
      await tester.binding.setSurfaceSize(const Size(400, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  returned = await Navigator.push<LatLng>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => LocationPicker(
                        initial: const LatLng(30.0444, 190.0),
                        tileProvider: _FakeTileProvider(),
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Out-of-range initial longitude is rejected rather than silently kept.
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Use this location'),
            )
            .onPressed,
        isNull,
      );

      expect(find.bySemanticsLabel('Loading map'), findsNothing);
      await tester.tapAt(tester.getCenter(find.byType(FlutterMap)));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Use this location'));
      await tester.pumpAndSettle();

      expect(returned, isNotNull);
      expect(validCoordinates(returned!.latitude, returned!.longitude), isTrue);
      expect(returned!.longitude, inInclusiveRange(-180, 180));
    },
  );

  testWidgets(
    'owner dashboard shows Dashboard title, nav label, and 2x2 real stats grid',
    (tester) async {
      final repo = DemoRepository(clock: () => DateTime.utc(2026, 12, 13, 7));
      addTearDown(repo.dispose);
      await repo.login(demoEmails[Role.owner]!, demoPassword);

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: RoleShell(repo: repo, role: Role.owner),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Dashboard'), findsNWidgets(2));
      expect(find.text('Owner overview'), findsNothing);
      expect(find.text('Overview'), findsNothing);
      expect(
        find.text('Manage your venues, schedules and reservations.'),
        findsNothing,
      );
      expect(find.text('Your booking activity'), findsOneWidget);
      expect(find.text('Facilities'), findsNWidgets(2)); // stat + nav bar
      expect(find.text('Active fields'), findsOneWidget);
      expect(find.text('Upcoming bookings'), findsOneWidget);
      expect(find.text('Completed bookings'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'login screen keeps local background image visible on both phone and wide viewports',
    (tester) async {
      final repo = DemoRepository(clock: () => DateTime.utc(2026, 12, 13, 7));
      addTearDown(repo.dispose);

      for (final size in [const Size(360, 740), const Size(1280, 860)]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MaterialApp(
            theme: vertexTheme(),
            home: AuthScreen(repo: repo),
          ),
        );
        await tester.pumpAndSettle();
        final bgFinder = find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName ==
                  'assets/branding/login-background.jpg',
        );
        expect(bgFinder, findsOneWidget, reason: 'Missing bg at $size');
        expect(find.text('Welcome back'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      await tester.binding.setSurfaceSize(null);
    },
  );
}
