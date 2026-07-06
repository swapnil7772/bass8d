import 'dart:io';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// The spatial / surround mode applied on top of (optional) bass boost.
enum SpatialMode { none, threeD, eightD, sixteenD }

extension SpatialModeLabel on SpatialMode {
  String get label => switch (this) {
        SpatialMode.none => 'Off',
        SpatialMode.threeD => '3D',
        SpatialMode.eightD => '8D',
        SpatialMode.sixteenD => '16D',
      };
}

/// Result of a processing run.
class ProcessResult {
  final bool success;
  final String? outputPath;
  final String log;
  ProcessResult({required this.success, this.outputPath, this.log = ''});
}

/// Builds FFmpeg audio-filter chains and runs them to produce processed files.
///
/// The effects are all standard FFmpeg audio filters:
///  - Bass boost      -> `bass` (low-shelf gain)
///  - 3D widening     -> `extrastereo` + light room echo
///  - 8D auto-pan     -> slow `apulsator` + echo (the classic "8D" sweep)
///  - 16D auto-pan    -> faster `apulsator` + echo
class AudioEngine {
  /// Build the `-af` filter string from the chosen settings.
  /// Returns null if there is nothing to apply.
  static String? buildFilterChain({
    required bool bassBoost,
    required double bassGainDb, // 0..20 dB
    required SpatialMode mode,
  }) {
    final parts = <String>[];

    if (bassBoost && bassGainDb > 0) {
      // Low-shelf boost around 110 Hz.
      parts.add('bass=g=${bassGainDb.toStringAsFixed(1)}:f=110:w=0.5');
    }

    switch (mode) {
      case SpatialMode.none:
        break;
      case SpatialMode.threeD:
        // Wider stereo image + a short room reflection.
        parts.add('extrastereo=m=1.8');
        parts.add('aecho=0.8:0.88:55:0.35');
        break;
      case SpatialMode.eightD:
        // Slow left-right sweep (~one cycle every 12s) + spacious echo.
        parts.add('apulsator=hz=0.08');
        parts.add('aecho=0.8:0.9:900:0.30');
        break;
      case SpatialMode.sixteenD:
        // Faster, more aggressive sweep.
        parts.add('apulsator=hz=0.15');
        parts.add('aecho=0.85:0.9:650:0.35');
        break;
    }

    if (parts.isEmpty) return null;
    return parts.join(',');
  }

  /// A short human-readable name for the active preset, used in file names.
  static String presetTag({
    required bool bassBoost,
    required SpatialMode mode,
  }) {
    final tags = <String>[];
    if (bassBoost) tags.add('bass');
    if (mode != SpatialMode.none) tags.add(mode.label);
    return tags.isEmpty ? 'original' : tags.join('_');
  }

  /// Copy the picked file to a space-free temp path so FFmpeg never has to
  /// deal with awkward characters in the source URI/name.
  static Future<String> _stageInput(String sourcePath) async {
    final tmp = await getTemporaryDirectory();
    final ext = p.extension(sourcePath).isEmpty ? '.mp3' : p.extension(sourcePath);
    final staged = p.join(tmp.path, 'bass8d_input$ext');
    final f = File(staged);
    if (await f.exists()) await f.delete();
    await File(sourcePath).copy(staged);
    return staged;
  }

  /// Process [sourcePath] with the chosen effects.
  ///
  /// When [forExport] is true the file is written to the app's documents
  /// "Bass8D" folder with a descriptive name (for the user to keep/share).
  /// Otherwise it goes to the temp dir for instant preview playback.
  static Future<ProcessResult> process({
    required String sourcePath,
    required bool bassBoost,
    required double bassGainDb,
    required SpatialMode mode,
    bool forExport = false,
  }) async {
    final chain = buildFilterChain(
      bassBoost: bassBoost,
      bassGainDb: bassGainDb,
      mode: mode,
    );

    final input = await _stageInput(sourcePath);

    final Directory outDir;
    if (forExport) {
      final docs = await getApplicationDocumentsDirectory();
      outDir = Directory(p.join(docs.path, 'Bass8D'));
      if (!await outDir.exists()) await outDir.create(recursive: true);
    } else {
      outDir = await getTemporaryDirectory();
    }

    final base = p.basenameWithoutExtension(sourcePath);
    final tag = presetTag(bassBoost: bassBoost, mode: mode);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final outName = forExport ? '${base}_$tag.mp3' : 'preview_$stamp.mp3';
    final output = p.join(outDir.path, outName);

    final filterArg = chain == null ? '' : '-af "$chain"';

    // Re-encode to MP3 (libmp3lame), keep tags, overwrite if present.
    final command =
        '-i "$input" $filterArg -codec:a libmp3lame -q:a 2 -map_metadata 0 -id3v2_version 3 -y "$output"';

    final session = await FFmpegKit.execute(command);
    final rc = await session.getReturnCode();
    final logs = await session.getOutput() ?? '';

    if (ReturnCode.isSuccess(rc)) {
      return ProcessResult(success: true, outputPath: output, log: logs);
    }
    return ProcessResult(success: false, log: logs);
  }
}
