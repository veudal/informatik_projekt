import 'package:flutter/material.dart';
import 'package:birth_picker/birth_picker.dart';
import 'package:flutter/services.dart';
import 'package:informatik_projekt/services/api_service.dart';
import 'package:informatik_projekt/screens/splash_screen.dart';

class AddAccountInfoScreen extends StatefulWidget {
  const AddAccountInfoScreen({
    super.key,
    required this.email,
    required this.password,
  });

  final String email;
  final String password;

  @override
  State<StatefulWidget> createState() =>
      _AddAccountInfoScreenState(email, password);
}

class _AddAccountInfoScreenState extends State<AddAccountInfoScreen> {
  final TextEditingController displayNameController = TextEditingController();
  final TextEditingController firstNameController = TextEditingController();
  final TextEditingController lastNameController = TextEditingController();
  final FocusNode firstNameFocusNode = FocusNode();
  final FocusNode lastNameFocusNode = FocusNode();
  final FocusNode displayNameFocusNode = FocusNode();
  final String email;
  final String password;
  DateTime? birthDate;
  bool _isSubmitting = false;
  final ApiService _apiService = ApiService();

  bool _firstNameDone = false;
  bool _lastNameDone = false;
  bool _displayNameDone = false;

  static final BorderRadius _radius = BorderRadius.circular(12);
  static final DateTime _minBirthDate = DateTime(1900, 1, 1);

  _AddAccountInfoScreenState(this.email, this.password);

  @override
  void initState() {
    super.initState();
    displayNameController.addListener(onInputChange);
    firstNameController.addListener(onInputChange);
    lastNameController.addListener(onInputChange);
    firstNameFocusNode.addListener(_onFocusChange);
    lastNameFocusNode.addListener(_onFocusChange);
    displayNameFocusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    displayNameController.removeListener(onInputChange);
    firstNameController.removeListener(onInputChange);
    lastNameController.removeListener(onInputChange);
    firstNameFocusNode.removeListener(_onFocusChange);
    lastNameFocusNode.removeListener(_onFocusChange);
    displayNameFocusNode.removeListener(_onFocusChange);
    displayNameController.dispose();
    firstNameController.dispose();
    lastNameController.dispose();
    firstNameFocusNode.dispose();
    lastNameFocusNode.dispose();
    displayNameFocusNode.dispose();
    confirmFocusNode.dispose();
    super.dispose();
  }

  final FocusNode confirmFocusNode = FocusNode();

