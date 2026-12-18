import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'models.dart';
import 'storage.dart';

class ApiException implements Exception {
  final String message;
  final int? status;
  final Map<String, String> fields;
  const ApiException(this.message, {this.status, this.fields = const {}});
  @override
  String toString() => message;
}

class ApiClient {
  final http.Client transport;
  final SessionStorage storage;
  String baseUrl;
  String? accessToken, refreshToken;
  DateTime? expiresAt;
  Account? account;
  bool rememberSession = true;
  Future<void>? _refreshing;
  void Function()? onSessionExpired;
  String? storageWarning;
  int _generation = 0;
  Future<void> _storageQueue = Future<void>.value();
  Future<void> _writeCredential(String server, String? token) {
    final write = _storageQueue.then(
      (_) => storage.writeRefresh(server, token),
    );
    _storageQueue = write.catchError((Object _) {});
    return write;
  }

  ApiClient({
    http.Client? transport,
    SessionStorage? storage,
    this.baseUrl = const String.fromEnvironment(
      'DEVFLOW_API_URL',
      defaultValue: 'http://localhost:8080/api/v1',
    ),
  }) : transport = transport ?? http.Client(),
       storage = storage ?? DeviceStorage();

  static String normalizeServer(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const ApiException(
        'Địa chỉ máy chủ cần có dạng http://localhost:8080/api/v1.',
      );
    }
    var result = uri.toString().replaceAll(RegExp(r'/+$'), '');
    if (!result.endsWith('/api/v1')) result += '/api/v1';
    return result;
  }

  Future<void> loadSettings() async {
    final server = await storage.readServer();
    if (server != null) baseUrl = normalizeServer(server);
  }

  Future<void> configure(String value) async {
    final normalized = normalizeServer(value);
    if (normalized != baseUrl) {
      _generation++;
      accessToken = null;
      refreshToken = null;
      account = null;
      expiresAt = null;
    }
    baseUrl = normalized;
    await storage.writeServer(baseUrl);
  }

  bool get tokenExpiring =>
      expiresAt == null ||
      expiresAt!.difference(DateTime.now()) < const Duration(seconds: 35);
  Future<String> validAccessToken() async {
    if (tokenExpiring) await refresh();
    if (accessToken == null) {
      throw const ApiException('Vui lòng đăng nhập để tiếp tục.', status: 401);
    }
    return accessToken!;
  }

  Future<bool> restore() async {
    final generation = _generation;
    final storedToken = await storage.readRefresh(baseUrl);
    if (generation != _generation) return false;
    refreshToken = storedToken;
    if (refreshToken == null) return false;
    try {
      await refresh();
      return true;
    } on ApiException catch (error) {
      if (error.status == 401) return false;
      rethrow;
    }
  }

  Future<void> login(
    String email,
    String password, {
    bool remember = true,
  }) async {
    final generation = ++_generation;
    rememberSession = remember;
    final result = await request(
      'POST',
      '/auth/login',
      authorized: false,
      body: {'email': email.trim(), 'password': password},
    );
    await _acceptSession(result as Json, generation);
  }

  Future<void> register(
    String name,
    String email,
    String password, {
    bool remember = true,
  }) async {
    await request(
      'POST',
      '/auth/register',
      authorized: false,
      body: {
        'displayName': name.trim(),
        'email': email.trim(),
        'password': password,
      },
    );
    try {
      await login(email, password, remember: remember);
    } on ApiException {
      throw const ApiException(
        'Tài khoản đã được tạo. Chọn Đăng nhập để tiếp tục.',
      );
    }
  }

  Future<void> _acceptSession(Json data, int generation) async {
    if (generation != _generation) {
      throw const ApiException('Phiên đăng nhập đã thay đổi.', status: 401);
    }
    accessToken = data['accessToken'] as String;
    refreshToken = data['refreshToken'] as String;
    expiresAt = DateTime.now().add(
      Duration(seconds: (data['expiresIn'] as num).toInt()),
    );
    account = Account.fromJson(data['user'] as Json);
    storageWarning = null;
    try {
      await _writeCredential(baseUrl, rememberSession ? refreshToken : null);
    } catch (_) {
      storageWarning =
          'Đã đăng nhập, nhưng chưa thể lưu phiên trên thiết bị này.';
    }
  }

  Future<void> refresh() {
    if (_refreshing != null) return _refreshing!;
    final future = _doRefresh();
    _refreshing = future;
    return future.whenComplete(() {
      if (identical(_refreshing, future)) _refreshing = null;
    });
  }

  Future<void> _doRefresh() async {
    final generation = _generation;
    if (refreshToken == null) {
      throw const ApiException(
        'Phiên đã hết hạn. Vui lòng đăng nhập lại.',
        status: 401,
      );
    }
    try {
      final result = await request(
        'POST',
        '/auth/refresh',
        authorized: false,
        body: {'refreshToken': refreshToken},
      );
      await _acceptSession(result as Json, generation);
    } on ApiException catch (error) {
      if (error.status == 401 && generation == _generation) {
        await clearSession();
        onSessionExpired?.call();
      }
      rethrow;
    }
  }

  Future<void> logout() async {
    try {
      if (accessToken != null) await request('POST', '/auth/logout');
    } finally {
      await clearSession();
    }
  }

  Future<void> clearSession() async {
    _generation++;
    _refreshing = null;
    accessToken = null;
    refreshToken = null;
    account = null;
    expiresAt = null;
    try {
      await _writeCredential(baseUrl, null);
    } catch (_) {
      /* In-memory state is cleared even if the OS credential store is unavailable. */
    }
  }

  Future<dynamic> request(
    String method,
    String path, {
    Json? body,
    Map<String, dynamic>? query,
    bool authorized = true,
    bool retry = true,
  }) async {
    if (authorized) await validAccessToken();
    final generation = _generation;
    final url = Uri.parse('$baseUrl$path').replace(
      queryParameters: query == null
          ? null
          : {
              for (final entry in query.entries)
                if (entry.value != null) entry.key: '${entry.value}',
            },
    );
    final req = http.Request(method, url)
      ..headers.addAll({
        'Accept': 'application/json',
        if (body != null) 'Content-Type': 'application/json; charset=utf-8',
        if (authorized && accessToken != null)
          'Authorization': 'Bearer $accessToken',
      });
    if (body != null) req.body = jsonEncode(body);
    late http.Response response;
    try {
      response = await http.Response.fromStream(
        await transport.send(req),
      ).timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const ApiException('Máy chủ phản hồi quá chậm. Vui lòng thử lại.');
    } on SocketException {
      throw const ApiException(
        'Không thể kết nối máy chủ. Kiểm tra backend và địa chỉ kết nối.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Kết nối bị gián đoạn. Kiểm tra backend rồi thử lại.',
      );
    }
    if (authorized && generation != _generation) {
      throw const ApiException('Phiên đăng nhập đã thay đổi.', status: 401);
    }
    if (response.statusCode == 401 &&
        authorized &&
        retry &&
        refreshToken != null) {
      await refresh();
      return request(
        method,
        path,
        body: body,
        query: query,
        authorized: true,
        retry: false,
      );
    }
    dynamic data;
    try {
      if (response.bodyBytes.isNotEmpty) {
        data = jsonDecode(utf8.decode(response.bodyBytes));
      }
    } catch (_) {
      data = null;
    }
    if (response.statusCode >= 200 && response.statusCode < 300) return data;
    if (response.statusCode == 401 && authorized) {
      await clearSession();
      onSessionExpired?.call();
    }
    final fields = <String, String>{};
    if (data is Map && data['errors'] is Map) {
      for (final e in (data['errors'] as Map).entries) {
        fields['${e.key}'] = '${e.value}';
      }
    }
    final detail = data is Map ? data['detail'] as String? : null;
    throw ApiException(
      _message(response.statusCode, detail, path),
      status: response.statusCode,
      fields: fields,
    );
  }

  Future<List<Json>> allPages(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    final results = <Json>[];
    for (var page = 0; ; page++) {
      final data =
          await request(
                'GET',
                path,
                query: {...?query, 'page': page, 'size': 100},
              )
              as Json;
      results.addAll((data['content'] as List).cast<Json>());
      if (page + 1 >= (data['totalPages'] as num).toInt()) break;
    }
    return results;
  }

  static String _message(int status, String? detail, String path) {
    const translations = {
      'Email is already registered.': 'Email này đã được đăng ký.',
      'Invalid credentials or inactive account.':
          'Email hoặc mật khẩu không đúng, hoặc tài khoản chưa hoạt động.',
      'Password must not exceed 72 UTF-8 bytes.':
          'Mật khẩu tối đa 72 byte UTF-8; ký tự có dấu có thể chiếm nhiều byte.',
      'Complete every subtask before completing its parent.':
          'Hãy hoàn thành tất cả công việc con trước khi hoàn thành công việc cha.',
      'Reopen the parent first.': 'Hãy mở lại công việc cha trước.',
      'Project is archived.':
          'Dự án đã lưu trữ. Hãy mở lại dự án để chỉnh sửa.',
      'Project key already exists in this workspace.':
          'Mã dự án đã tồn tại trong workspace này.',
      'User is already a member.': 'Người dùng đã là thành viên workspace.',
      'An active registered user with this email is required.':
          'Cần một tài khoản đã đăng ký và đang hoạt động với email này.',
      'Only one sprint can be active per project; start a planned sprint.':
          'Dự án chỉ có một sprint đang diễn ra. Hãy hoàn thành sprint hiện tại trước.',
      'Transfer ownership before leaving or removing the owner.':
          'Hãy chuyển chủ sở hữu trước khi rời workspace.',
      'New work cannot be added to a completed sprint.':
          'Không thể thêm công việc vào sprint đã kết thúc.',
    };
    if (detail != null && translations.containsKey(detail)) {
      return translations[detail]!;
    }
    if (status == 401) {
      return path == '/auth/login'
          ? 'Email hoặc mật khẩu không đúng.'
          : 'Phiên đã hết hạn hoặc bị thu hồi. Vui lòng đăng nhập lại.';
    }
    if (status == 403) {
      return 'Bạn không có quyền thực hiện thao tác này. Quyền truy cập có thể vừa thay đổi.';
    }
    if (status == 404) return 'Không tìm thấy dữ liệu hoặc dữ liệu đã bị xóa.';
    if (status == 409 &&
        (detail?.toLowerCase().contains('version') == true ||
            detail?.toLowerCase().contains('reload') == true ||
            detail?.toLowerCase().contains('concurrent') == true ||
            detail?.toLowerCase().contains('data has changed') == true)) {
      return 'Dữ liệu đã được cập nhật ở nơi khác. Hãy tải lại trước khi thử lại.';
    }
    if (status >= 500) return 'Máy chủ gặp lỗi. Vui lòng thử lại sau.';
    if (detail == 'Request validation failed.') {
      return 'Một số thông tin chưa hợp lệ. Hãy kiểm tra các trường bên dưới.';
    }
    return detail ?? 'Không thể hoàn thành thao tác (HTTP $status).';
  }

  void dispose() => transport.close();
}
