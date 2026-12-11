import 'package:blank_app_name/design.dart';
import 'package:blank_app_name/sign_in.dart';
import 'package:blank_app_name/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestState extends AppState {
  (String, String)? credentials;

  @override
  Future<void> signIn(String email, String password) async {
    credentials = (email, password);
  }
}

void main() {
  testWidgets('sign in submits an email and password', (tester) async {
    final state = _TestState();
    addTearDown(state.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: tsdTheme,
        home: SignInScreen(state: state),
      ),
    );

    final fields = find.byType(TextFormField);
    final button = find.widgetWithText(FilledButton, 'Sign in');
    await tester.enterText(fields.first, 'reader@example.test');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Enter your password.'), findsOneWidget);
    expect(state.credentials, isNull);

    await tester.enterText(fields.last, 'a demo password');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(state.credentials, ('reader@example.test', 'a demo password'));
  });
}
