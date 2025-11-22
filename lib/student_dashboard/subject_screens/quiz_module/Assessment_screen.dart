import 'package:flutter/material.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';
import 'package:kis_performance_tracker/components/student_custom_scaffold.dart';

/// QUIZ SCREEN (Empty Body)
class AssessmentScreen extends StatelessWidget {
  const AssessmentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return student_custom_scaffold(
      title: "Assessment",
      bodyContent: Column(
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: const Center(
                child: Text(
                  "No assessment content yet.",
                  style: TextStyle(
                    fontSize: 18,
                    color: Colors.grey,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
