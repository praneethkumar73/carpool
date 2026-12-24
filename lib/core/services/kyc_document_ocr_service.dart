import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../../utils/validators.dart';

/// Result of pre-admin OCR verification on a driver's Driving Licence or Aadhaar photo.
class KycOcrCheckResult {
  final bool isValid;
  final bool ocrExecuted;
  final String message;
  final String extractedSnippet;

  const KycOcrCheckResult({
    required this.isValid,
    required this.ocrExecuted,
    required this.message,
    this.extractedSnippet = '',
  });
}

/// On-device OCR verification service for Indian Driving Licence & Aadhaar Card KYC photos.
///
/// Runs locally via Google ML Kit Text Recognition before submitting a driver to the Admin queue:
/// - Rejects non-document photos (e.g., keyboards, walls, random objects with no matching document text).
/// - Verifies that the entered Driving Licence number actually appears on the uploaded DL photo(s).
/// - Verifies that the entered 12-digit Aadhaar number (or masked last 4 digits + UIDAI/Aadhaar markers)
///   actually appears on the uploaded Aadhaar photo(s).
/// - Accepts an injectable [textExtractor] for deterministic unit testing.
class KycDocumentOcrService {
  final Future<String> Function(String imagePath)? _customExtractor;

  const KycDocumentOcrService({
    Future<String> Function(String imagePath)? textExtractor,
  }) : _customExtractor = textExtractor;

