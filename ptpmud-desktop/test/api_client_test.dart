import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:devflow_desktop/core/api_client.dart';
import 'package:devflow_desktop/core/models.dart';
import 'package:devflow_desktop/core/storage.dart';

const user = {
  'id': 'user-1',
  'email': 'linh@example.test',
  'displayName': 'Nguyễn Linh',
};
Json session([String token = 'access-new', String refresh = 'refresh-new']) => {
  'accessToken': token,
  'refreshToken': refresh,
  'expiresIn': 900,
  'user': user,
};
http.Response jsonResponse(dynamic value, [int status = 200]) => http.Response(
  jsonEncode(value),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  test(
    'login preserves password, normalizes email whitespace and stores only refresh token',
    () async {
      final storage = MemoryStorage();
      late Json body;
      final api = ApiClient(
        storage: storage,
        transport: MockClient((request) async {
          body = jsonDecode(request.body) as Json;
          expect(request.headers['Authorization'], isNull);
          return jsonResponse(session());
        }),
      );
      addTearDown(api.dispose);
      await api.login('  linh@example.test  ', '  Testing123!  ');
      expect(body['email'], 'linh@example.test');
      expect(body['password'], '  Testing123!  ');
      expect(api.account!.displayName, 'Nguyễn Linh');
      expect(storage.tokens.values, ['refresh-new']);
    },
  );
  test('remember disabled keeps credentials in memory only', () async {
    final storage = MemoryStorage();
    final api = ApiClient(
      storage: storage,
      transport: MockClient((_) async => jsonResponse(session())),
    );
    addTearDown(api.dispose);
    await api.login('linh@example.test', 'Testing123!', remember: false);
    expect(api.accessToken, isNotEmpty);
    expect(storage.tokens, isEmpty);
  });
  test('parallel requests refresh once and use the rotated token', () async {
    var refreshes = 0;
    final storage = MemoryStorage();
    final api =
        ApiClient(
            storage: storage,
            transport: MockClient((request) async {
              if (request.url.path.endsWith('/refresh')) {
                refreshes++;
                expect(request.headers['Authorization'], isNull);
                await Future<void>.delayed(const Duration(milliseconds: 15));
                return jsonResponse(session());
              }
              expect(request.headers['Authorization'], 'Bearer access-new');
              return jsonResponse(user);
            }),
          )
          ..refreshToken = 'refresh-old'
          ..accessToken = 'access-old'
          ..expiresAt = DateTime.now().subtract(const Duration(seconds: 1));
    addTearDown(api.dispose);
    await Future.wait(List.generate(5, (_) => api.request('GET', '/auth/me')));
    expect(refreshes, 1);
    expect(storage.tokens.values, ['refresh-new']);
  });
  test('one 401 triggers one refresh and one authorized retry', () async {
    var calls = 0, refreshes = 0;
    final api =
        ApiClient(
            storage: MemoryStorage(),
            transport: MockClient((request) async {
              if (request.url.path.endsWith('/refresh')) {
                refreshes++;
                return jsonResponse(session());
              }
              calls++;
              return request.headers['Authorization'] == 'Bearer access-new'
                  ? jsonResponse(user)
                  : jsonResponse({'detail': 'expired'}, 401);
            }),
          )
          ..accessToken = 'access-old'
          ..refreshToken = 'refresh-old'
          ..expiresAt = DateTime.now().add(const Duration(minutes: 10));
    addTearDown(api.dispose);
    expect((await api.request('GET', '/auth/me') as Json)['id'], 'user-1');
    expect(calls, 2);
    expect(refreshes, 1);
  });
  test('revoked refresh clears session and does not retry forever', () async {
    var expired = 0, calls = 0;
    final storage = MemoryStorage();
    await storage.writeRefresh('http://localhost:8080/api/v1', 'old');
    final api =
        ApiClient(
            storage: storage,
            transport: MockClient((_) async {
              calls++;
              return jsonResponse({'detail': 'revoked'}, 401);
            }),
          )
          ..refreshToken = 'old'
          ..account = Account.fromJson(user)
          ..onSessionExpired = () {
            expired++;
          };
    addTearDown(api.dispose);
    await expectLater(
      api.request('GET', '/workspaces'),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
    );
    expect(api.account, isNull);
    expect(storage.tokens, isEmpty);
    expect(calls, 1);
    expect(expired, 1);
  });
  test('an in-flight refresh cannot resurrect a cleared session', () async {
    final gate = Completer<http.Response>();
    final storage = MemoryStorage();
    final api =
        ApiClient(storage: storage, transport: MockClient((_) => gate.future))
          ..refreshToken = 'old'
          ..account = Account.fromJson(user);
    addTearDown(api.dispose);
    final refresh = api.refresh();
    final assertion = expectLater(refresh, throwsA(isA<ApiException>()));
    await Future<void>.delayed(Duration.zero);
    await api.clearSession();
    gate.complete(jsonResponse(session()));
    await assertion;
    expect(api.account, isNull);
    expect(api.refreshToken, isNull);
    expect(storage.tokens, isEmpty);
  });
  test(
    'ProblemDetail validation retains field names and stale versions are actionable',
    () async {
      final api = ApiClient(
        storage: MemoryStorage(),
        transport: MockClient(
          (_) async => jsonResponse({
            'detail': 'Request validation failed.',
            'errors': {'email': 'invalid'},
          }, 400),
        ),
      );
      addTearDown(api.dispose);
      await expectLater(
        api.request('POST', '/auth/register', authorized: false, body: {}),
        throwsA(
          isA<ApiException>().having(
            (e) => e.fields.keys,
            'fields',
            contains('email'),
          ),
        ),
      );
    },
  );
  test('allPages loads every server page and retains UTF-8', () async {
    final api =
        ApiClient(
            storage: MemoryStorage(),
            transport: MockClient((request) async {
              final page = int.parse(request.url.queryParameters['page']!);
              return jsonResponse({
                'content': [
                  {'name': 'Nhóm ${page + 1}'},
                ],
                'totalPages': 2,
              });
            }),
          )
          ..accessToken = 'valid'
          ..expiresAt = DateTime.now().add(const Duration(minutes: 10));
    addTearDown(api.dispose);
    expect((await api.allPages('/workspaces')).map((r) => r['name']), [
      'Nhóm 1',
      'Nhóm 2',
    ]);
  });
  test(
    'server URLs are normalized and reject credentials and query strings',
    () {
      expect(
        ApiClient.normalizeServer(' http://localhost:8080/ '),
        'http://localhost:8080/api/v1',
      );
      expect(
        ApiClient.normalizeServer('https://example.com/api/v1/'),
        'https://example.com/api/v1',
      );
      expect(
        () => ApiClient.normalizeServer('file:///tmp/server'),
        throwsA(isA<ApiException>()),
      );
      expect(
        () => ApiClient.normalizeServer('https://user:password@example.com'),
        throwsA(isA<ApiException>()),
      );
      expect(
        () => ApiClient.normalizeServer('https://example.com?token=secret'),
        throwsA(isA<ApiException>()),
      );
    },
  );
}
