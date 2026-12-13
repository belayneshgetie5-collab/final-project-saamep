import 'dart:html' as html;

Future<void> initializeDemoPersistence({String? directoryPath}) async {}

String? readDemoSnapshot(String key) => html.window.localStorage[key];

void writeDemoSnapshot(String key, String value) {
  html.window.localStorage[key] = value;
}

void deleteDemoSnapshot(String key) {
  html.window.localStorage.remove(key);
}
