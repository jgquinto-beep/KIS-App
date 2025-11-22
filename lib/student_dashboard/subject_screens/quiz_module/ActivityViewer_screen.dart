import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

class ActivityViewerScreen extends StatefulWidget {
  final String sectionId;
  final String subjectId;
  final String activityId;

  const ActivityViewerScreen({
    super.key,
    required this.sectionId,
    required this.subjectId,
    required this.activityId,
  });

  @override
  State<ActivityViewerScreen> createState() => _ActivityViewerScreenState();
}

class _ActivityViewerScreenState extends State<ActivityViewerScreen> {
  Map<String, dynamic>? activityData;
  Map<String, dynamic>? existingSubmission;
  String? lrn;
  File? selectedFile;
  String textAnswer = "";
  bool isUploading = false;
  bool isLoading = true;
  bool isLocked = false;
  DateTime? deadline;
  String? uploadedFileUrl;
  String? uploadedText;
  DocumentReference<Map<String, dynamic>>? submissionRef;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    final prefs = await SharedPreferences.getInstance();
    lrn = prefs.getString('lrn');

    if (lrn == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("LRN not found in local storage.")),
      );
      return;
    }

    submissionRef = FirebaseFirestore.instance
        .collection("Sections")
        .doc(widget.sectionId)
        .collection("subjects")
        .doc(widget.subjectId)
        .collection("Activities")
        .doc(widget.activityId)
        .collection("Submissions")
        .doc(lrn);

    await _fetchActivityData();
    await _fetchSubmission();
  }

  Future<void> _fetchActivityData() async {
    try {
      final doc =
          await FirebaseFirestore.instance
              .collection("Sections")
              .doc(widget.sectionId)
              .collection("subjects")
              .doc(widget.subjectId)
              .collection("Activities")
              .doc(widget.activityId)
              .get();

      if (doc.exists) {
        final data = doc.data()!;
        final ts = data["deadline"] as Timestamp?;
        deadline = ts?.toDate();

        // baseline lock based on deadline; override in _fetchSubmission
        if (deadline != null && DateTime.now().isAfter(deadline!)) {
          isLocked = true;
        }

        setState(() {
          activityData = data;
        });
      }
    } catch (e) {
      debugPrint("⚠️ Error fetching activity: $e");
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> _fetchSubmission() async {
    if (submissionRef == null) return;
    final doc = await submissionRef!.get();
    if (doc.exists) {
      final data = doc.data()!;
      existingSubmission = data;
      uploadedFileUrl = data["fileUrl"];
      uploadedText = data["textAnswer"];

      // Respect teacher override via 'locked'
      final lockedFlag =
          data["locked"] as bool? ?? true; // default to locked post-deadline
      if (deadline != null && DateTime.now().isAfter(deadline!)) {
        isLocked = lockedFlag; // teacher sets false to reopen
      } else {
        isLocked = false; // before deadline, allow editing
      }
    } else {
      // No doc yet; lock if past deadline (until teacher reopens)
      isLocked = deadline != null && DateTime.now().isAfter(deadline!);
    }
    setState(() {});
  }

  Future<void> _pickFile() async {
    if (isLocked) return;

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'docx'],
    );

    if (result != null && result.files.single.path != null) {
      final pickedFile = File(result.files.single.path!);
      final fileName = pickedFile.path.split("/").last;
      final extension = fileName.split('.').last.toLowerCase();
      if (extension != 'pdf' && extension != 'docx') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Only PDF or DOCX files are allowed."),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
      setState(() => selectedFile = pickedFile);
    }
  }

  Future<void> _deleteStorageFileIfExists(String? url) async {
    if (url == null || url.isEmpty) return;
    try {
      final ref = FirebaseStorage.instance.refFromURL(url);
      await ref.delete();
    } catch (e) {
      debugPrint("⚠️ Failed to delete old file: $e");
    }
  }

  Future<void> _submitActivity() async {
    if (isLocked || isUploading) return;
    if (lrn == null) return;

    final prefs = await SharedPreferences.getInstance();
    final studentName = prefs.getString('name') ?? 'Unknown Student';

    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (_) => AlertDialog(
            title: const Text("Confirm submission"),
            content: Text(
              existingSubmission == null
                  ? "Submit your work? You can still update it before the deadline."
                  : "Update your submission? This will replace your previous file.",
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                child: const Text("Confirm"),
              ),
            ],
          ),
    );

    if (confirm != true) return;

    if (deadline != null && DateTime.now().isAfter(deadline!)) {
      setState(() => isLocked = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Deadline has passed — submission locked."),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => isUploading = true);

    try {
      String? fileUrl = uploadedFileUrl;

      if (selectedFile != null) {
        final fileName = selectedFile!.path.split("/").last;
        final extension = fileName.split('.').last.toLowerCase();
        if (extension != 'pdf' && extension != 'docx') {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Only PDF or DOCX files can be uploaded."),
              backgroundColor: Colors.redAccent,
            ),
          );
          setState(() => isUploading = false);
          return;
        }

        await _deleteStorageFileIfExists(uploadedFileUrl);

        final teacherId = widget.subjectId.split("_").last;
        final ref = FirebaseStorage.instance.ref().child(
          "teachers/$teacherId/activities/${widget.activityId}/submissions/$lrn/$fileName",
        );
        await ref.putFile(selectedFile!);
        fileUrl = await ref.getDownloadURL();
      }

      await submissionRef!.set({
        "fileUrl": fileUrl ?? "",
        "textAnswer": textAnswer.trim(),
        "submittedAt": FieldValue.serverTimestamp(),
        "locked": isLocked,
        "studentName": studentName,
      }, SetOptions(merge: true));

      await _fetchSubmission();

      setState(() {
        selectedFile = null;
        textAnswer = "";
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existingSubmission == null
                ? "✅ Submitted successfully!"
                : "✅ Submission updated!",
          ),
        ),
      );
    } catch (e) {
      debugPrint("❌ Error submitting: $e");
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Submission failed: $e")));
    } finally {
      setState(() => isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = activityData?["title"] ?? "Untitled Activity";
    final instructions = activityData?["instructions"] ?? "No instructions.";
    final fileUrl = activityData?["fileUrl"];
    final deadlineText =
        deadline != null
            ? DateFormat('MMM d, yyyy • hh:mm a').format(deadline!)
            : "No deadline";

    return student_custom_scaffold(
      title: "Activity Viewer",
      bodyContent:
          isLoading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 8,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ---------- HEADER ----------
                      Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 2,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                "Due: $deadlineText",
                                style: TextStyle(
                                  color:
                                      isLocked
                                          ? Colors.redAccent
                                          : Colors.green.shade800,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (fileUrl != null &&
                                  (fileUrl as String).isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8.0),
                                  child: OutlinedButton.icon(
                                    onPressed:
                                        () async =>
                                            await launchUrl(Uri.parse(fileUrl)),
                                    icon: const Icon(Icons.download),
                                    label: const Text(
                                      "Download Attached Activity File",
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(
                                        color: Colors.green,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const Divider(height: 32),
                      // ---------- INSTRUCTIONS ----------
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8.0),
                        child: Text(
                          "Instructions",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                      ),
                      Text(instructions),
                      const Divider(height: 32),
                      // ---------- TEXT ANSWER ----------
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8.0),
                        child: Text(
                          "Your Answer (Optional Text)",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                      ),
                      TextField(
                        maxLines: 5,
                        onChanged: (val) => textAnswer = val,
                        enabled: !isLocked,
                        controller: TextEditingController(text: uploadedText),
                        decoration: InputDecoration(
                          hintText:
                              isLocked
                                  ? "Deadline passed — editing locked."
                                  : "Type your answer here...",
                          filled: true,
                          fillColor: Colors.grey[100],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const Divider(height: 32),
                      // ---------- FILE UPLOAD ----------
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8.0),
                        child: Text(
                          "Attach File (Optional)",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          ElevatedButton.icon(
                            onPressed:
                                isLocked || isUploading ? null : _pickFile,
                            icon: const Icon(Icons.attach_file),
                            label: const Text("Choose File"),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              selectedFile != null
                                  ? selectedFile!.path.split("/").last
                                  : (uploadedFileUrl != null &&
                                          uploadedFileUrl!.isNotEmpty
                                      ? Uri.parse(
                                        uploadedFileUrl!,
                                      ).pathSegments.last
                                      : "No file selected"),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 32),
                      // ---------- SUBMIT BUTTON ----------
                      if (!isLocked)
                        ElevatedButton.icon(
                          onPressed: isUploading ? null : _submitActivity,
                          icon: const Icon(Icons.send),
                          label: Text(
                            isUploading
                                ? "Submitting..."
                                : existingSubmission == null
                                ? "Submit"
                                : "Update Submission",
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        )
                      else
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Center(
                            child: Text(
                              "🔒 Deadline has passed — submission locked.",
                              style: TextStyle(
                                color: Colors.redAccent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      const Divider(height: 32),
                      // ---------- SUBMISSION STATUS ----------
                      if (uploadedFileUrl != null ||
                          (uploadedText?.isNotEmpty ?? false))
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8.0),
                          child: Text(
                            "Your Submission",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                        ),
                      if (uploadedFileUrl != null)
                        Builder(
                          builder: (_) {
                            final uri = Uri.parse(uploadedFileUrl!);
                            final fileName =
                                uri.pathSegments.isNotEmpty
                                    ? uri.pathSegments.last
                                    : 'Unnamed file';

                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.file_present,
                                color: Colors.green,
                              ),
                              title: Text(
                                fileName,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: IconButton(
                                icon: const Icon(
                                  Icons.open_in_new, // ✅ fixed typo
                                  color: Colors.green,
                                ),
                                onPressed: () async => await launchUrl(uri),
                              ),
                            );
                          },
                        ),
                      if (uploadedText != null && uploadedText!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text("📝 ${uploadedText!}"),
                        ),
                    ],
                  ),
                ),
              ),
    );
  }
}
