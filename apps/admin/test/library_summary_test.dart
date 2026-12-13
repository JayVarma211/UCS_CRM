import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ucs_admin/main.dart';
import 'package:ucs_admin/widgets/library_summary_card.dart';

Widget _host({
  String selectedStatus = 'all',
  bool renewalsOnly = false,
  ValueChanged<String>? onSelect,
  VoidCallback? onRenewals,
}) {
  return MaterialApp(
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563eb)),
      extensions: const [AppColors.light],
    ),
    home: Scaffold(
      body: LibrarySummaryCard(
        total: 1240,
        pending: 87,
        awaiting: 19,
        verified: 12,
        approved: 1102,
        rejected: 8,
        renewalsDue: 6,
        selectedStatus: selectedStatus,
        renewalsOnly: renewalsOnly,
        onSelectStatus: onSelect ?? (_) {},
        onToggleRenewals: onRenewals ?? () {},
      ),
    ),
  );
}

void main() {
  testWidgets('shows the buckets and total at 320dp', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host());
    await tester.pump();

    expect(find.text('1,240 memberships'), findsOneWidget);
    expect(find.text('87'), findsOneWidget);
    expect(find.text('19'), findsOneWidget);
    expect(find.text('1,102'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('To verify'), findsOneWidget);
    expect(find.text('Approved'), findsOneWidget);
    expect(find.text('Renewals'), findsOneWidget);
  });

  testWidgets('a metric applies its filter', (tester) async {
    String? selected;
    var renewals = false;
    await tester.pumpWidget(
      _host(
        onSelect: (status) => selected = status,
        onRenewals: () => renewals = true,
      ),
    );
    await tester.pump();

    await tester.tap(find.text('To verify'));
    expect(selected, 'PAYMENT_SUBMITTED');

    await tester.tap(find.text('Renewals'));
    expect(renewals, isTrue);
  });
}
