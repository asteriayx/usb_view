import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/provisioning/wifi_password_field.dart';

void main() {
  testWidgets('password starts hidden and eye button toggles visibility', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WifiPasswordField(controller: TextEditingController()),
        ),
      ),
    );

    expect(
      tester.widget<TextField>(find.byType(TextField)).obscureText,
      isTrue,
    );
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);

    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump();

    expect(
      tester.widget<TextField>(find.byType(TextField)).obscureText,
      isFalse,
    );
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
  });
}
