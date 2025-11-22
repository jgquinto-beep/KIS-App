import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:video_player/video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';

class SectionModules extends StatelessWidget {
  final String sectionId;
  final String subjectId;

  const SectionModules({
    super.key,
    required this.sectionId,
    required this.subjectId,
  });

  Stream<QuerySnapshot<Map<String, dynamic>>> _modulesStream() {
    return FirebaseFirestore.instance
        .collection("Sections")
        .doc(sectionId)
        .collection("subjects")
        .doc(subjectId)
        .collection("Modules")
        .orderBy("uploadDate", descending: true)
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    return teacher_custom_scaffold(
      title: "Learning Materials",
      bodyContent: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _modulesStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }

          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Icon(Icons.menu_book, size: 64, color: Colors.indigo),
                SizedBox(height: 12),
                Text(
                  "No modules uploaded yet.",
                  style: TextStyle(fontSize: 18, color: Colors.black54),
                ),
              ],
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              final data = docs[index].data();
              final title = data['title'] ?? '';
              final description = data['description'] ?? '';
              final fileUrl = data['fileUrl'] ?? '';

              final fileName =
                  data['fileUrl'] != null
                      ? Uri.decodeFull(
                        data['fileUrl'].toString().split('o/').last,
                      ).split('?').first.split('/').last
                      : "No file";

              final uploadDate = (data['uploadDate'] as Timestamp?)?.toDate();
              final formattedDate =
                  uploadDate != null
                      ? "Uploaded: ${uploadDate.toLocal().toString().split('.')[0]}"
                      : "Uploaded: Unknown";

              final allowedSections = List<String>.from(
                data['allowed_sections'] ?? [],
              );

              return Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.indigo.shade50, Colors.white],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.indigo.withOpacity(0.15),
                      blurRadius: 8,
                      offset: const Offset(2, 4),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.indigo,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(description, style: const TextStyle(fontSize: 15)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(_getFileIcon(fileUrl), color: Colors.indigo),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () {
                              if (fileUrl.isNotEmpty) {
                                downloadFile(context, fileUrl, fileName);
                              }
                            },
                            child: Text(
                              fileName,
                              style: const TextStyle(
                                color: Colors.blueGrey,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        formattedDate,
                        style: TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      if (allowedSections.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          children:
                              allowedSections
                                  .map(
                                    (s) => Chip(
                                      avatar: const Icon(
                                        Icons.class_,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                      label: Text(s),
                                      backgroundColor: Colors.indigo,
                                      labelStyle: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    ),
                                  )
                                  .toList(),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          CircleAvatar(
                            backgroundColor: Colors.blueAccent.withOpacity(0.1),
                            child: IconButton(
                              icon: const Icon(
                                Icons.visibility,
                                color: Colors.blueAccent,
                              ),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (_) => ModulePreviewScreen(
                                          fileUrl: fileUrl,
                                        ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          CircleAvatar(
                            backgroundColor: Colors.indigo.withOpacity(0.1),
                            child: IconButton(
                              icon: const Icon(
                                Icons.download,
                                color: Colors.indigo,
                              ),
                              onPressed: () {
                                if (fileUrl.isNotEmpty) {
                                  downloadFile(context, fileUrl, fileName);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  IconData _getFileIcon(String url) {
    final ext = Uri.parse(url).path.split('.').last.toLowerCase();
    if (['png', 'jpg', 'jpeg', 'gif', 'bmp', 'webp'].contains(ext)) {
      return Icons.image;
    } else if (ext == 'pdf') {
      return Icons.picture_as_pdf;
    } else if (['mp4', 'mov', 'avi', 'webm'].contains(ext)) {
      return Icons.videocam;
    } else if ([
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
    ].contains(ext)) {
      return Icons.insert_drive_file;
    }
    return Icons.help_outline;
  }
}

class ModulePreviewScreen extends StatelessWidget {
  final String fileUrl;
  const ModulePreviewScreen({super.key, required this.fileUrl});

  /// Detect file type from URL
  String _getFileExtension(String url) {
    final path = Uri.parse(url).path.toLowerCase();
    return path.split('.').last.split('?').first; // cleans ?alt=media
  }

  @override
  Widget build(BuildContext context) {
    final ext = _getFileExtension(fileUrl);

    if (_isImage(ext)) {
      return _imagePreview();
    } else if (_isPdf(ext)) {
      return _pdfPreview();
    } else if (_isVideo(ext)) {
      return _videoPreview();
    } else if (_isOfficeDoc(ext)) {
      return _officeDocPreview();
    } else {
      return _unsupportedPreview();
    }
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

  Widget _imagePreview() {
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

  Widget _pdfPreview() {
    return Scaffold(
      appBar: AppBar(title: const Text("PDF Preview")),
      body: SfPdfViewer.network(fileUrl),
    );
  }

  Widget _videoPreview() {
    return Scaffold(
      appBar: AppBar(title: const Text("Video Preview")),
      body: VideoPreview(fileUrl: fileUrl),
    );
  }

  Widget _officeDocPreview() {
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

  Widget _unsupportedPreview() {
    return Scaffold(
      appBar: AppBar(title: const Text("Unsupported")),
      body: const Center(
        child: Text(
          "This file type is not supported for preview.",
          style: TextStyle(fontSize: 16, color: Colors.red),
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
