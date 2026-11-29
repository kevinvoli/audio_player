import 'package:file_picker/file_picker.dart';

class FileService {
  static Future<String?> pickDirectory() => FilePicker.getDirectoryPath();
}
