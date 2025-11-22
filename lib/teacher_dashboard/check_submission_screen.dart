import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:kis_performance_tracker/components/teacher_custom_scaffold.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart'; // For PDF preview
import 'package:cached_network_image/cached_network_image.dart'; // Image caching
import 'package:video_player/video_player.dart'; // For video preview
import 'package:webview_flutter/webview_flutter.dart'; // For Office document preview
import 'package:path_provider/path_provider.dart'; // For saving files
import 'dart:io'; // For File I/O
import 'package:intl/intl.dart';

class CheckSubmissionScreen extends StatefulWidget {
  final String sectionId;
  final String subjectId;
  final String activityId;
  final String studentLRN;
  final String fileUrl;

  const CheckSubmissionScreen({
    super.key,
    required this.sectionId,
    required this.subjectId,
    required this.activityId,
    required this.studentLRN,
    required this.fileUrl,
  });

  @override
  State<CheckSubmissionScreen> createState() => _CheckSubmissionScreenState();
}

class _CheckSubmissionScreenState extends State<CheckSubmissionScreen> {
  final TextEditingController scoreController = TextEditingController();
  final int maxScore = 30;
  bool isSubmitting = false;

  Map<String, dynamic>? submissionData;
  Map<String, dynamic>? activityData;
  DateTime? deadline;
  DateTime? submittedAt;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    // Load submission doc
    final subSnap =
        await FirebaseFirestore.instance
            .collection("Sections")
            .doc(widget.sectionId)
            .collection("subjects")
            .doc(widget.subjectId)
            .collection("Activities")
            .doc(widget.activityId)
            .collection("Submissions")
            .doc(widget.studentLRN)
            .get();

    // Load activity for deadline
    final actSnap =
        await FirebaseFirestore.instance
            .collection("Sections")
            .doc(widget.sectionId)
            .collection("subjects")
            .doc(widget.subjectId)
            .collection("Activities")
            .doc(widget.activityId)
            .get();

    if (subSnap.exists) {
      submissionData = subSnap.data();
      scoreController.text = (submissionData?['score']?.toString() ?? '');
      submittedAt = (submissionData?['submittedAt'] as Timestamp?)?.toDate();
    } else {
      submissionData = null;
      scoreController.text = '';
      submittedAt = null;
    }

    if (actSnap.exists) {
      activityData = actSnap.data();
      deadline = (activityData?['deadline'] as Timestamp?)?.toDate();
    } else {
      activityData = null;
      deadline = null;
    }

