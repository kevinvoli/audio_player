import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const _sampleRate = 8000;
const _bytesPerSample = 2;

/// WAV PCM 16 bits mono 8 kHz minimal (silence), avec tags `LIST/INFO`
/// optionnels.
Uint8List buildWav({
  Duration duration = const Duration(seconds: 1),
  String? title,
  String? artist,
}) {
  final dataSize =
      duration.inMilliseconds * _sampleRate * _bytesPerSample ~/ 1000;

  final fmt = ByteData(16)
    ..setUint16(0, 1, Endian.little)
    ..setUint16(2, 1, Endian.little)
    ..setUint32(4, _sampleRate, Endian.little)
    ..setUint32(8, _sampleRate * _bytesPerSample, Endian.little)
    ..setUint16(12, _bytesPerSample, Endian.little)
    ..setUint16(14, 16, Endian.little);

  final info = BytesBuilder()..add(ascii.encode('INFO'));
  void addInfo(String id, String? value) {
    if (value == null) return;
    final raw = [...utf8.encode(value), 0];
    info
      ..add(ascii.encode(id))
      ..add(_u32(raw.length))
      ..add(raw);
    if (raw.length.isOdd) info.addByte(0);
  }

  addInfo('INAM', title);
  addInfo('IART', artist);

  final body = BytesBuilder()
    ..add(ascii.encode('WAVE'))
    ..add(_chunk('fmt ', fmt.buffer.asUint8List()))
    ..add(_chunk('LIST', info.toBytes()))
    ..add(_chunk('data', Uint8List(dataSize)));

  return (BytesBuilder()
        ..add(ascii.encode('RIFF'))
        ..add(_u32(body.length))
        ..add(body.toBytes()))
      .toBytes();
}

Uint8List _chunk(String id, List<int> data) {
  final builder = BytesBuilder()
    ..add(ascii.encode(id))
    ..add(_u32(data.length))
    ..add(data);
  if (data.length.isOdd) builder.addByte(0);
  return builder.toBytes();
}

Uint8List _u32(int value) =>
    (ByteData(4)..setUint32(0, value, Endian.little)).buffer.asUint8List();

/// Octets pseudo-aléatoires reproductibles : jamais un conteneur audio valide.
Uint8List corruptBytes([int length = 256]) {
  final random = Random(42);
  return Uint8List.fromList(
    List.generate(length, (_) => 0x80 | random.nextInt(0x80)),
  );
}

Future<File> writeBytes(Directory dir, String name, List<int> bytes) =>
    File('${dir.path}${Platform.pathSeparator}$name').writeAsBytes(bytes);

Future<File> writeText(Directory dir, String name, String content) =>
    writeBytes(dir, name, utf8.encode(content));
