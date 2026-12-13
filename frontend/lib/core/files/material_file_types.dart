const materialFileMimeTypes = <String, String>{
  'pdf': 'application/pdf',
  'doc': 'application/msword',
  'docx':
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
};

String? materialFileMimeType(String fileName) {
  final extensionIndex = fileName.lastIndexOf('.');
  if (extensionIndex <= 0 || extensionIndex == fileName.length - 1) {
    return null;
  }
  return materialFileMimeTypes[
      fileName.substring(extensionIndex + 1).toLowerCase()];
}
