import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';

import 'audio_engine.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _player = AudioPlayer();

  String? _sourcePath; // original picked file
  String? _sourceName;

  bool _bassBoost = true;
  double _bassGain = 10; // dB
  SpatialMode _mode = SpatialMode.eightD;

  bool _busy = false;
  String _status = 'Pick a song to start';

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<bool> _ensurePermission() async {
    // Android 13+ uses READ_MEDIA_AUDIO; older uses storage. iOS handled by picker.
    final audio = await Permission.audio.request();
    if (audio.isGranted) return true;
    final storage = await Permission.storage.request();
    return storage.isGranted;
  }

  Future<void> _pickFile() async {
    if (!await _ensurePermission()) {
      setState(() => _status = 'Permission denied. Enable media access in Settings.');
      return;
    }
    final result = await FilePicker.platform.pickFiles(type: FileType.audio);
    if (result == null || result.files.single.path == null) return;
    await _player.stop();
    setState(() {
      _sourcePath = result.files.single.path;
      _sourceName = result.files.single.name;
      _status = 'Loaded: $_sourceName';
    });
  }

  Future<void> _applyAndPlay() async {
    final src = _sourcePath;
    if (src == null) return;
    setState(() {
      _busy = true;
      _status = 'Applying effects…';
    });
    await _player.stop();

    final res = await AudioEngine.process(
      sourcePath: src,
      bassBoost: _bassBoost,
      bassGainDb: _bassGain,
      mode: _mode,
      forExport: false,
    );

    if (res.success && res.outputPath != null) {
      try {
        await _player.setFilePath(res.outputPath!);
        await _player.play();
        setState(() => _status = 'Playing preview');
      } catch (e) {
        setState(() => _status = 'Playback error: $e');
      }
    } else {
      setState(() => _status = 'Processing failed. See logs.');
    }
    setState(() => _busy = false);
  }

  Future<void> _export() async {
    final src = _sourcePath;
    if (src == null) return;
    setState(() {
      _busy = true;
      _status = 'Exporting…';
    });

    final res = await AudioEngine.process(
      sourcePath: src,
      bassBoost: _bassBoost,
      bassGainDb: _bassGain,
      mode: _mode,
      forExport: true,
    );

    setState(() {
      _busy = false;
      _status = res.success
          ? 'Saved: ${p.basename(res.outputPath!)}'
          : 'Export failed. See logs.';
    });

    if (mounted && res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved to app folder:\n${res.outputPath}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final canProcess = _sourcePath != null && !_busy;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.graphic_eq, color: accent, size: 30),
                  const SizedBox(width: 10),
                  const Text('BASS · 8D',
                      style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.5)),
                ],
              ),
              const SizedBox(height: 4),
              Text('Convert songs to bass boosted & surround audio',
                  style: TextStyle(color: Colors.white.withOpacity(0.55))),
              const SizedBox(height: 24),

              _fileCard(accent),
              const SizedBox(height: 18),

              _sectionTitle('Bass boost'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeColor: accent,
                value: _bassBoost,
                onChanged: (v) => setState(() => _bassBoost = v),
                title: Text(_bassBoost ? 'On · +${_bassGain.round()} dB' : 'Off'),
              ),
              if (_bassBoost)
                Slider(
                  min: 0,
                  max: 20,
                  divisions: 20,
                  value: _bassGain,
                  label: '${_bassGain.round()} dB',
                  onChanged: (v) => setState(() => _bassGain = v),
                ),

              const SizedBox(height: 8),
              _sectionTitle('Surround mode'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                children: SpatialMode.values.map((m) {
                  final sel = _mode == m;
                  return ChoiceChip(
                    label: Text(m.label),
                    selected: sel,
                    onSelected: (_) => setState(() => _mode = m),
                    selectedColor: accent,
                    labelStyle: TextStyle(
                        color: sel ? Colors.black : Colors.white,
                        fontWeight: FontWeight.w600),
                    backgroundColor: const Color(0xFF1F1F2B),
                  );
                }).toList(),
              ),

              const SizedBox(height: 26),
              _player_controls(accent),

              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: canProcess ? _applyAndPlay : null,
                      style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 16)),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Apply & Play'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: canProcess ? _export : null,
                      style: OutlinedButton.styleFrom(
                          foregroundColor: accent,
                          side: BorderSide(color: accent),
                          padding: const EdgeInsets.symmetric(vertical: 16)),
                      icon: const Icon(Icons.download),
                      label: const Text('Export'),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),
              if (_busy) const LinearProgressIndicator(minHeight: 3),
              const SizedBox(height: 10),
              Text(_status,
                  style: TextStyle(color: Colors.white.withOpacity(0.6))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String t) => Text(t.toUpperCase(),
      style: TextStyle(
          fontSize: 12,
          letterSpacing: 1.4,
          fontWeight: FontWeight.w700,
          color: Colors.white.withOpacity(0.5)));

  Widget _fileCard(Color accent) => InkWell(
        onTap: _busy ? null : _pickFile,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF16161F),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent.withOpacity(0.35)),
          ),
          child: Row(
            children: [
              Icon(Icons.library_music, color: accent),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  _sourceName ?? 'Tap to choose an MP3 / audio file',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      );

  Widget _player_controls(Color accent) {
    return StreamBuilder<Duration>(
      stream: _player.positionStream,
      builder: (context, snap) {
        final pos = snap.data ?? Duration.zero;
        final dur = _player.duration ?? Duration.zero;
        final max = dur.inMilliseconds == 0 ? 1.0 : dur.inMilliseconds.toDouble();
        final val = pos.inMilliseconds.clamp(0, max.toInt()).toDouble();
        return Column(
          children: [
            Slider(
              min: 0,
              max: max,
              value: val,
              onChanged: (v) =>
                  _player.seek(Duration(milliseconds: v.round())),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_fmt(pos),
                    style: TextStyle(color: Colors.white.withOpacity(0.6))),
                StreamBuilder<PlayerState>(
                  stream: _player.playerStateStream,
                  builder: (context, s) {
                    final playing = s.data?.playing ?? false;
                    return IconButton(
                      iconSize: 44,
                      color: accent,
                      icon: Icon(playing
                          ? Icons.pause_circle_filled
                          : Icons.play_circle_fill),
                      onPressed: () =>
                          playing ? _player.pause() : _player.play(),
                    );
                  },
                ),
                Text(_fmt(dur),
                    style: TextStyle(color: Colors.white.withOpacity(0.6))),
              ],
            ),
          ],
        );
      },
    );
  }

  String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.inMinutes)}:${two(d.inSeconds % 60)}';
  }
}
