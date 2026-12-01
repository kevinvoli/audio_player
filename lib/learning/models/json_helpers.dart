import 'package:flutter/foundation.dart';

T _expect<T>(Object? value, String key) {
  if (value is T) return value;
  throw FormatException('Champ "$key" invalide : $value');
}

num _expectFiniteNum(Object? value, String key) {
  final number = _expect<num>(value, key);
  if (!number.isFinite) {
    throw FormatException('Champ "$key" non fini : $number');
  }
  return number;
}

String readString(Map<String, Object?> json, String key) =>
    _expect<String>(json[key], key);

String? readStringOrNull(Map<String, Object?> json, String key) {
  final value = json[key];
  return value == null ? null : _expect<String>(value, key);
}

int _expectInt(Object? value, String key) {
  final number = _expectFiniteNum(value, key);
  if (number != number.truncate()) {
    throw FormatException('Champ "$key" non entier : $number');
  }
  return number.toInt();
}

int readInt(Map<String, Object?> json, String key) =>
    _expectInt(json[key], key);

int? readIntOrNull(Map<String, Object?> json, String key) {
  final value = json[key];
  return value == null ? null : _expectInt(value, key);
}

double readDouble(Map<String, Object?> json, String key) =>
    _expectFiniteNum(json[key], key).toDouble();

Duration readMs(Map<String, Object?> json, String key) =>
    Duration(milliseconds: readInt(json, key));

DateTime readDateMs(Map<String, Object?> json, String key) =>
    DateTime.fromMillisecondsSinceEpoch(readInt(json, key));

T readEnum<T extends Enum>(
  Map<String, Object?> json,
  String key,
  List<T> values,
) {
  final name = readString(json, key);
  return values.firstWhere(
    (v) => v.name == name,
    orElse: () => throw FormatException('Champ "$key" inconnu : $name'),
  );
}

T? readEnumOrNull<T extends Enum>(
  Map<String, Object?> json,
  String key,
  List<T> values,
) => json[key] == null ? null : readEnum(json, key, values);

Map<String, Object?> _expectObject(Object? value, String key) {
  final map = _expect<Map<Object?, Object?>>(value, key);
  return {
    for (final entry in map.entries)
      _expect<String>(entry.key, key): entry.value,
  };
}

Map<String, Object?>? readObjectOrNull(Map<String, Object?> json, String key) {
  final value = json[key];
  return value == null ? null : _expectObject(value, key);
}

List<Map<String, Object?>> readObjectList(
  Map<String, Object?> json,
  String key,
) {
  final raw = _expect<List<Object?>>(json[key], key);
  return [for (final item in raw) _expectObject(item, key)];
}

List<Map<String, Object?>>? readObjectListOrNull(
  Map<String, Object?> json,
  String key,
) => json[key] == null ? null : readObjectList(json, key);

bool nullableListEquals<T>(List<T>? a, List<T>? b) =>
    a == null || b == null ? a == b : listEquals(a, b);

List<T>? unmodifiableOrNull<T>(List<T>? list) =>
    list == null ? null : List<T>.unmodifiable(list);