  void onBirthDateChanged(DateTime? dateTime) {
    birthDate = dateTime;
    onInputChange();

    if (isConfirmButtonEnabled()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) confirmFocusNode.requestFocus();
      });
    }
  }

  void _onFocusChange() {
    setState(() {
      if (!firstNameFocusNode.hasFocus) {
        _firstNameDone = firstNameController.text.trim().isNotEmpty;
      }
      if (!lastNameFocusNode.hasFocus) {
        _lastNameDone = lastNameController.text.trim().isNotEmpty;
      }
      if (!displayNameFocusNode.hasFocus) {
        _displayNameDone = displayNameController.text.trim().isNotEmpty;
      }
    });
  }

  void focusLastNameField([String? _]) {
    FocusScope.of(context).requestFocus(lastNameFocusNode);
  }

  void focusDisplayNameField([String? _]) {
    FocusScope.of(context).requestFocus(displayNameFocusNode);
  }

  void onDisplayNameSubmitted([String? _]) {
    FocusScope.of(context).unfocus();
    if (isConfirmButtonEnabled() && !_isSubmitting) {
      onPressConfirm();
    }
  }

  void onInputChange() {
    setState(() {
      // If a field was completed but is now emptied again, undo its progress.
      if (firstNameController.text.trim().isEmpty) _firstNameDone = false;
      if (lastNameController.text.trim().isEmpty) _lastNameDone = false;
      if (displayNameController.text.trim().isEmpty) _displayNameDone = false;
    });
  }

  bool get _isBirthDateValid {
    final date = birthDate;
    if (date == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return !date.isBefore(_minBirthDate) && !date.isAfter(today);
  }

  String? get _birthDateError {
    final date = birthDate;
    if (date == null) return null; // incomplete, so no error yet

    // Year not fully typed yet (fewer than 4 digits), so no error.
    if (date.year < 1000) return null;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (date.isBefore(_minBirthDate)) {
      return 'Das Geburtsdatum darf nicht vor 1900 liegen.';
    }
    if (date.isAfter(today)) {
      return 'Das Geburtsdatum darf nicht in der Zukunft liegen.';
    }
    return null;
  }

  bool isConfirmButtonEnabled() {
    return displayNameController.text.trim().isNotEmpty &&
        firstNameController.text.trim().isNotEmpty &&
        lastNameController.text.trim().isNotEmpty &&
        _isBirthDateValid;
  }

  double get _progress {
    final done = [
      _firstNameDone,
      _lastNameDone,
      _displayNameDone,
      _isBirthDateValid,
    ].where((e) => e).length;
    return done / 6 + 1 / 3;
  }

  InputDecoration _decoration(String hint) {
    return InputDecoration(
      border: OutlineInputBorder(borderRadius: _radius),
      hintText: hint,
    );
  }

  void onPressConfirm() async {
    setState(() {
      _isSubmitting = true;
    });

    try {
      final result = await _apiService.register(
        email,
        password,
        firstNameController.text,
        lastNameController.text,
        displayNameController.text,
        birthDate!,
      );

      if (!result['success']) {
        if (!mounted) return;
        String errorMessage =
            'Registrierung fehlgeschlagen. Bitte versuche es erneut.';
        if (result['statusCode'] == 409) {
          errorMessage =
              'Diese E-Mail ist bereits registriert. Bitte melden dich an.';
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFD32F2F),
            content: Text(
              errorMessage,
              style: const TextStyle(color: Color(0xFFFFFFFF), fontSize: 18),
            ),
          ),
        );
        return;
      }

      // Automatically login to get the token
      bool loginSuccess = await _apiService.login(email, password);

      if (!loginSuccess) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFFD32F2F),
            content: Text(
              'Konto erstellt, aber Anmeldung fehlgeschlagen.',
              style: TextStyle(color: Color(0xFFFFFFFF), fontSize: 18),
            ),
          ),
        );
        return;
      }

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const SplashScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Ein Fehler ist aufgetreten: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back),
        ),
        flexibleSpace: PreferredSize(
          preferredSize: const Size.fromHeight(5),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: _progress),
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOut,
            builder: (context, value, _) => LinearProgressIndicator(
              // null = indefinite animation while registering
              value: _isSubmitting ? null : value,
              minHeight: 5,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation(
                Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Center(
                child: Text(
                  'Details hinzufügen',
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: 320,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 24),
                    const Text('E-Mail'),
                    const SizedBox(height: 8),
                    TextField(
                      controller: TextEditingController(text: email),
                      keyboardType: TextInputType.emailAddress,
                      decoration: _decoration("Gib deine E-Mail ein"),
                      enabled: false,
                    ),
                    const SizedBox(height: 24),
                    const Text('Passwort'),
                    const SizedBox(height: 8),
                    TextField(
                      controller: TextEditingController(text: password),
                      obscureText: true,
                      decoration: _decoration("Gib dein Passwort ein"),
                      enabled: false,
                    ),
                    const SizedBox(height: 24),
                    const Text('Vorname'),
                    const SizedBox(height: 8),
                    TextField(
                      autofocus: true,
                      controller: firstNameController,
                      focusNode: firstNameFocusNode,
                      textInputAction: TextInputAction.next,
                      onSubmitted: focusLastNameField,
                      decoration: _decoration("Gib deinen Vornamen ein"),
                    ),
                    const SizedBox(height: 24),
                    const Text('Nachname'),
                    const SizedBox(height: 8),
                    TextField(
                      controller: lastNameController,
                      focusNode: lastNameFocusNode,
                      textInputAction: TextInputAction.next,
                      onSubmitted: focusDisplayNameField,
                      decoration: _decoration("Gib deinen Nachnamen ein"),
                    ),
                    const SizedBox(height: 24),
                    const Text('Anzeigename'),
                    const SizedBox(height: 8),
                    TextField(
                      controller: displayNameController,
                      focusNode: displayNameFocusNode,
                      textInputAction: TextInputAction.done,
                      onSubmitted: onDisplayNameSubmitted,
                      decoration: _decoration("Gib deinen Anzeigenamen ein"),
                    ),
                    const SizedBox(height: 24),
                    const Text('Geburtsdatum'),
                    BirthPicker(
                      locale: 'de_DE',
                      decorationBuilder: (bool isFocused) {
                        return BoxDecoration(
                          border: Border.all(
                            color: _birthDateError != null
                                ? Theme.of(context).colorScheme.error
                                : (isFocused ? Colors.blue : Colors.grey),
                            width: (isFocused || _birthDateError != null)
                                ? 2.0
                                : 1.0,
                          ),
                          borderRadius: _radius,
                        );
                      },
                      onChanged: onBirthDateChanged,
                    ),
                    if (_birthDateError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8, left: 4),
                        child: Text(
                          _birthDateError!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 64),
              SizedBox(
                width: 320,
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.tab):
                        () {}, // do nothing
                  },
                  child: FilledButton(
                    focusNode: confirmFocusNode,
                    onPressed: (isConfirmButtonEnabled() && !_isSubmitting)
                        ? onPressConfirm
                        : null,
                    child: const Text('Bestätigen'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
