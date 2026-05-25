import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:collection/collection.dart'; // For firstWhereOrNull

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/theme_constants.dart';
import '../../../core/extensions/string_extensions.dart';
import '../../../core/extensions/file_size_extensions.dart';
import '../../../domain/entities/download.dart';
import '../../providers/download_provider.dart';
import '../../../src/rust/api/download_api.dart';

class AddDownloadDialog extends ConsumerStatefulWidget {
  const AddDownloadDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (context) => const AddDownloadDialog(),
    );
  }

  @override
  ConsumerState<AddDownloadDialog> createState() => _AddDownloadDialogState();
}

class _AddDownloadDialogState extends ConsumerState<AddDownloadDialog> {
  final _formKey = GlobalKey<FormState>();
  final _urlController = TextEditingController();
  final _filenameController = TextEditingController();
  final _savePathController = TextEditingController();
  final _checksumController = TextEditingController();
  
  int _connections = AppConstants.defaultConnections;
  DownloadType _downloadType = DownloadType.http;
  bool _isSniffing = false;
  String? _urlError;
  UrlMetadataBridge? _sniffedMetadata;
  List<VideoFormatBridge> _videoFormats = [];
  VideoFormatBridge? _selectedFormat;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _savePathController.text = 'C:\\Users\\albah\\Downloads'; // Default folder path
    _urlController.addListener(_onUrlChanged);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _urlController.removeListener(_onUrlChanged);
    _urlController.dispose();
    _filenameController.dispose();
    _savePathController.dispose();
    _checksumController.dispose();
    super.dispose();
  }

  void _onUrlChanged() {
    final url = _urlController.text.trim();
    if (url.isEmpty) {
      setState(() {
        _urlError = null;
        _filenameController.clear();
        _sniffedMetadata = null;
        _videoFormats = [];
        _selectedFormat = null;
      });
      return;
    }

    if (!url.isValidUrl) {
      setState(() {
        _urlError = 'Invalid URL format';
      });
      return;
    }

    setState(() {
      _urlError = null;
    });

    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 800), () {
      _sniffUrlMetadata(url);
    });
  }

  Future<void> _sniffUrlMetadata(String url) async {
    if (!mounted) return;
    setState(() {
      _isSniffing = true;
      _sniffedMetadata = null;
      _videoFormats = [];
      _selectedFormat = null;
    });

    try {
      final metadata = await extractUrlMetadata(url: url);
      if (!mounted) return;

      setState(() {
        _isSniffing = false;
        _sniffedMetadata = metadata;
        _filenameController.text = metadata.filename;
        
        if (metadata.isVideo) {
          _downloadType = DownloadType.video;
          _videoFormats = metadata.videoFormats;
          if (_videoFormats.isNotEmpty) {
            // Find a high-quality format (standard pre-muxed or useful resolution format by default)
            _selectedFormat = _videoFormats.firstWhereOrNull(
              (f) => f.resolution?.contains('1080p') == true || 
                     f.resolution?.contains('720p') == true || 
                     f.resolution?.contains('480p') == true,
            ) ?? _videoFormats.first;
            
            // Adjust filename extension based on format ext
            final title = metadata.title ?? 'video';
            final cleanTitle = title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
            _filenameController.text = '$cleanTitle.${_selectedFormat!.ext}';
          }
        } else {
          _downloadType = DownloadType.http;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSniffing = false;
        // Fallback to url filename on error
        _filenameController.text = url.fileNameFromUrl;
      });
      print('Sniffing error: $e');
    }
  }

  Future<void> _browseFolder() async {
    final selectedDirectory = await FilePicker.platform.getDirectoryPath();
    if (selectedDirectory != null) {
      setState(() {
        _savePathController.text = selectedDirectory;
      });
    }
  }

  Future<void> _submit(bool startImmediately) async {
    if (!_formKey.currentState!.validate() || _urlError != null) return;

    var url = _urlController.text.trim();
    var filename = _filenameController.text.trim();
    final savePath = _savePathController.text.trim();
    final checksum = _checksumController.text.trim().isEmpty ? null : _checksumController.text.trim();

    final metadataMap = <String, dynamic>{};

    // If a video format is selected, save the metadata
    if (_downloadType == DownloadType.video && _selectedFormat != null) {
      metadataMap['type'] = 'video';
      metadataMap['format_id'] = _selectedFormat!.formatId;
      metadataMap['resolution'] = _selectedFormat!.resolution;
      metadataMap['title'] = _sniffedMetadata?.title;
      metadataMap['thumbnail'] = _sniffedMetadata?.thumbnail;
    }

    // Auto-rename if downloading the same video webpage/URL but with a different resolution/format
    final downloads = ref.read(downloadsProvider).downloads;
    final existingMatch = downloads.firstWhereOrNull((d) {
      return d.url == url || (d.filename == filename && d.savePath == savePath);
    });

    if (existingMatch != null) {
      bool isSameFormat = true;
      if (existingMatch.type == DownloadType.video && _downloadType == DownloadType.video) {
        final existingFormatId = existingMatch.metadata['format_id'] as String?;
        final newFormatId = _selectedFormat?.formatId;
        isSameFormat = (existingFormatId == newFormatId);
      }

      if (!isSameFormat) {
        // Different format/quality! Automatically generate a completely unique filename for this quality
        filename = _getUniqueFilename(filename, savePath, _selectedFormat?.resolution);
      }
    }

    // Check if download already exists on disk
    final canProceed = await _checkExistingDownload(url, filename, savePath, metadataMap);
    if (!canProceed) return;

    // Create Download Entity
    final newDownload = Download(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      url: url,
      filename: filename,
      savePath: savePath,
      status: startImmediately ? DownloadStatus.downloading : DownloadStatus.queued,
      type: _downloadType,
      connections: _connections,
      checksumSha256: checksum,
      createdAt: DateTime.now(),
      metadata: metadataMap,
    );

    // Add download via Riverpod notifier
    ref.read(downloadsProvider.notifier).addDownload(newDownload, startImmediately: startImmediately);

    Navigator.of(context).pop();
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          startImmediately 
            ? 'Starting download: $filename' 
            : 'Added $filename to queue'
        ),
        backgroundColor: ThemeConstants.primaryBlue,
      ),
    );
  }

  Future<bool> _checkExistingDownload(String url, String filename, String savePath, Map<String, dynamic> metadataMap) async {
    final downloads = ref.read(downloadsProvider).downloads;
    
    // Find matching download in DB (by URL or by exact save path + filename)
    final existing = downloads.firstWhereOrNull((d) {
      return d.url == url || (d.filename == filename && d.savePath == savePath);
    });

    if (existing == null) {
      return true; // No existing download in DB, proceed
    }

    // Check if the file actually exists on disk
    final file = File(p.join(existing.savePath, existing.filename));
    final fileExists = file.existsSync();

    if (!fileExists) {
      // If the file is not on disk (e.g. user deleted it), clean up the old DB entry to avoid clutter and proceed
      await ref.read(downloadsProvider.notifier).deleteDownloadItem(existing.id);
      return true;
    }

    // Check if the format is the same
    bool isSameFormat = true;
    if (existing.type == DownloadType.video && _downloadType == DownloadType.video) {
      final existingFormatId = existing.metadata['format_id'] as String?;
      final newFormatId = _selectedFormat?.formatId;
      isSameFormat = (existingFormatId == newFormatId);
    }

    if (!isSameFormat) {
      // If it's a different resolution/format, we can proceed directly!
      return true;
    }

    // Check if the download is uncompleted/interrupted
    if (existing.status != DownloadStatus.completed) {
      if (!mounted) return false;
      final choice = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return AlertDialog(
            backgroundColor: isDark ? ThemeConstants.darkSurfaceElevated : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
            ),
            title: Row(
              children: [
                const Icon(Icons.info_outline_rounded, color: ThemeConstants.primaryBlue),
                const SizedBox(width: 10),
                Text(
                  'Uncompleted Download',
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black87,
                    fontFamily: ThemeConstants.fontFamily,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            content: Text(
              'An incomplete download for "$filename" was found.\n'
              'Already downloaded: ${existing.downloadedSize.toFileSize} of ${existing.totalSize > 0 ? existing.totalSize.toFileSize : "unknown size"}.\n\n'
              'Do you want to resume downloading or start a new download from scratch?',
              style: TextStyle(
                color: isDark ? Colors.grey[300] : Colors.grey[700],
                fontFamily: ThemeConstants.fontFamily,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop('cancel'),
                child: Text(
                  'Cancel',
                  style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[600]),
                ),
              ),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop('restart'),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: ThemeConstants.dangerRed.withOpacity(0.5)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text('Re-download', style: TextStyle(color: ThemeConstants.dangerRed)),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop('resume'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: ThemeConstants.primaryBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text('Resume'),
              ),
            ],
          );
        },
      );

      if (choice == 'resume') {
        // Resume the existing download
        await ref.read(downloadsProvider.notifier).resumeDownloadItem(existing.id);
        if (mounted) {
          Navigator.of(context).pop(); // Close the Add Dialog
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Resuming download: $filename'),
              backgroundColor: ThemeConstants.primaryBlue,
            ),
          );
        }
        return false; // Do not proceed to create a new download
      } else if (choice == 'restart') {
        // Clean up old DB entry and partial file, then return true to start fresh
        await ref.read(downloadsProvider.notifier).deleteDownloadItem(existing.id);
        try {
          if (file.existsSync()) {
            file.deleteSync();
          }
        } catch (_) {}
        return true;
      }
      
      return false; // Cancelled
    }

    // Both exist on disk and have the same format! Show confirmation dialog.
    if (!mounted) return false;
    final choice = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark ? ThemeConstants.darkSurfaceElevated : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
          ),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: ThemeConstants.accentAmber),
              const SizedBox(width: 10),
              Text(
                'File Already Exists',
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black87,
                  fontFamily: ThemeConstants.fontFamily,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: Text(
            'The file "$filename" has already been downloaded at this location.\n\nDo you want to download it again and overwrite the existing file?',
            style: TextStyle(
              color: isDark ? Colors.grey[300] : Colors.grey[700],
              fontFamily: ThemeConstants.fontFamily,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                'Cancel',
                style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[600]),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: ThemeConstants.primaryBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('Download Again'),
            ),
          ],
        );
      },
    );

    if (choice == true) {
      // User requested to download again. Clean up old DB entry and delete existing file to start fresh.
      await ref.read(downloadsProvider.notifier).deleteDownloadItem(existing.id);
      try {
        if (file.existsSync()) {
          file.deleteSync();
        }
      } catch (e) {
        print('Error deleting existing file: $e');
      }
      return true;
    }

    return false; // User cancelled
  }

  String _getUniqueFilename(String filename, String savePath, String? resolution) {
    final file = File(p.join(savePath, filename));
    if (!file.existsSync()) {
      return filename;
    }

    // File exists! Generate a unique filename
    final dotIndex = filename.lastIndexOf('.');
    final name = dotIndex != -1 ? filename.substring(0, dotIndex) : filename;
    final ext = dotIndex != -1 ? filename.substring(dotIndex) : '';

    // 1. Try appending resolution if available
    if (resolution != null && resolution.isNotEmpty) {
      final cleanRes = resolution.replaceAll(RegExp(r'[\\/:*?"<>| ]'), '_');
      final resName = '${name}_$cleanRes$ext';
      final resFile = File(p.join(savePath, resName));
      if (!resFile.existsSync()) {
        return resName;
      }
    }

    // 2. Try appending (1), (2), etc.
    int counter = 1;
    while (true) {
      final resPart = (resolution != null && resolution.isNotEmpty) 
          ? '_${resolution.replaceAll(RegExp(r'[\\/:*?"<>| ]'), '_')}' 
          : '';
      final newName = '$name$resPart ($counter)$ext';
      final newFile = File(p.join(savePath, newName));
      if (!newFile.existsSync()) {
        return newName;
      }
      counter++;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      backgroundColor: isDark ? ThemeConstants.darkSurfaceElevated : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
        side: BorderSide(
          color: isDark ? ThemeConstants.darkBorder : ThemeConstants.lightBorder,
          width: 1,
        ),
      ),
      child: Container(
        width: 600,
        padding: const EdgeInsets.all(ThemeConstants.spacingBase),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  ShaderMask(
                    shaderCallback: (bounds) => ThemeConstants.primaryGradient.createShader(bounds),
                    child: const Icon(
                      Icons.add_circle_outline,
                      size: 28,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: ThemeConstants.spacingSm),
                  Text(
                    'Add New Download',
                    style: TextStyle(
                      fontFamily: ThemeConstants.fontFamily,
                      fontSize: ThemeConstants.fontSize2xl,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: 24),

              // URL Field
              Text(
                'Source URL or Magnet Link',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: ThemeConstants.fontSizeSm,
                  color: isDark ? Colors.grey[400] : Colors.grey[700],
                ),
              ),
              const SizedBox(height: ThemeConstants.spacingXs),
              TextFormField(
                controller: _urlController,
                style: const TextStyle(fontSize: ThemeConstants.fontSizeBase),
                decoration: InputDecoration(
                  hintText: 'Paste HTTP, HTTPS, FTP or magnet link here...',
                  errorText: _urlError,
                  prefixIcon: const Icon(Icons.link, size: 20),
                  filled: true,
                  fillColor: isDark ? ThemeConstants.darkSurface : Colors.grey[100],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'URL is required';
                  return null;
                },
              ),
              if (_isSniffing) ...[
                const SizedBox(height: ThemeConstants.spacingSm),
                Row(
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(ThemeConstants.primaryBlue),
                      ),
                    ),
                    const SizedBox(width: ThemeConstants.spacingSm),
                    Text(
                      'Sniffing link and extracting metadata...',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ],
              if (_sniffedMetadata != null && _sniffedMetadata!.isVideo) ...[
                const SizedBox(height: ThemeConstants.spacingSm),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: ThemeConstants.primaryBlue.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: ThemeConstants.primaryBlue.withOpacity(0.15)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: ThemeConstants.primaryBlue.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(Icons.video_collection_rounded, color: ThemeConstants.primaryBlue, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _sniffedMetadata!.title ?? 'Video Stream',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'YouTube / Video Platform detected',
                              style: TextStyle(
                                fontSize: 10,
                                color: isDark ? Colors.grey[400] : Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: ThemeConstants.spacingBase),

              // Row: Filename and Connections
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Filename
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Save As',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: ThemeConstants.fontSizeSm,
                            color: isDark ? Colors.grey[400] : Colors.grey[700],
                          ),
                        ),
                        const SizedBox(height: ThemeConstants.spacingXs),
                        TextFormField(
                          controller: _filenameController,
                          style: const TextStyle(fontSize: ThemeConstants.fontSizeBase),
                          decoration: InputDecoration(
                            hintText: 'filename.ext',
                            filled: true,
                            fillColor: isDark ? ThemeConstants.darkSurface : Colors.grey[100],
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) return 'Filename is required';
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: ThemeConstants.spacingBase),

                  // Connections Dropdown
                  Expanded(
                    flex: 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Threads',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: ThemeConstants.fontSizeSm,
                            color: isDark ? Colors.grey[400] : Colors.grey[700],
                          ),
                        ),
                        const SizedBox(height: ThemeConstants.spacingXs),
                        DropdownButtonFormField<int>(
                          value: _connections,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: isDark ? ThemeConstants.darkSurface : Colors.grey[100],
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                          dropdownColor: isDark ? ThemeConstants.darkSurfaceElevated : Colors.white,
                          items: [1, 2, 4, 8, 16, 32].map((threads) {
                            return DropdownMenuItem<int>(
                              value: threads,
                              child: Text('$threads'),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _connections = val;
                              });
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ThemeConstants.spacingBase),

              // Video Formats Dropdown (Conditional)
              if (_videoFormats.isNotEmpty && _downloadType == DownloadType.video) ...[
                Text(
                  'Select Video Quality / Format',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: ThemeConstants.fontSizeSm,
                    color: isDark ? Colors.grey[400] : Colors.grey[700],
                  ),
                ),
                const SizedBox(height: ThemeConstants.spacingXs),
                DropdownButtonFormField<VideoFormatBridge>(
                  value: _selectedFormat,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.video_library_rounded, size: 20),
                    filled: true,
                    fillColor: isDark ? ThemeConstants.darkSurface : Colors.grey[100],
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  dropdownColor: isDark ? ThemeConstants.darkSurfaceElevated : Colors.white,
                  isExpanded: true,
                  items: _videoFormats.map((format) {
                    final sizeStr = format.filesize != null 
                        ? ' (${format.filesize!.toInt().toFileSize})' 
                        : '';
                    final resStr = format.resolution ?? format.formatNote ?? 'Unknown';
                    return DropdownMenuItem<VideoFormatBridge>(
                      value: format,
                      child: Text(
                        '$resStr - ${format.ext.toUpperCase()}$sizeStr',
                        style: const TextStyle(fontSize: 13),
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedFormat = val;
                        // Update extension in filename controller
                        final currentName = _filenameController.text.trim();
                        if (currentName.isNotEmpty) {
                          final lastDot = currentName.lastIndexOf('.');
                          if (lastDot != -1) {
                            _filenameController.text = '${currentName.substring(0, lastDot)}.${val.ext}';
                          } else {
                            _filenameController.text = '$currentName.${val.ext}';
                          }
                        }
                      });
                    }
                  },
                ),
                const SizedBox(height: ThemeConstants.spacingBase),
              ],

              // Save Folder Selection
              Text(
                'Save Folder',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: ThemeConstants.fontSizeSm,
                  color: isDark ? Colors.grey[400] : Colors.grey[700],
                ),
              ),
              const SizedBox(height: ThemeConstants.spacingXs),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _savePathController,
                      style: const TextStyle(fontSize: ThemeConstants.fontSizeBase),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: isDark ? ThemeConstants.darkSurface : Colors.grey[100],
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'Save folder is required';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: ThemeConstants.spacingSm),
                  ElevatedButton.icon(
                    onPressed: _browseFolder,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark ? ThemeConstants.darkCard : Colors.grey[200],
                      foregroundColor: isDark ? Colors.white : Colors.black87,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: const Icon(Icons.folder_open, size: 20),
                    label: const Text('Browse'),
                  ),
                ],
              ),
              const SizedBox(height: ThemeConstants.spacingBase),

              // Checksum field
              Text(
                'SHA-256 Checksum (Optional verification)',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: ThemeConstants.fontSizeSm,
                  color: isDark ? Colors.grey[400] : Colors.grey[700],
                ),
              ),
              const SizedBox(height: ThemeConstants.spacingXs),
              TextFormField(
                controller: _checksumController,
                style: const TextStyle(fontSize: ThemeConstants.fontSizeBase),
                decoration: InputDecoration(
                  hintText: 'Enter expected SHA-256 hex string...',
                  prefixIcon: const Icon(Icons.verified_user_outlined, size: 20),
                  filled: true,
                  fillColor: isDark ? ThemeConstants.darkSurface : Colors.grey[100],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
              ),
              const SizedBox(height: ThemeConstants.spacingLg),

              // Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    ),
                    child: Text(
                      'Cancel',
                      style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[600]),
                    ),
                  ),
                  const SizedBox(width: ThemeConstants.spacingSm),
                  OutlinedButton(
                    onPressed: () => _submit(false),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: ThemeConstants.primaryBlue.withOpacity(0.5)),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Add to Queue', style: TextStyle(color: ThemeConstants.primaryBlue)),
                  ),
                  const SizedBox(width: ThemeConstants.spacingSm),
                  ElevatedButton(
                    onPressed: () => _submit(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ThemeConstants.primaryBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      elevation: 0,
                    ),
                    child: const Text('Download Now'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
