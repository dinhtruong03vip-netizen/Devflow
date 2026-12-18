import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class SessionStorage {
  Future<String?> readRefresh(String server);
  Future<void> writeRefresh(String server, String? token);
  Future<String?> readServer();
  Future<void> writeServer(String server);
}

class DeviceStorage implements SessionStorage {
  final FlutterSecureStorage secure;
  DeviceStorage({this.secure = const FlutterSecureStorage()});
  String _key(String server) =>
      'devflow.session.${base64Url.encode(utf8.encode(server))}';
  @override
  Future<String?> readRefresh(String server) => secure.read(key: _key(server));
  @override
  Future<void> writeRefresh(String server, String? token) => token == null
      ? secure.delete(key: _key(server))
      : secure.write(key: _key(server), value: token);
  @override
  Future<String?> readServer() async =>
      (await SharedPreferences.getInstance()).getString('devflow.server');
  @override
  Future<void> writeServer(String server) async {
    await (await SharedPreferences.getInstance()).setString(
      'devflow.server',
      server,
    );
  }
}

class MemoryStorage implements SessionStorage {
  final Map<String, String> tokens = {};
  String? server;
  @override
  Future<String?> readRefresh(String server) async => tokens[server];
  @override
  Future<void> writeRefresh(String server, String? token) async {
    if (token == null) {
      tokens.remove(server);
    } else {
      tokens[server] = token;
    }
  }

  @override
  Future<String?> readServer() async => server;
  @override
  Future<void> writeServer(String value) async {
    server = value;
  }
}
