import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kis_performance_tracker/auth/auth_barrel.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';
import 'package:kis_performance_tracker/teacher_dashboard/teacherdashboard.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../student_dashboard/student_barrel.dart';
import 'dart:convert';

class WelcomeScreen extends StatefulWidget {
  final void Function()? onTap;

  const WelcomeScreen({super.key, required this.onTap});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _idController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool isLoading = false;
  bool userAgreed = false;

  @override
  void initState() {
    super.initState();
    _checkUserLoginStatus();
  }

  Future<void> _checkUserLoginStatus() async {
    final prefs = await SharedPreferences.getInstance();
    String? lrn = prefs.getString('lrn');
    String? employeeId = prefs.getString('employeeId');

    if (lrn != null && lrn.isNotEmpty) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => DashboardScreen()),
      );
    } else if (employeeId != null && employeeId.isNotEmpty) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => TeacherDashboard()),
      );
    }
  }

  Future<void> signInHandler(String id, String password) async {
    if (!mounted) return;

    if (!userAgreed) {
      _showAgreementDialog();
      return;
    }

    setState(() => isLoading = true);

    String? errorMessage;
    bool success = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => const AlertDialog(
            title: Text("Signing in..."),
            content: SizedBox(
              height: 60,
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
    );

    try {
      if (id.length == 12) {
        success = await signInStudent(id, password);
      } else {
        await signInTeacher(id, password);
        success = true;
      }
    } catch (e) {
      errorMessage = e.toString();
    }

    if (mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }

    if (!mounted) return;

    if (success) {
      _idController.clear();
      _passwordController.clear();

      await Future.delayed(const Duration(milliseconds: 300));

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder:
                (_) => id.length == 12 ? DashboardScreen() : TeacherDashboard(),
          ),
        );
      }
    } else {
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder:
            (_) => AlertDialog(
              title: const Text("Error"),
              content: Text(errorMessage ?? "Something went wrong."),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("OK"),
                ),
              ],
            ),
      );
    }

    if (mounted) {
      setState(() => isLoading = false);
    }
  }

  // ------------------- Student Login -------------------
  Future<bool> signInStudent(String lrn, String password) async {
    final firestore = FirebaseFirestore.instance;

    try {
      String? email;
      bool loginReady = false;

      final studentDoc = await firestore.collection("Students").doc(lrn).get();

      if (studentDoc.exists) {
        final data = studentDoc.data()!;
        email = data['email'];
        if (email != null && data['locked'] == true) {
          loginReady = true;
        }
      }

      if (!loginReady) {
        final pendingDoc =
            await firestore.collection("PendingRegistrations").doc(lrn).get();
        if (pendingDoc.exists) {
          final pendingData = pendingDoc.data()!;
          final pendingEmail = pendingData['email'];
          final pendingSection = pendingData['section'];

          if (pendingEmail != null) {
            final tempCred = await FirebaseAuth.instance
                .signInWithEmailAndPassword(
                  email: pendingEmail,
                  password: password,
                );

            User? pendingUser = tempCred.user;
            await pendingUser?.reload();
            pendingUser = FirebaseAuth.instance.currentUser;

            if (pendingUser != null && pendingUser.emailVerified) {
              await firestore.collection("Students").doc(lrn).set({
                ...pendingData,
                'locked': true,
              });

              await firestore.collection("Sections").doc(pendingSection).set({
                "students": FieldValue.arrayUnion([
                  {
                    "lrn": lrn,
                    "name": pendingData['name'] ?? '',
                    "profile_picture_url": "",
                  },
                ]),
              }, SetOptions(merge: true));

              await firestore
                  .collection("PendingRegistrations")
                  .doc(lrn)
                  .delete();
              await FirebaseAuth.instance.signOut();

              final newStudentDoc =
                  await firestore.collection("Students").doc(lrn).get();
              final newData = newStudentDoc.data()!;
              email = newData['email'];
              if (email != null && newData['locked'] == true) {
                loginReady = true;
              }
            } else {
              await FirebaseAuth.instance.signOut();
              throw Exception("Email not verified. Cannot proceed.");
            }
          }
        }
      }

      if (loginReady && email != null) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );

        final studentDoc =
            await firestore.collection("Students").doc(lrn).get();
        if (studentDoc.exists) {
          final data = studentDoc.data()!;
          final prefs = await SharedPreferences.getInstance();

          await prefs.setString('lrn', lrn);
          await prefs.setString('name', data['name'] ?? '');
          await prefs.setString('email', data['email'] ?? '');
          await prefs.setString('section', data['section'] ?? '');
          await prefs.setString('profileUrl', data['profileUrl'] ?? '');
          await prefs.setString('uid', data['uid'] ?? '');
          await prefs.setString('timestamp', DateTime.now().toIso8601String());

          FirebaseMessaging messaging = FirebaseMessaging.instance;
          final sectionId = data['section'];

          await messaging.subscribeToTopic("section_$sectionId");
          await messaging.subscribeToTopic("student_$lrn");
        }

        return true;
      } else {
        throw Exception("No valid account found or email not verified.");
      }
    } catch (e) {
      throw Exception("Student sign-in failed: ${e.toString()}");
    }
  }

  // ------------------- Teacher Login -------------------
  Future<void> signInTeacher(String employeeId, String password) async {
    final firestore = FirebaseFirestore.instance;

    final teacherDoc =
        await firestore.collection("Teachers").doc(employeeId).get();

    if (!teacherDoc.exists) {
      throw Exception("Employee ID not found. Please contact admin.");
    }

    final data = teacherDoc.data()!;
    final email = data['email'];

    await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email,
      password: password,
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('employeeId', employeeId);
    await prefs.setString('name', data['name'] ?? '');
    await prefs.setString('subject', data['subject'] ?? '');
    await prefs.setString('subjectId', data['subjectId'] ?? '');
    await prefs.setString('email', email);
    await prefs.setString('profileUrl', data['profileUrl'] ?? '');
    await prefs.setStringList(
      'handled_sections',
      List<String>.from(data['handled_sections'] ?? []),
    );
    await prefs.setString('uid', data['uid'] ?? '');

    final scheduleMap = Map<String, dynamic>.from(data['schedule'] ?? {});
    await prefs.setString('schedule', jsonEncode(scheduleMap));

    FirebaseMessaging messaging = FirebaseMessaging.instance;
    final handledSections = List<String>.from(data['handled_sections'] ?? []);

    await messaging.subscribeToTopic("teacher_$employeeId");

    for (final sid in handledSections) {
      await messaging.subscribeToTopic("teacher_section_$sid");
    }
  }

  // ---------------------- Agreement Dialog ----------------------
  void _showAgreementDialog({bool previewOnly = false}) {
    showDialog(
      context: context,
      barrierDismissible: !previewOnly,
      builder:
          (_) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            title: const Text(
              "📘 User Privacy & Usage Agreement",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: 420,
              child: Scrollbar(
                thumbVisibility: true,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: const Text("""
(agreement text unchanged)
                """, style: TextStyle(fontSize: 14, height: 1.6)),
                ),
              ),
            ),
            actionsAlignment: MainAxisAlignment.end,
            actions: [
              if (!previewOnly)
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    "Close",
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              TextButton(
                onPressed: () {
                  setState(() => userAgreed = true);
                  Navigator.pop(context);
                },
                child: const Text(
                  "I Agree",
                  style: TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
    );
  }

  // ------------------------- UI FIXED -------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: SingleChildScrollView(
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(24.0),
            width: double.infinity,

            // ❌ Removed height — this FIXES the layout
            // height: MediaQuery.of(context).size.height,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF388E3C), Colors.white],
              ),
            ),

            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // ❌ Removed Expanded — this FIXES spacing and clipping
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 130),
                      Image.asset('assets/images/KISLOGO.png', height: 150),
                      const SizedBox(height: 20),
                      const Text(
                        'KIS-SELF ACADEMIC',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const Text(
                        'PERFORMANCE TRACKER',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Take Care of Your Academic Journey!',
                        style: TextStyle(
                          fontSize: 16,
                          color: Color.fromARGB(179, 0, 110, 28),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 100),

                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _idController,
                          decoration: InputDecoration(
                            labelText: 'ID (LRN or Employee ID)',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(15.0),
                              borderSide: BorderSide.none,
                            ),
                            filled: true,
                            fillColor: Colors.grey[200],
                            prefixIcon: const Icon(Icons.person_outline),
                          ),
                          validator:
                              (value) =>
                                  value!.isEmpty
                                      ? 'Please enter your ID'
                                      : null,
                        ),

                        const SizedBox(height: 20),

                        PasswordField(
                          controller: _passwordController,
                          labelText: 'Password',
                          requireValidation: false,
                        ),

                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const ForgotPasswordScreen(),
                                ),
                              );
                            },
                            child: const Text(
                              "Forgot Password?",
                              style: TextStyle(
                                color: Colors.blueAccent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 15),

                        MyButton(
                          text: "Sign in",
                          onTap:
                              isLoading
                                  ? null
                                  : () {
                                    if (_formKey.currentState!.validate()) {
                                      signInHandler(
                                        _idController.text.trim(),
                                        _passwordController.text.trim(),
                                      );
                                    }
                                  },
                        ),

                        const SizedBox(height: 10),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text("Don't have an account? "),
                            GestureDetector(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (_) => RegisterScreen(onTap: () {}),
                                  ),
                                );
                              },
                              child: const Text(
                                "Register here",
                                style: TextStyle(
                                  color: Colors.blueAccent,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 10),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Checkbox(
                              value: userAgreed,
                              onChanged: (val) {
                                setState(() {
                                  userAgreed = val ?? false;
                                });
                              },
                              activeColor: Colors.green,
                            ),
                            Flexible(
                              child: GestureDetector(
                                onTap:
                                    () =>
                                        _showAgreementDialog(previewOnly: true),
                                child: const Text.rich(
                                  TextSpan(
                                    text: "I have read and agree to the ",
                                    style: TextStyle(color: Colors.black87),
                                    children: [
                                      TextSpan(
                                        text: "User Agreement",
                                        style: TextStyle(
                                          color: Colors.lightBlue,
                                          decoration: TextDecoration.underline,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ],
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
    );
  }
}
