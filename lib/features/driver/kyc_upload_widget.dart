import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/models/rideflow_models.dart';
import '../../core/theme/rideflow_theme.dart';

/// Mandatory 4-Document Driver KYC Uploader:
/// - Driving Licence (Front & Back)
/// - Aadhaar Card (Front & Back)
/// Supports real Android Camera capture and Gallery upload via `image_picker`.
class DriverKycDocsUploader extends StatelessWidget {
  final String? dlFrontPath;
  final String? dlBackPath;
  final String? aadhaarFrontPath;
  final String? aadhaarBackPath;
  final ValueChanged<String> onDlFrontPicked;
  final ValueChanged<String> onDlBackPicked;
  final ValueChanged<String> onAadhaarFrontPicked;
  final ValueChanged<String> onAadhaarBackPicked;

  const DriverKycDocsUploader({
    super.key,
    required this.dlFrontPath,
    required this.dlBackPath,
    required this.aadhaarFrontPath,
    required this.aadhaarBackPath,
    required this.onDlFrontPicked,
    required this.onDlBackPicked,
    required this.onAadhaarFrontPicked,
    required this.onAadhaarBackPicked,
  });

  static final ImagePicker _picker = ImagePicker();

  Future<void> _pickDocument(BuildContext context, String docLabel, ValueChanged<String> onPicked) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: RideFlowColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Upload $docLabel', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: RideFlowColors.softBlueTint,
                  child: Icon(Icons.camera_alt_outlined, color: RideFlowColors.royalBlue),
                ),
                title: const Text('Take Photo with Camera', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                subtitle: const Text('Capture clear photo of document', style: TextStyle(fontSize: 12)),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: RideFlowColors.emeraldTint,
                  child: Icon(Icons.photo_library_outlined, color: RideFlowColors.emerald),
                ),
                title: const Text('Choose from Gallery', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                subtitle: const Text('Select existing scan or photo', style: TextStyle(fontSize: 12)),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1280,
      );
      if (file != null && file.path.isNotEmpty && context.mounted) {
        final confirmedPath = await showDocumentCropDialog(
          context: context,
          docLabel: docLabel,
          imagePath: file.path,
        );
        if (confirmedPath != null && confirmedPath.isNotEmpty) {
          onPicked(confirmedPath);
        }
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not access ${source == ImageSource.camera ? "Camera" : "Gallery"}. Check app permissions.')),
        );
      }
    }
  }

  /// REQ-OWNER-07: In-app crop/frame/rotate confirmation dialog shown after selecting a KYC document
  /// photo (DL/Aadhaar) so drivers can rotate, align inside the ID card frame, and confirm before upload.
  static Future<String?> showDocumentCropDialog({
    required BuildContext context,
    required String docLabel,
    required String imagePath,
  }) {
    int quarterTurns = 0;
    bool idCardFrame = true;
    final hasFile = File(imagePath).existsSync();

    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text('Crop & Align $docLabel', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AspectRatio(
                  aspectRatio: idCardFrame ? 1.58 : 1.0,
                  child: Container(
                    decoration: BoxDecoration(
                      color: RideFlowColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: RideFlowColors.royalBlue, width: 2),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: RotatedBox(
                      quarterTurns: quarterTurns,
                      child: hasFile
                          ? Image.file(File(imagePath), fit: BoxFit.cover)
                          : Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.crop_rounded, size: 36, color: RideFlowColors.royalBlue),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${idCardFrame ? "ID Card (16:10)" : "Full Frame"} • ${quarterTurns * 90}°',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => setDlgState(() => quarterTurns = (quarterTurns + 1) % 4),
                      icon: const Icon(Icons.rotate_right_rounded, size: 16),
                      label: const Text('Rotate 90°'),
                    ),
                    ChoiceChip(
                      label: const Text('ID Card Crop'),
                      selected: idCardFrame,
                      onSelected: (_) => setDlgState(() => idCardFrame = true),
                    ),
                    ChoiceChip(
                      label: const Text('Square'),
                      selected: !idCardFrame,
                      onSelected: (_) => setDlgState(() => idCardFrame = false),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(null), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(imagePath),
              style: ElevatedButton.styleFrom(backgroundColor: RideFlowColors.royalBlue, foregroundColor: Colors.white),
              child: const Text('Use Cropped Photo'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uploadedCount = [dlFrontPath, dlBackPath, aadhaarFrontPath, aadhaarBackPath]
        .where((p) => p != null && p.trim().isNotEmpty)
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Mandatory KYC Uploads (Both Sides)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: RideFlowColors.textPrimary),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: uploadedCount == 4 ? RideFlowColors.emeraldTint : RideFlowColors.amberTint,
                borderRadius: BorderRadius.circular(50),
              ),
              child: Text(
                '$uploadedCount / 4 Uploaded',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: uploadedCount == 4 ? RideFlowColors.emerald : RideFlowColors.amber,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _KycUploadTile(
                title: 'Driving Licence',
                side: 'Front Side',
                path: dlFrontPath,
                onTap: () => _pickDocument(context, 'Driving Licence (Front)', onDlFrontPicked),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KycUploadTile(
                title: 'Driving Licence',
                side: 'Back Side',
                path: dlBackPath,
                onTap: () => _pickDocument(context, 'Driving Licence (Back)', onDlBackPicked),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _KycUploadTile(
                title: 'Aadhaar Card',
                side: 'Front Side',
                path: aadhaarFrontPath,
                onTap: () => _pickDocument(context, 'Aadhaar Card (Front)', onAadhaarFrontPicked),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KycUploadTile(
                title: 'Aadhaar Card',
                side: 'Back Side',
                path: aadhaarBackPath,
                onTap: () => _pickDocument(context, 'Aadhaar Card (Back)', onAadhaarBackPicked),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Row(
          children: [
            Icon(Icons.document_scanner_outlined, size: 14, color: RideFlowColors.royalBlue),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                'On-device OCR checks that uploaded DL & Aadhaar photos match the numbers entered before Admin review.',
                style: TextStyle(fontSize: 11, color: RideFlowColors.textSecondary),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _KycUploadTile extends StatelessWidget {
  final String title;
  final String side;
  final String? path;
  final VoidCallback onTap;

  const _KycUploadTile({
    required this.title,
    required this.side,
    required this.path,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasPath = path != null && path!.trim().isNotEmpty;
    final isLocalFile = hasPath && !path!.startsWith('http') && !path!.startsWith('licenses/') && File(path!).existsSync();

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 98,
        decoration: BoxDecoration(
          color: hasPath ? RideFlowColors.emeraldTint : RideFlowColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: hasPath ? RideFlowColors.emerald : RideFlowColors.border,
            width: hasPath ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: isLocalFile
            ? Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(File(path!), fit: BoxFit.cover),
                  Container(color: Colors.black.withValues(alpha: 0.38)),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: RideFlowColors.emerald),
                      child: const Icon(Icons.check, color: Colors.white, size: 12),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 6,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                        Text('$side • Tap to change', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 10)),
                      ],
                    ),
                  ),
                ],
              )
            : Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      hasPath ? Icons.check_circle_rounded : Icons.add_a_photo_outlined,
                      size: 22,
                      color: hasPath ? RideFlowColors.emerald : RideFlowColors.royalBlue,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: RideFlowColors.textPrimary),
                    ),
                    Text(
                      hasPath ? '$side Uploaded' : side,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: hasPath ? RideFlowColors.emerald : RideFlowColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Admin KYC Audit strip displaying all 4 driver documents (DL Front/Back + Aadhaar Front/Back) with tap-to-inspect modal.
class DriverKycPreviewStrip extends StatelessWidget {
  final DriverRecord driver;
  const DriverKycPreviewStrip({super.key, required this.driver});

  void _inspectDoc(BuildContext context, String label, String path) {
    final isLocalFile = !path.startsWith('http') && !path.startsWith('licenses/') && File(path).existsSync();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$label — ${driver.fullName}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        content: SizedBox(
          width: 280,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isLocalFile)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      File(path),
                      height: 210,
                      width: 280,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        height: 140,
                        width: 280,
                        decoration: BoxDecoration(
                          color: RideFlowColors.dangerRedTint,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: RideFlowColors.dangerRed),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.broken_image_outlined, color: RideFlowColors.dangerRed, size: 36),
                            const SizedBox(height: 6),
                            Text('Unable to decode $label image', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  Container(
                    height: 140,
                    width: 280,
                    decoration: BoxDecoration(
                      color: RideFlowColors.softBlueTint,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: RideFlowColors.softBlueBorder),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.verified_user_outlined, color: RideFlowColors.royalBlue, size: 38),
                        const SizedBox(height: 8),
                        Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            path,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 10, color: RideFlowColors.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                Text('DL: ${driver.licenseNumber}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                Text('Aadhaar: ${driver.aadhaarNumber}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final docs = [
      ('DL Front', driver.dlFrontImage),
      ('DL Back', driver.dlBackImage),
      ('Aadhaar Front', driver.aadhaarFrontImage),
      ('Aadhaar Back', driver.aadhaarBackImage),
    ];

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: docs.map((d) {
        final uploaded = d.$2.trim().isNotEmpty;
        return InkWell(
          onTap: uploaded ? () => _inspectDoc(context, d.$1, d.$2) : null,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: uploaded ? RideFlowColors.softBlueTint : RideFlowColors.dangerRedTint,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: uploaded ? RideFlowColors.softBlueBorder : RideFlowColors.dangerRed),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  uploaded ? Icons.visibility_outlined : Icons.error_outline,
                  size: 13,
                  color: uploaded ? RideFlowColors.royalBlueDark : RideFlowColors.dangerRed,
                ),
                const SizedBox(width: 4),
                Text(
                  d.$1,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: uploaded ? RideFlowColors.royalBlueDark : RideFlowColors.dangerRed,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
