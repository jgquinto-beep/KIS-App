import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;

void displayMessageToUser(String message, BuildContext context) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(title: Text(message)),
  );
}

void showSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        message,
        style: TextStyle(
          color: isError ? Colors.red : Colors.green,
          fontWeight: FontWeight.bold,
        ),
      ),
      backgroundColor: Colors.white,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      duration: const Duration(seconds: 3),
    ),
  );
}

//for registration confirmation
Future<void> timedPopup10s(BuildContext context) async {
  late Timer timer;

  // Show the dialog
  if (context.mounted) {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        timer = Timer(const Duration(seconds: 10), () {
          if (dialogContext.mounted) {
            Navigator.of(dialogContext).pop(); // Close dialog automatically
          }
        });
        return AlertDialog(
          title: const Text('Verification Sent'),
          content: const Text(
            'A verification email has been sent. Please check your inbox (and spam folder) before signing in. This window will automatically close in 10 seconds..',
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('OK'),
              onPressed: () {
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop(); // Close dialog manually
                }
              },
            ),
          ],
        );
      },
    );
  }

  // This code runs after the dialog has been closed.
  // It ensures the timer is cancelled and the user is logged out.
  if (timer.isActive) {
    timer.cancel();
  }

  await FirebaseAuth.instance.signOut();

  // Go back to the previous screen (presumably login)
  if (context.mounted) {
    Navigator.pop(context);
  }
}

const primaryColor = Color(0xFF2E7D32); // Dark Green
const accentColor = Color(0xFF66BB6A); // Light Green
const greyText = Colors.grey;

Future<void> downloadFile(
  BuildContext context,
  String fileUrl,
  String fileName,
) async {
  final statuses =
      await [
        Permission.storage,
        Permission.photos,
        Permission.videos,
        Permission.audio,
      ].request();

  final permissionGranted = statuses.values.any((status) => status.isGranted);
  if (!permissionGranted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Storage permission not granted.")),
    );
    return;
  }

  showDialog(
    context: context,
    barrierDismissible: false,
    builder:
        (_) => AlertDialog(
          content: Row(
            children: const [
              CircularProgressIndicator(),
              SizedBox(width: 20),
              Expanded(child: Text("Downloading file...")),
            ],
          ),
        ),
  );

  try {
    final response = await http.get(Uri.parse(fileUrl));
    if (response.statusCode != 200) throw Exception("Download failed");
    final bytes = response.bodyBytes;

    Navigator.of(context, rootNavigator: true).pop();

    final savePath = await FilePicker.platform.saveFile(
      dialogTitle: 'Save $fileName',
      fileName: fileName,
      bytes: bytes, // ✅ This is the fix
    );

    if (savePath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No save location selected.")),
      );
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text("Saved to: $savePath")));
    print("✅ File saved to: $savePath");
  } catch (e) {
    Navigator.of(context, rootNavigator: true).pop();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text("Download failed: $e")));
    print("❌ Download error: $e");
  }
}

// download_utils.dart

String getMimeType(String fileName) {
  final ext = fileName.split('.').last.toLowerCase();
  switch (ext) {
    case 'pdf':
      return 'application/pdf';
    case 'docx':
      return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    case 'xlsx':
      return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    case 'jpg':
    case 'jpeg':
      return 'image/jpeg';
    case 'png':
      return 'image/png';
    case 'txt':
      return 'text/plain';
    case 'zip':
      return 'application/zip';
    default:
      return 'application/octet-stream';
  }
}

String extractFileName(String url) {
  if (url.isEmpty) return "No file attached";
  try {
    final decodedPath = Uri.decodeFull(Uri.parse(url).path);
    final parts = decodedPath.split('/');
    return parts.isNotEmpty ? parts.last.split('?').first : "Unnamed file";
  } catch (_) {
    return "Invalid file";
  }
}
