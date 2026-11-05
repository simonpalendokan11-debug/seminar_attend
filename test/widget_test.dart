
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seminarattenddd/screens/auth/login_page.dart';
void main() {
  testWidgets('SeminarAttend login screen displays',
          (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: LoginPage(),
          ),
        );

        expect(find.text('SeminarAttend'), findsOneWidget);
        expect(find.text('Selamat Datang'), findsOneWidget);
        expect(find.text('Email'), findsOneWidget);
        expect(find.text('Kata sandi'), findsOneWidget);
        expect(find.text('MASUK'), findsOneWidget);
      });
}
