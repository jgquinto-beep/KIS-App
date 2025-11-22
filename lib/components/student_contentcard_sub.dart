/* import 'package:flutter/material.dart';
import 'package:kis_performance_tracker/student_dashboard/subject_screens/quiz_module/quizmodule_barrel.dart';
import 'components_barrel.dart';

/// 🔹 REUSABLE CONTENT CARD
class ContentCard extends StatelessWidget {
  final String title;
  final String file;
  final String date;
  final IconData previewIcon;
  final bool showAnswerButton;

  const ContentCard({
    super.key,
    required this.title,
    required this.file,
    required this.date,
    required this.previewIcon,
    required this.showAnswerButton,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 5,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      margin: const EdgeInsets.only(bottom: 18),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 🔹 PREVIEW BOX
            Container(
              width: 90,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [accentColor, primaryColor],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                ),
              ),
              child: Center(
                child: Icon(previewIcon, color: Colors.white, size: 40),
              ),
            ),

            // 🔹 CONTENT
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 🔹 TITLE
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 6),

                    // 🔹 DATE + FILE
                    Text(
                      date,
                      style: const TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                    Text(
                      file,
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    const Spacer(),

                    // 🔹 BUTTONS (Wrapped for responsiveness)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _pillButton(
                          context,
                          label: "Download",
                          icon: Icons.download,
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text("Downloading file..."),
                              ),
                            );
                          },
                        ),
                        if (showAnswerButton)
                          _pillButton(
                            context,
                            label: "Answer",
                            icon: Icons.edit,
                            onTap: () {
                              final lowerTitle = title.toLowerCase();
                              if (lowerTitle.contains("quiz")) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => const QuizScreen(),
                                  ),
                                );
                              } else if (lowerTitle.contains("assessment")) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (context) => const AssessmentScreen(),
                                  ),
                                );
                              } else {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (context) =>
                                            const ActivityViewerScreen(),
                                  ),
                                );
                              }
                            },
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
    );
  }

  /// 🔹 MODERN PILL BUTTON
  Widget _pillButton(
    BuildContext context, {
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label, style: const TextStyle(fontSize: 14)),
      style: ElevatedButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: primaryColor,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
    );
  }
}
 */