  /// Normalizes text for OCR-tolerant alphanumeric comparison (`O->0`, `I/L->1`, strips punctuation/spaces).
  static String ocrLooseAlnum(String raw) {
    return raw
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '')
        .replaceAll('O', '0')
        .replaceAll('Q', '0')
        .replaceAll('I', '1')
        .replaceAll('L', '1');
  }

  /// Extracts digits only (mapping common OCR digit lookalikes `O->0`, `I/L->1`, `S->5`, `B->8`).
  static String ocrLooseDigits(String raw) {
    return raw
        .toUpperCase()
        .replaceAll('O', '0')
        .replaceAll('I', '1')
        .replaceAll('L', '1')
        .replaceAll('S', '5')
        .replaceAll('B', '8')
        .replaceAll(RegExp(r'[^0-9]'), '');
  }

  /// Checks whether the uploaded photo path points to a real local image file on device.
  static bool isLocalFilePath(String? path) {
    if (path == null) return false;
    final trimmed = path.trim();
    if (trimmed.isEmpty || trimmed.startsWith('http') || trimmed.startsWith('licenses/')) {
      return false;
    }
    return File(trimmed).existsSync();
  }

  /// Runs on-device ML Kit OCR (or injected test extractor) on a single image path.
  /// Returns `null` if OCR is unavailable on the current platform (e.g., desktop/headless unit tests without custom extractor).
  Future<String?> extractTextFromImage(String imagePath) async {
    if (_customExtractor != null) {
      return _customExtractor(imagePath);
    }
    if (!isLocalFilePath(imagePath)) return null;

    TextRecognizer? recognizer;
    try {
      recognizer = TextRecognizer(script: TextRecognitionScript.latin);
      final inputImage = InputImage.fromFilePath(imagePath);
      final recognized = await recognizer.processImage(inputImage);
      return recognized.text;
    } on MissingPluginException {
      debugPrint('[KYC-OCR] TextRecognizer plugin unavailable on this platform.');
      return null;
    } on PlatformException catch (e) {
      debugPrint('[KYC-OCR] PlatformException during OCR: ${e.message}');
      return null;
    } catch (e) {
      debugPrint('[KYC-OCR] Unexpected OCR error: $e');
      return null;
    } finally {
      try {
        await recognizer?.close();
      } catch (_) {}
    }
  }

  /// Verifies that the entered Indian Driving Licence number matches text read from DL Front/Back photo(s).
  Future<KycOcrCheckResult> verifyDrivingLicensePhotos({
    required String enteredLicenseNumber,
    required String dlFrontPath,
    String? dlBackPath,
  }) async {
    final formatErr = Validators.validateIndianDrivingLicense(enteredLicenseNumber);
    if (formatErr != null) {
      return KycOcrCheckResult(isValid: false, ocrExecuted: false, message: formatErr);
    }

    final shouldRunOcr = _customExtractor != null || isLocalFilePath(dlFrontPath) || isLocalFilePath(dlBackPath);
    if (!shouldRunOcr) {
      return const KycOcrCheckResult(
        isValid: true,
        ocrExecuted: false,
        message: 'Driving Licence format verified.',
      );
    }

    final frontText = (await extractTextFromImage(dlFrontPath)) ?? '';
    final backText = (dlBackPath != null && dlBackPath.trim().isNotEmpty && (_customExtractor != null || isLocalFilePath(dlBackPath)))
        ? ((await extractTextFromImage(dlBackPath)) ?? '')
        : '';
    final combined = '$frontText\n$backText'.trim();

    if (combined.length < 6) {
      return const KycOcrCheckResult(
        isValid: false,
        ocrExecuted: true,
        message: 'Could not read any Driving Licence text from the uploaded photo. Please capture a clear photo of your actual Driving Licence (not a random object).',
      );
    }

    final expectedStrict = Validators.normalizeDrivingLicense(enteredLicenseNumber);
    final expectedLoose = ocrLooseAlnum(enteredLicenseNumber);
    final combinedStrict = combined.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final combinedLoose = ocrLooseAlnum(combined);

    final matchesNumber = combinedStrict.contains(expectedStrict) || combinedLoose.contains(expectedLoose);
    if (!matchesNumber) {
      return KycOcrCheckResult(
        isValid: false,
        ocrExecuted: true,
        message:
            'Driving Licence number ($enteredLicenseNumber) was NOT found in the uploaded DL photo. Please verify the number or re-capture a clear photo of your Driving Licence.',
        extractedSnippet: combined.substring(0, combined.length.clamp(0, 120)),
      );
    }

    return KycOcrCheckResult(
      isValid: true,
      ocrExecuted: true,
      message: 'Driving Licence number matched on uploaded photo.',
      extractedSnippet: combined.substring(0, combined.length.clamp(0, 120)),
    );
  }

  /// Verifies that the entered 12-digit Aadhaar number matches text read from Aadhaar Front/Back photo(s).
  Future<KycOcrCheckResult> verifyAadhaarPhotos({
    required String enteredAadhaarNumber,
    required String aadhaarFrontPath,
    String? aadhaarBackPath,
  }) async {
    final formatErr = Validators.validateIndianAadhaar(enteredAadhaarNumber);
    if (formatErr != null) {
      return KycOcrCheckResult(isValid: false, ocrExecuted: false, message: formatErr);
    }

    final shouldRunOcr = _customExtractor != null || isLocalFilePath(aadhaarFrontPath) || isLocalFilePath(aadhaarBackPath);
    if (!shouldRunOcr) {
      return const KycOcrCheckResult(
        isValid: true,
        ocrExecuted: false,
        message: 'Aadhaar format verified.',
      );
    }

    final frontText = (await extractTextFromImage(aadhaarFrontPath)) ?? '';
    final backText = (aadhaarBackPath != null &&
            aadhaarBackPath.trim().isNotEmpty &&
            (_customExtractor != null || isLocalFilePath(aadhaarBackPath)))
        ? ((await extractTextFromImage(aadhaarBackPath)) ?? '')
        : '';
    final combined = '$frontText\n$backText'.trim();

    if (combined.length < 6) {
      return const KycOcrCheckResult(
        isValid: false,
        ocrExecuted: true,
        message: 'Could not read any Aadhaar Card text from the uploaded photo. Please capture a clear photo of your actual Aadhaar Card.',
      );
    }

    final expectedDigits = Validators.normalizeAadhaar(enteredAadhaarNumber);
    final combinedStrictDigits = combined.replaceAll(RegExp(r'[^0-9]'), '');
    final combinedLooseDigits = ocrLooseDigits(combined);

    final fullMatch = combinedStrictDigits.contains(expectedDigits) || combinedLooseDigits.contains(expectedDigits);

    // Also allow Masked Aadhaar cards (e.g. "XXXX XXXX 7712") ONLY when official UIDAI/Aadhaar keywords are present
    final upper = combined.toUpperCase();
    final hasAadhaarKeywords = upper.contains('AADHAAR') ||
        upper.contains('UIDAI') ||
        upper.contains('UNIQUE IDENTIFICATION') ||
        upper.contains('GOVERNMENT OF INDIA') ||
        upper.contains('GOVT OF INDIA');
    final last4 = expectedDigits.substring(8);
    final maskedMatch = hasAadhaarKeywords &&
        RegExp('(X{4}|\\*{4})\\s*(X{4}|\\*{4})\\s*$last4').hasMatch(upper);

    if (!fullMatch && !maskedMatch) {
      return KycOcrCheckResult(
        isValid: false,
        ocrExecuted: true,
        message:
            'Aadhaar number ($enteredAadhaarNumber) was NOT found in the uploaded Aadhaar photo. Please check the 12-digit number or re-capture a clear photo of your Aadhaar Card.',
        extractedSnippet: combined.substring(0, combined.length.clamp(0, 120)),
      );
    }

    return KycOcrCheckResult(
      isValid: true,
      ocrExecuted: true,
      message: 'Aadhaar number matched on uploaded photo.',
      extractedSnippet: combined.substring(0, combined.length.clamp(0, 120)),
    );
  }
}
