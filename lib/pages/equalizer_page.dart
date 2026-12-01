import 'dart:async';
import 'package:audio_player/services/equalizer_service.dart';
import 'package:flutter/material.dart';

String _formatDb(double db) =>
    '${db >= 0 ? '+' : ''}${db.toStringAsFixed(0)} dB';

class EqualizerPage extends StatefulWidget {
  /// Service utilisé ; l'instance de l'application par défaut.
  final EqualizerService? service;

  const EqualizerPage({super.key, this.service});

  @override
  State<EqualizerPage> createState() => _EqualizerPageState();
}

class _EqualizerPageState extends State<EqualizerPage> {
  List<EqualizerBand> _bands = [];
  List<Map<String, dynamic>> _presets = [];
  late final EqualizerService _service =
      widget.service ?? EqualizerService.instance;
  int _selectedPreset = -1;
  bool _enabled = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (_service.isAndroid) {
      unawaited(_load());
    } else {
      _loading = false;
      _error = "Égaliseur disponible sur Android uniquement.";
    }
  }

  @override
  void dispose() {
    unawaited(_service.persist());
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (!_service.isAttached) {
        throw Exception("Égaliseur non attaché à une session audio.");
      }
      final enabled = await _service.getEnabled();
      final bands = await _service.getBands();
      final presets = await _service.getPresets();
      if (mounted) {
        setState(() {
          _enabled = enabled;
          _selectedPreset = _service.settings.presetIndex ?? -1;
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
    setState(() {
      _bands[index].levelMillibels = levelMb;
      _selectedPreset = -1;
    });
    await _service.setBandLevel(index, levelMb);
  }

  Future<void> _commitBandLevels() => _service.persist();

  Future<void> _applyPreset(int presetIndex) async {
    setState(() => _selectedPreset = presetIndex);
    await _service.usePreset(presetIndex);
    final bands = await _service.getBands();
    if (mounted) setState(() => _bands = bands);
  }

  Future<void> _toggleEnabled(bool val) async {
    setState(() => _enabled = val);
    await _service.setEnabled(val);
  }

  Future<void> _resetAll() async {
    await _service.resetBands();
    final bands = await _service.getBands();
    if (mounted) {
      setState(() {
        _bands = bands;
        _selectedPreset = -1;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: const Text("Égaliseur"),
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
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Icon(
                Icons.equalizer,
                size: 72,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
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
      padding: const EdgeInsets.only(bottom: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            title: const Text("Égaliseur activé"),
            value: _enabled,
            onChanged: _toggleEnabled,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_presets.isNotEmpty) ...[
                  const Text(
                    "Préréglages",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      spacing: 8,
                      children: [
                        for (var i = 0; i < _presets.length; i++)
                          FilterChip(
                            label: Text(_presets[i]['name'] as String),
                            selected: _selectedPreset == i,
                            onSelected: (_) => _applyPreset(i),
                          ),
                      ],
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
          ),
        ],
      ),
    );
  }

  Widget _buildBandRow(EqualizerBand band) {
    final levelDb = band.levelDb;
    final scheme = Theme.of(context).colorScheme;
    final color = levelDb > 0
        ? scheme.primary
        : levelDb < 0
        ? scheme.tertiary
        : scheme.onSurfaceVariant;
    final levelLabel = _formatDb(levelDb);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 52),
              child: Text(
                band.freqLabel,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.right,
              ),
            ),
          ),
          Expanded(
            child: MergeSemantics(
              child: Semantics(
                label: 'Bande ${band.freqLabel}',
                child: Slider(
                  value: levelDb.clamp(band.minLevelDb, band.maxLevelDb),
                  min: band.minLevelDb,
                  max: band.maxLevelDb,
                  divisions: (band.maxLevelDb - band.minLevelDb).round(),
                  semanticFormatterCallback: _formatDb,
                  activeColor: color,
                  onChanged: _enabled
                      ? (v) => _setBandLevel(band.index, v)
                      : null,
                  onChangeEnd: _enabled ? (_) => _commitBandLevels() : null,
                ),
              ),
            ),
          ),
          ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 52),
              child: Text(
                levelLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
