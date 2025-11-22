import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'welcome_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';

class RegisterScreen extends StatefulWidget {
  final void Function()? onTap;

  const RegisterScreen({super.key, required this.onTap});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  final TextEditingController _lrnController = TextEditingController();

  final List<String> _sections = [
    "Mayon",
    "Arayat",
    "Bulusan",
    "Iraya",
    "Batulao",
    "Daraitan",
    "Halcon",
    "Banahaw",
    "Apo",
    "Isarog",
    "Taal",
    "Kanlao",
    "Makiling",
    "Kitanglad",
  ];
  String? _selectedSection;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _lrnController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> registeruser() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final lrn = _lrnController.text.trim();
      final firestore = FirebaseFirestore.instance;

      final studentDoc = await firestore.collection("Students").doc(lrn).get();
      if (!studentDoc.exists) {
        throw Exception("This LRN is not in the school database.");
      }
      if (studentDoc.data()?['locked'] == true) {
        throw Exception("This LRN is already verified.");
      }

      final pendingDoc =
          await firestore.collection("PendingRegistrations").doc(lrn).get();
      if (pendingDoc.exists) {
        throw Exception("This LRN is already pending verification.");
      }

      final userCredential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text.trim(),
          );

      await userCredential.user?.sendEmailVerification();

      await firestore.collection("PendingRegistrations").doc(lrn).set({
        "name": _nameController.text.trim(),
        "email": _emailController.text.trim(),
        "section": _selectedSection,
        "uid": userCredential.user?.uid,
        "locked": false,
        "timestamp": FieldValue.serverTimestamp(),
      });

      if (mounted) await timedPopup10s(context);
    } on FirebaseAuthException catch (e) {
      showSnackBar(context, e.message ?? "Authentication error", isError: true);
    } catch (e) {
      showSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Container(
        width: double.infinity,
        height: MediaQuery.of(context).size.height,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF388E3C), Colors.white],
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                const SizedBox(height: 60),
                Image.asset('assets/images/KISLOGO.png', height: 120),
                const SizedBox(height: 20),
                const Text(
                  'Register for KIS Academic Tracker',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Take Care of Your Academic Journey!',
                  style: TextStyle(
                    fontSize: 16,
                    color: Color.fromARGB(179, 0, 110, 28),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 30),

                // Full Name
                TextFormField(
                  controller: _nameController,
                  decoration: _inputDecoration('Full Name', Icons.person),
                  validator:
                      (value) =>
                          value == null || value.isEmpty
                              ? "Enter your full name"
                              : null,
                ),
                const SizedBox(height: 16),

                // LRN
                TextFormField(
                  controller: _lrnController,
                  decoration: _inputDecoration('LRN', Icons.badge),
                  validator: (value) {
                    final trimmed = value?.trim();
                    if (trimmed == null || trimmed.isEmpty) return "Enter LRN";
                    if (!RegExp(r'^\d{12}$').hasMatch(trimmed)) {
                      return "LRN must be exactly 12 digits";
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Section
                DropdownButtonFormField<String>(
                  initialValue: _selectedSection,
                  decoration: _inputDecoration('Section', Icons.class_),
                  hint: const Text("Select Section"),
                  items:
                      _sections
                          .map(
                            (section) => DropdownMenuItem(
                              value: section,
                              child: Text(section),
                            ),
                          )
                          .toList(),
                  onChanged:
                      (value) => setState(() => _selectedSection = value),
                  validator:
                      (value) =>
                          value == null ? "Please select a section" : null,
                ),
                const SizedBox(height: 16),

                // Email
                TextFormField(
                  controller: _emailController,
                  decoration: _inputDecoration('Email', Icons.email),
                  keyboardType: TextInputType.emailAddress,
                  validator:
                      (value) =>
                          value != null && value.contains('@')
                              ? null
                              : "Enter a valid email",
                ),
                const SizedBox(height: 16),

                // Password
                PasswordField(
                  controller: _passwordController,
                  labelText: 'Password',
                ),
                const SizedBox(height: 16),

                // Confirm Password
                PasswordField(
                  controller: _confirmPasswordController,
                  labelText: 'Confirm Password',
                  requireValidation: true,
                  confirmController: _passwordController,
                  onlyMatchValidation:
                      true, // only check if passwords match, no strong password message
                ),

                const SizedBox(height: 16),
                // Register Button
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF388E3C),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _isLoading ? null : registeruser,
                    child:
                        _isLoading
                            ? const CircularProgressIndicator(
                              color: Colors.white,
                            )
                            : const Text(
                              "Register",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                  ),
                ),
                const SizedBox(height: 20),

                // Sign-in Redirect
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text("Already have an account? "),
                    GestureDetector(
                      onTap:
                          () => Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (context) => WelcomeScreen(onTap: () {}),
                            ),
                          ),
                      child: const Text(
                        "Sign in here",
                        style: TextStyle(
                          color: Colors.blueAccent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: Colors.grey[200],
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15.0),
        borderSide: BorderSide.none,
      ),
    );
  }
}
