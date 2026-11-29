import 'dart:io';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/services/equalizer_service.dart';
import 'package:flutter/material.dart';

class EqualizerPage extends StatefulWidget {
  const EqualizerPage({super.key});

  @override
  State<EqualizerPage> createState() => _EqualizerPageState();
}

class _EqualizerPageState extends State<EqualizerPage> {
  List<EqualizerBand> _bands = [];
  List<Map<String, dynamic>> _presets = [];
  int _selectedPreset = -1;
  bool _enabled = true;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) {
      _load();
    } else {
      setState(() {
        _loading = false;
        _error = "Égaliseur disponible sur Android uniquement.";
      });
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final sessionId = PlayerService().androidSessionId;
      if (sessionId == null) {
        throw Exception("Aucun flux audio actif.");
      }
      await EqualizerService.init(sessionId);
      final bands = await EqualizerService.getBands();
      final presets = await EqualizerService.getPresets();
      if (mounted) {
        setState(() {
          _bands = bands;
          _presets = presets;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error =
              "Impossible d'initialiser l'égaliseur.\nLancez d'abord la lecture d'un morceau, puis réessayez.";
        });
      }
    }
  }

  Future<void> _setBandLevel(int index, double dbValue) async {
    final levelMb = (dbValue * 100).round();
    setState(() => _bands[index].levelMillibels = levelMb);
    await EqualizerService.setBandLevel(index, levelMb);
  }

  Future<void> _applyPreset(int presetIndex) async {
    setState(() => _selectedPreset = presetIndex);
    await EqualizerService.usePreset(presetIndex);
    final bands = await EqualizerService.getBands();
    if (mounted) setState(() => _bands = bands);
  }

  Future<void> _toggleEnabled(bool val) async {
    setState(() => _enabled = val);
    await EqualizerService.setEnabled(val);
  }

  Future<void> _resetAll() async {
    for (final band in _bands) {
      await EqualizerService.setBandLevel(band.index, 0);
    }
    final bands = await EqualizerService.getBands();
    if (mounted)
      setState(() {
        _bands = bands;
        _selectedPreset = -1;
      });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: const Text("Égaliseur"),
        actions: [
          if (!_loading && _error == null) ...[
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: Center(
                child: Text("Actif", style: TextStyle(fontSize: 14)),
              ),
            ),
            Switch(value: _enabled, onChanged: _toggleEnabled),
            const SizedBox(width: 8),
          ],
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _buildError()
          : _buildEqualizer(),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.equalizer, size: 72, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text("Réessayer"),
              onPressed: _load,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEqualizer() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_presets.isNotEmpty) ...[
            const Text(
              "Préréglages",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _presets.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => FilterChip(
                  label: Text(_presets[i]['name'] as String),
                  selected: _selectedPreset == i,
                  onSelected: (_) => _applyPreset(i),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
          const Text(
            "Bandes de fréquences",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 4),
          ..._bands.map(_buildBandRow),
          const SizedBox(height: 20),
          Center(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.restore),
              label: const Text("Réinitialiser"),
              onPressed: _enabled ? _resetAll : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBandRow(EqualizerBand band) {
    final levelDb = band.levelDb;
    final color = levelDb > 0
        ? Theme.of(context).colorScheme.primary
        : levelDb < 0
        ? Colors.orange
        : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(
              band.freqLabel,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              textAlign: TextAlign.right,
            ),
          ),
          Expanded(
            child: AbsorbPointer(
              absorbing: !_enabled,
              child: Opacity(
                opacity: _enabled ? 1.0 : 0.4,
                child: Slider(
                  value: levelDb.clamp(band.minLevelDb, band.maxLevelDb),
                  min: band.minLevelDb,
                  max: band.maxLevelDb,
                  divisions: (band.maxLevelDb - band.minLevelDb).round(),
                  activeColor: color,
                  onChanged: _enabled
                      ? (v) => _setBandLevel(band.index, v)
                      : null,
                ),
              ),
            ),
          ),
          SizedBox(
            width: 52,
            child: Text(
              '${levelDb >= 0 ? '+' : ''}${levelDb.toStringAsFixed(0)} dB',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
