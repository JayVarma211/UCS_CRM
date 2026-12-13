import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ucs_admin/main.dart';
import 'package:ucs_admin/widgets/library_application_card.dart';

Map<String, dynamic> _row({
  required String status,
  String name = 'Riya Sharma',
  String? id,
}) => {
  'id': 7,
  'ref': 'SL-20260920-ABCDEF',
  'status': status,
  'full_name': name,
  'email': 'riya.sharma.with.a.long.address@example.com',
  'mobile': '9876543210',
  'membership_type': 'Half-Yearly',
  'membership_fee': 9900,
  'start_date': '2026-01-31',
  'end_date': '2026-07-31',
  'membership_id': id,
};

Widget _host(Map<String, dynamic> row) {
  return MaterialApp(
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563eb)),
      extensions: const [AppColors.light],
    ),
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: LibraryApplicationCard(row: row, onTap: () {}),
      ),
    ),
  );
}

void main() {
  testWidgets('draws a long approved row at 320dp without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _host(
        _row(
          status: 'APPROVED',
          name: 'Riya Sharma With A Very Long Middle Name',
          id: 'SL-2026-0004',
        ),
      ),
    );
    await tester.pump();

    expect(
      find.text('Riya Sharma With A Very Long Middle Name'),
      findsOneWidget,
    );
    expect(find.textContaining('Expired'), findsOneWidget);
    expect(find.textContaining('SL-2026-0004'), findsNothing);
    expect(find.textContaining('Half-Yearly'), findsNothing);
    expect(find.textContaining('9,900'), findsNothing);
  });

  testWidgets('shows Active membership days on a live row', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final row = _row(
      status: 'APPROVED',
      id: 'SL-2026-0005',
    )..['end_date'] = '2099-12-31';
    await tester.pumpWidget(_host(row));
    await tester.pump();

    expect(find.text('Riya Sharma'), findsOneWidget);
    expect(find.textContaining('days'), findsOneWidget);
    expect(find.text('Active'), findsNothing);
  });

  testWidgets('draws a pending row at 360dp with the start countdown', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host(_row(status: 'PAYMENT_SUBMITTED')));
    await tester.pump();

    expect(find.text('Riya Sharma'), findsOneWidget);
    expect(find.text('Start overdue'), findsOneWidget);
    expect(find.textContaining('31 Jan'), findsNothing);
    expect(find.textContaining('Half-Yearly'), findsNothing);
  });
}
