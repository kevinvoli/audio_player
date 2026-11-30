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

/// MP3 minimal (3 trames MPEG-1 Layer III 128 kb/s 44,1 kHz) précédé d'un tag
/// ID3v2.3 portant `TIT2` et, si fournies, des paroles `USLT` (Latin-1) et une
/// pochette `APIC` (couverture avant).
/// Un WAV ne peut pas embarquer de paroles : audio_metadata_reader ne les lit
/// que pour MP3, FLAC, OGG, MP4 et APE.
Uint8List buildMp3({
  String? title,
  String? lyrics,
  List<int>? picture,
  String pictureMimetype = 'image/png',
}) {
  Uint8List frame(String id, List<int> content) =>
      (BytesBuilder()
            ..add(ascii.encode(id))
            ..add(
              (ByteData(4)..setUint32(0, content.length)).buffer.asUint8List(),
            )
            ..add(const [0, 0])
            ..add(content))
          .toBytes();

  final frames = BytesBuilder();
  if (title != null) frames.add(frame('TIT2', [0, ...latin1.encode(title)]));
  if (lyrics != null) {
    frames.add(
      frame('USLT', [0, ...ascii.encode('eng'), 0, ...latin1.encode(lyrics)]),
    );
  }
  if (picture != null) {
    frames.add(
      frame('APIC', [
        0,
        ...latin1.encode(pictureMimetype),
        0,
        3,
        0,
        ...picture,
      ]),
    );
  }
  final tagSize = frames.length;
  final syncSafe = [
    (tagSize >> 21) & 0x7f,
    (tagSize >> 14) & 0x7f,
    (tagSize >> 7) & 0x7f,
    tagSize & 0x7f,
  ];

  final mpegFrame = Uint8List(417)..setAll(0, const [0xFF, 0xFB, 0x90, 0x00]);
  return (BytesBuilder()
        ..add(ascii.encode('ID3'))
        ..add(const [3, 0, 0])
        ..add(syncSafe)
        ..add(frames.toBytes())
        ..add(mpegFrame)
        ..add(mpegFrame)
        ..add(mpegFrame))
      .toBytes();
}