    setState(() {});
  }

  Future<void> _saveScore() async {
    final input = scoreController.text.trim();
    if (input.isEmpty || double.tryParse(input) == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Enter a valid score.")));
      return;
    }

    final score = double.parse(input);
    if (score > maxScore) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Score cannot exceed $maxScore.")));
      return;
    }

    final confirm = await showDialog(
      context: context,
      builder:
          (_) => AlertDialog(
            title: const Text("Confirm Grade"),
            content: Text("Submit score $score / $maxScore for this student?"),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text("Confirm"),
              ),
            ],
          ),
    );

    if (confirm != true) return;

    setState(() => isSubmitting = true);

    await FirebaseFirestore.instance
        .collection("Sections")
        .doc(widget.sectionId)
        .collection("subjects")
        .doc(widget.subjectId)
        .collection("Activities")
        .doc(widget.activityId)
        .collection("Submissions")
        .doc(widget.studentLRN)
        .set({'score': score}, SetOptions(merge: true));

    setState(() => isSubmitting = false);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("✅ Score recorded successfully.")),
    );
  }

  Future<void> _reopenSubmission() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (_) => AlertDialog(
            title: const Text("Confirm Reopen"),
            content: const Text(
              "Allow this student to resubmit/update after the deadline?",
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                child: const Text("Reopen"),
              ),
            ],
          ),
    );

    if (confirm == true) {
      await FirebaseFirestore.instance
          .collection("Sections")
          .doc(widget.sectionId)
          .collection("subjects")
          .doc(widget.subjectId)
          .collection("Activities")
          .doc(widget.activityId)
          .collection("Submissions")
          .doc(widget.studentLRN)
          .set({"locked": false}, SetOptions(merge: true));

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Submission reopened")));
    }
  }

  // Function to handle file action (Preview or Download)
  void _showFileActionDialog(BuildContext context, String fileUrl) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("What do you want to do?"),
          content: const Text(
            "Choose whether you want to preview or download the file.",
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context); // Close the dialog
                _previewFile(context, fileUrl); // Show preview
              },
              child: const Text("Preview"),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context); // Close the dialog
                _downloadFile(context, fileUrl); // Trigger download
              },
              child: const Text("Download"),
            ),
          ],
        );
      },
    );
  }

  // Function to handle file preview
  void _previewFile(BuildContext context, String fileUrl) {
    final ext = _getFileExtension(fileUrl);

    if (_isImage(ext)) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => _imagePreview(fileUrl)),
      );
    } else if (_isPdf(ext)) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => _pdfPreview(fileUrl)),
      );
    } else if (_isVideo(ext)) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => _videoPreview(fileUrl)),
      );
    } else if (_isOfficeDoc(ext)) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => _officeDocPreview(fileUrl)),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unsupported file type for preview')),
      );
    }
  }

  // Function to download the file
  Future<void> _downloadFile(BuildContext context, String fileUrl) async {
    try {
      // ✅ Extract clean, readable filename
      final uri = Uri.parse(fileUrl);
      final decodedPath = Uri.decodeFull(uri.pathSegments.last);
      final safeName = decodedPath.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final fileName =
          safeName.isEmpty
              ? "download_${DateTime.now().millisecondsSinceEpoch}.file"
              : safeName;

      // ✅ Create a Firebase Storage reference
      final ref = FirebaseStorage.instance.refFromURL(fileUrl);

      // ✅ Fetch file bytes
      final bytes = await ref.getData();
      if (bytes == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("❌ Failed to download the file.")),
        );
        return;
      }

      // ✅ Use proper path for internal storage
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$fileName');

      // ✅ Write bytes safely
      await file.writeAsBytes(bytes);

      // ✅ Confirm to user
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("✅ File saved as $fileName")));

      // ✅ Optionally open the file externally
      final uriFile = Uri.file(file.path);
      if (await canLaunchUrl(uriFile)) {
        await launchUrl(uriFile, mode: LaunchMode.externalApplication);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("⚠️ File saved but couldn’t be opened."),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("❌ Error downloading file: $e")));
      }
    }
  }

  // Helper function to extract file extension
  String _getFileExtension(String url) {
    final path = Uri.parse(url).path.toLowerCase();
    return path.split('.').last.split('?').first; // cleans ?alt=media
  }

  bool _isImage(String ext) =>
      ['png', 'jpg', 'jpeg', 'gif', 'bmp', 'webp'].contains(ext);
  bool _isPdf(String ext) => ext == 'pdf';
  bool _isVideo(String ext) => ['mp4', 'mov', 'avi', 'webm'].contains(ext);
  bool _isOfficeDoc(String ext) => [
    'doc',
    'docx',
    'ppt',
    'pptx',
    'xls',
    'xlsx',
    'odt',
    'ods',
    'odp',
    'rtf',
  ].contains(ext);

  // File preview widgets
  Widget _imagePreview(String fileUrl) {
    return Scaffold(
      appBar: AppBar(title: const Text("Image Preview")),
      body: Center(
        child: CachedNetworkImage(
          imageUrl: fileUrl,
          placeholder: (_, __) => const CircularProgressIndicator(),
          errorWidget: (_, __, ___) => const Icon(Icons.error),
        ),
      ),
    );
  }

  Widget _pdfPreview(String fileUrl) {
    return Scaffold(
      appBar: AppBar(title: const Text("PDF Preview")),
      body: SfPdfViewer.network(fileUrl),
    );
  }

  Widget _videoPreview(String fileUrl) {
    return Scaffold(
      appBar: AppBar(title: const Text("Video Preview")),
      body: VideoPreview(fileUrl: fileUrl),
    );
  }

  Widget _officeDocPreview(String fileUrl) {
    final encodedUrl = Uri.encodeComponent(fileUrl);
    final viewerUrl =
        'https://docs.google.com/viewer?url=$encodedUrl&embedded=true';

    final controller =
        WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..loadRequest(Uri.parse(viewerUrl));

    return Scaffold(
      appBar: AppBar(title: const Text("Document Preview")),
      body: WebViewWidget(controller: controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final studentName = submissionData?['studentName'] ?? widget.studentLRN;

    final missed =
        deadline != null &&
        DateTime.now().isAfter(deadline!) &&
        submittedAt == null;

    final fileLabel =
        widget.fileUrl.isNotEmpty ? "Tap to preview or download" : "No file";
    final deadlineText =
        deadline != null
            ? DateFormat('MMM d, yyyy • hh:mm a').format(deadline!)
            : null;
    final submittedText =
        submittedAt != null
            ? DateFormat('MMM d, h:mm a').format(submittedAt!)
            : null;

    return teacher_custom_scaffold(
      title: "Check Submission",
      bodyContent: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Student header with missed badge
            Row(
              children: [
                Expanded(
                  child: Text(
                    "Student: $studentName",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                if (missed)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.redAccent),
                    ),
                    child: const Text(
                      "Missed",
                      style: TextStyle(
                        color: Colors.redAccent,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
            if (deadlineText != null) Text("Deadline: $deadlineText"),
            if (submittedText != null) Text("Submitted: $submittedText"),

            const SizedBox(height: 16),

            // Submission file card
            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListTile(
                leading: const Icon(
                  Icons.file_present,
                  color: Colors.indigo,
                  size: 36,
                ),
                title: const Text("Submission File"),
                subtitle: Text(fileLabel),
                onTap:
                    widget.fileUrl.isNotEmpty
                        ? () => _showFileActionDialog(context, widget.fileUrl)
                        : null,
              ),
            ),

            const SizedBox(height: 24),

            // Score input
            Text(
              "Grade Submission",
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: scoreController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: "Enter Score (out of $maxScore)",
                filled: true, // ✅ enables background
                fillColor: Colors.grey[100], // ✅ subtle background color
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: theme.colorScheme.primary,
                    width: 2,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Submit button
            ElevatedButton.icon(
              onPressed: isSubmitting ? null : _saveScore,
              icon: const Icon(Icons.check_circle),
              label: Text(isSubmitting ? "Submitting..." : "Submit Grade"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Reopen button
            ElevatedButton.icon(
              onPressed: _reopenSubmission,
              icon: const Icon(Icons.lock_open),
              label: const Text("Reopen Submission"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class VideoPreview extends StatefulWidget {
  final String fileUrl;
  const VideoPreview({super.key, required this.fileUrl});

  @override
  State<VideoPreview> createState() => _VideoPreviewState();
}

class _VideoPreviewState extends State<VideoPreview> {
  late VideoPlayerController _controller;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.network(widget.fileUrl)
      ..initialize().then((_) {
        setState(() {});
        _controller.play();
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child:
          _controller.value.isInitialized
              ? AspectRatio(
                aspectRatio: _controller.value.aspectRatio,
                child: VideoPlayer(_controller),
              )
              : const CircularProgressIndicator(),
    );
  }
}
