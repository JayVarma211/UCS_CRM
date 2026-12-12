import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ucs_admin/main.dart';
import 'package:ucs_admin/pages/library_page.dart';

ThemeData _theme() => ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563eb)),
  extensions: const [AppColors.light],
);

Widget _host() {
  return MaterialApp(theme: _theme(), home: const LibraryPage());
}

Widget _loadedHost() {
  return MaterialApp(
    theme: _theme(),
    home: LibraryPage(
      loader: () async => const SevakLibrarySnapshot(
        dashboard: {
          'total': 32,
          'byStatus': {
            'SUBMITTED': 8,
            'PAYMENT_SUBMITTED': 4,
            'VERIFIED': 2,
            'APPROVED': 16,
            'REJECTED': 2,
          },
        },
        rows: [
          {
            'id': 1,
            'ref': 'SL-20261201-ABC12',
            'status': 'PAYMENT_SUBMITTED',
            'full_name': 'Riya Sharma',
            'membership_type': 'Monthly',
            'membership_fee': 1650,
            'start_date': '2026-12-01',
            'end_date': '2027-01-01',
          },
          {
            'id': 2,
            'ref': 'SL-20261101-DEF34',
            'status': 'APPROVED',
            'full_name': 'Neha Kulkarni',
            'membership_type': 'Half-Yearly',
            'membership_fee': 9900,
            'start_date': '2026-11-01',
            'end_date': '2027-05-01',
            'membership_id': 'SL-2026-0011',
          },
        ],
        total: 32,
      ),
    ),
  );
}

void main() {
  testWidgets(
    'shows the library header and a retry when the API is unreachable',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      expect(find.text('Library'), findsOneWidget);
      expect(find.text('Sevak Library memberships'), findsOneWidget);
      expect(find.text('Could not load the library'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    },
  );

  testWidgets('fits the smallest supported width without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    // Any RenderFlex overflow is reported as a test failure by the framework;
    // this assertion simply proves the screen reached a settled state.
    expect(find.text('Library'), findsOneWidget);
  });

  testWidgets('renders loaded rows and opens the filter sheet at 320dp', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_loadedHost());
    await tester.pumpAndSettle();

    expect(find.text('Applications'), findsOneWidget);
    expect(find.text('Riya Sharma'), findsOneWidget);
    expect(find.text('Neha Kulkarni'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);

    await tester.tap(find.byIcon(LucideIcons.slidersHorizontal));
    await tester.pumpAndSettle();

    expect(find.text('Filter applications'), findsOneWidget);
    expect(find.text('All applications'), findsOneWidget);
    expect(find.text('Renewals due'), findsOneWidget);
  });
}
