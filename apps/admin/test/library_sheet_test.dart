import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ucs_admin/main.dart';
import 'package:ucs_admin/pages/library_application_sheet.dart';

Map<String, dynamic> _application({required String status}) => {
  'id': 41,
  'ref': 'SL-20260920-ABC123',
  'status': status,
  'full_name': 'Riya Sharma',
  'email': 'riya@example.com',
  'mobile': '9876543210',
  'membership_type': 'Monthly',
  'membership_fee': 1650,
  'start_date': '2026-09-20',
  'end_date': '2026-10-20',
  'membership_id': status == 'APPROVED' ? 'SL-2026-0004' : null,
  'renewal_count': 0,
  'renewal_fees': 0,
  'created_at': '2026-09-18T10:42:00.000Z',
  'identity_proof_type': 'Aadhaar Card',
  'identity_number': 'XXXX-1234',
  'data': {
    'fullName': 'Riya Sharma',
    'guardianName': 'Anil Sharma',
    'dateOfBirth': '2001-04-12',
    'gender': 'Female',
    'category': 'Student',
    'emailAddress': 'riya@example.com',
    'mobileNumber': '9876543210',
    'currentAddress': '12 Marine Lines',
    'city': 'Mumbai',
    'state': 'Maharashtra',
    'pinCode': '400002',
    'identityProofType': 'Aadhaar Card',
  },
};

Widget _host(Map<String, dynamic> application) {
  return MaterialApp(
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563eb)),
      extensions: const [AppColors.light],
    ),
    home: Scaffold(body: LibraryApplicationSheet(application: application)),
  );
}

void main() {
  testWidgets('renders a payment-submitted application at 360dp', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host(_application(status: 'PAYMENT_SUBMITTED')));
    await tester.pumpAndSettle();

    expect(find.text('Riya Sharma'), findsOneWidget);
    expect(find.textContaining('SL-20260920-ABC123'), findsOneWidget);
    expect(find.text('Verify payment'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);
    expect(find.text('Renew membership'), findsNothing);
  });

  testWidgets('approved application offers renewal, not rejection', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host(_application(status: 'APPROVED')));
    await tester.pumpAndSettle();

    expect(find.textContaining('SL-2026-0004'), findsWidgets);
    expect(find.text('Renew membership'), findsOneWidget);
    expect(find.text('Reject'), findsNothing);
    expect(find.text('Approve membership'), findsNothing);
  });

  testWidgets('approved application fits at 320dp', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host(_application(status: 'APPROVED')));
    await tester.pumpAndSettle();

    expect(find.text('Renew membership'), findsOneWidget);
    expect(find.textContaining('Monthly'), findsOneWidget);
  });

  testWidgets('submitted application explains why no action is available', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host(_application(status: 'SUBMITTED')));
    await tester.pumpAndSettle();

    expect(find.text('Awaiting applicant payment'), findsOneWidget);
    expect(
      find.text('Verify the payment here once it is recorded.'),
      findsOneWidget,
    );
    expect(find.text('Reject'), findsOneWidget);
    expect(find.text('Verify payment'), findsNothing);
    expect(find.text('Approve membership'), findsNothing);
  });
}
