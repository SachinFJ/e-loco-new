import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'design.dart';
import 'state.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.state});
  final AppState state;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidePassword = true;
  Object? _error;

  AppState get state => widget.state;

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await state.signIn(_email.text.trim(), _password.text);
      TextInput.finishAutofillContext();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: lightSystemUi,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                children: [
                  Row(
                    children: [
                      const RailEmblem(size: 48),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          appName,
                          style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const CatenaryStrip(height: 70),
                  const SizedBox(height: 24),
                  Text(
                    state.label('Sign in', 'लॉगिन करें'),
                    style: text.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    state.label(
                      'Enter your email address and password.',
                      'अपना ईमेल पता और पासवर्ड दर्ज करें।',
                    ),
                  ),
                  const SizedBox(height: 24),
                  AutofillGroup(
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _email,
                            enabled: !_busy,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [
                              AutofillHints.username,
                              AutofillHints.email,
                            ],
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: state.label(
                                'Email address',
                                'ईमेल पता',
                              ),
                              prefixIcon: const Icon(
                                Icons.mail_outline_rounded,
                                size: 21,
                              ),
                            ),
                            validator: (value) =>
                                RegExp(
                                  r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                ).hasMatch(value?.trim() ?? '')
                                ? null
                                : state.label(
                                    'Enter a valid email address.',
                                    'सही ईमेल पता दर्ज करें।',
                                  ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _password,
                            enabled: !_busy,
                            obscureText: _hidePassword,
                            autofillHints: const [AutofillHints.password],
                            autocorrect: false,
                            enableSuggestions: false,
                            textInputAction: TextInputAction.go,
                            decoration: InputDecoration(
                              labelText: state.label('Password', 'पासवर्ड'),
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                                size: 21,
                              ),
                              suffixIcon: IconButton(
                                tooltip: _hidePassword
                                    ? state.label(
                                        'Show password',
                                        'पासवर्ड दिखाएँ',
                                      )
                                    : state.label(
                                        'Hide password',
                                        'पासवर्ड छिपाएँ',
                                      ),
                                onPressed: () => setState(
                                  () => _hidePassword = !_hidePassword,
                                ),
                                icon: Icon(
                                  _hidePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: (value) => value == null || value.isEmpty
                                ? state.label(
                                    'Enter your password.',
                                    'अपना पासवर्ड दर्ज करें।',
                                  )
                                : null,
                            onFieldSubmitted: (_) => _submit(),
                          ),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<String>(
                            initialValue: state.locale,
                            decoration: InputDecoration(
                              labelText: state.label('Language', 'भाषा'),
                              prefixIcon: const Icon(
                                Icons.translate_rounded,
                                size: 21,
                              ),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'en',
                                child: Text('English'),
                              ),
                              DropdownMenuItem(
                                value: 'hi',
                                child: Text('हिंदी'),
                              ),
                            ],
                            onChanged: (value) {
                              if (value != null) state.changeLocale(value);
                            },
                          ),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(
                                state.errorMessage(_error!),
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                          const SizedBox(height: 26),
                          FilledButton(
                            onPressed: _busy ? null : _submit,
                            child: _busy
                                ? const SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(state.label('Sign in', 'लॉगिन करें')),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
