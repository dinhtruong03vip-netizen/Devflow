import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'api_client.dart';
import 'models.dart';

enum AppView { overview, board, myWork, sprints, members, inbox, settings }

class AppController extends ChangeNotifier {
  final ApiClient api;
  final bool realtimeEnabled;
  bool initializing = true,
      loading = false,
      realtimeConnected = false,
      _disposed = false;
  int _busy = 0, _epoch = 0, _noticePage = 0, _noticeTotalPages = 0;
  String? authError, loadError, toast;
  bool toastIsError = false;
  List<Workspace> workspaces = [];
  List<Project> projects = [];
  List<Member> members = [];
  List<Sprint> sprints = [];
  List<Issue> issues = [], myIssues = [];
  List<Notice> notices = [];
  Json statistics = {};
  Workspace? workspace;
  Project? project;
  AppView view = AppView.overview;
  int unreadCount = 0;
  int revision = 0;
  int _noticeEpoch = 0;
  bool myWorkLoading = false;
  String search = '';
  String? priorityFilter, assigneeFilter, statusFilter, sprintFilter;
  bool listMode = false, unreadOnly = false, noticesLoading = false;
  WebSocket? _socket;
  String? _socketToken;
  Timer? _reconnect, _tokenCheck, _eventDebounce;
  bool _connecting = false;
  int _reconnectAttempt = 0;
  AppController({ApiClient? api, this.realtimeEnabled = true})
    : api = api ?? ApiClient() {
    this.api.onSessionExpired = _expired;
  }
  Account? get account => api.account;
  bool get signedIn => account != null;
  bool get busy => _busy > 0;
  bool get canManage => workspace?.canManage == true;
  bool get canWrite => workspace?.canWrite == true && project?.archived != true;
  bool get hasMoreNotices => _noticePage + 1 < _noticeTotalPages;

  void emit() {
    if (!_disposed) notifyListeners();
  }

  void message(String value, {bool error = false}) {
    toast = value;
    toastIsError = error;
    emit();
  }

  String? takeToast() {
    final value = toast;
    toast = null;
    return value;
  }

  Future<void> initialize() async {
    initializing = true;
    authError = null;
    emit();
    try {
      await api.loadSettings();
      if (await api.restore()) await afterLogin();
    } catch (error) {
      authError = '$error';
    } finally {
      initializing = false;
      emit();
    }
  }

  Future<void> authenticate({
    required String email,
    required String password,
    String? name,
    bool remember = true,
  }) async {
    authError = null;
    if (name == null) {
      await api.login(email, password, remember: remember);
    } else {
      await api.register(name, email, password, remember: remember);
    }
    await afterLogin();
    if (api.storageWarning != null) message(api.storageWarning!);
  }

  Future<void> afterLogin() async {
    view = AppView.overview;
    await reload();
    await loadNotices();
    if (!signedIn) return;
    if (realtimeEnabled) {
      unawaited(_connect());
      _tokenCheck?.cancel();
      _tokenCheck = Timer.periodic(const Duration(seconds: 15), (_) {
        if (signedIn &&
            (api.tokenExpiring || _socketToken != api.accessToken)) {
          unawaited(_connect(force: true));
        }
      });
    }
  }

  void _expired() {
    _noticeEpoch++;
    _epoch++;
    _stopRealtime();
    workspace = null;
    project = null;
    workspaces = [];
    projects = [];
    members = [];
    sprints = [];
    issues = [];
    myIssues = [];
    notices = [];
    unreadCount = 0;
    statistics = {};
    authError = 'Phiên đăng nhập đã kết thúc. Vui lòng đăng nhập lại.';
    emit();
  }

  Future<void> changePassword(String current, String replacement) async {
    await api.request(
      'POST',
      '/auth/change-password',
      body: {'currentPassword': current, 'newPassword': replacement},
    );
    await api.clearSession();
    _expired();
    authError = null;
    message('Đã đổi mật khẩu. Vui lòng đăng nhập lại bằng mật khẩu mới.');
  }

  Future<void> logout() async {
    try {
      await api.logout();
    } catch (_) {
      /* Local credentials are cleared even while offline. */
    }
    _expired();
    authError = null;
    emit();
  }

  Future<void> reload() async {
    if (!signedIn) return;
    final ticket = ++_epoch;
    final workspaceId = workspace?.id;
    final projectId = project?.id;
    loading = true;
    loadError = null;
    emit();
    try {
      final rows = (await api.allPages(
        '/workspaces',
      )).map(Workspace.fromJson).toList();
      if (ticket != _epoch || !signedIn) return;
      workspaces = rows;
      workspace =
          _firstWhere(rows, (w) => w.id == workspaceId) ??
          (rows.isEmpty ? null : rows.first);
      if (workspace == null) {
        projects = [];
        members = [];
        project = null;
        issues = [];
        sprints = [];
        statistics = {};
        myIssues = [];
        return;
      }
      await _loadWorkspace(workspace!, ticket, preferredProject: projectId);
    } catch (error) {
      if (ticket == _epoch) loadError = '$error';
    } finally {
      if (ticket == _epoch) {
        loading = false;
        emit();
      }
    }
  }

  Future<void> selectWorkspace(Workspace value) async {
    if (workspace?.id == value.id) return;
    final ticket = ++_epoch;
    workspace = value;
    project = null;
    projects = [];
    members = [];
    issues = [];
    sprints = [];
    statistics = {};
    myIssues = [];
    clearFilters(notify: false);
    view = AppView.overview;
    loading = true;
    loadError = null;
    emit();
    try {
      await _loadWorkspace(value, ticket);
    } catch (error) {
      if (ticket == _epoch) loadError = '$error';
    } finally {
      if (ticket == _epoch) {
        loading = false;
        emit();
      }
    }
  }

  Future<void> _loadWorkspace(
    Workspace selected,
    int ticket, {
    String? preferredProject,
  }) async {
    final results = await Future.wait<dynamic>([
      api.allPages('/workspaces/${selected.id}/projects'),
      api.request('GET', '/workspaces/${selected.id}/members'),
    ]);
    if (ticket != _epoch) return;
    projects = (results[0] as List)
        .map((j) => Project.fromJson(j as Json))
        .toList();
    members = (results[1] as List)
        .map((j) => Member.fromJson(j as Json))
        .toList();
    project =
        _firstWhere(projects, (p) => p.id == preferredProject) ??
        _firstWhere(projects, (p) => !p.archived) ??
        (projects.isEmpty ? null : projects.first);
    if (project != null) {
      await _loadProject(project!, ticket);
    } else {
      issues = [];
      sprints = [];
      statistics = {};
    }
    if (view == AppView.myWork) await loadMyWork();
  }

  Future<void> selectProject(Project value, {AppView? navigate}) async {
    final ticket = ++_epoch;
    project = value;
    if (navigate != null) view = navigate;
    clearFilters(notify: false);
    issues = [];
    sprints = [];
    statistics = {};
    loading = true;
    loadError = null;
    emit();
    try {
      await _loadProject(value, ticket);
    } catch (error) {
      if (ticket == _epoch) loadError = '$error';
    } finally {
      if (ticket == _epoch) {
        loading = false;
        emit();
      }
    }
  }

  Future<void> _loadProject(Project selected, int ticket) async {
    final results = await Future.wait<dynamic>([
      api.request('GET', '/projects/${selected.id}/board'),
      api.request('GET', '/projects/${selected.id}/sprints'),
      api.request('GET', '/projects/${selected.id}/statistics'),
    ]);
    if (ticket != _epoch) return;
    issues = (results[0] as Json).values
        .expand((v) => (v as List).map((j) => Issue.fromJson(j as Json)))
        .toList();
    sprints = (results[1] as List)
        .map((j) => Sprint.fromJson(j as Json))
        .toList();
    statistics = results[2] as Json;
    revision++;
    if (sprintFilter != null &&
        sprintFilter != '__backlog' &&
        !sprints.any((s) => s.id == sprintFilter)) {
      sprintFilter = null;
    }
    emit();
  }

  void navigate(AppView next) {
    view = next;
    search = '';
    emit();
    if (next == AppView.myWork) unawaited(loadMyWork());
    if (next == AppView.inbox) unawaited(loadNotices());
  }

  void setSearch(String value) {
    search = value;
    emit();
  }

  void setFilters({
    String? priority,
    String? assignee,
    String? status,
    String? sprint,
  }) {
    priorityFilter = priority;
    assigneeFilter = assignee;
    statusFilter = status;
    sprintFilter = sprint;
    emit();
  }

  void clearFilters({bool notify = true}) {
    priorityFilter = null;
    assigneeFilter = null;
    statusFilter = null;
    sprintFilter = null;
    search = '';
    if (notify) emit();
  }

  List<Issue> filterIssues(List<Issue> source) {
    final text = search.toLowerCase().trim();
    return source
        .where(
          (i) =>
              (text.isEmpty ||
                  '${i.key} ${i.title}'.toLowerCase().contains(text)) &&
              (priorityFilter == null || i.priority == priorityFilter) &&
              (statusFilter == null || i.status == statusFilter) &&
              (assigneeFilter == null ||
                  (assigneeFilter == '__none'
                      ? i.assigneeId == null
                      : i.assigneeId == assigneeFilter)) &&
              (sprintFilter == null ||
                  (sprintFilter == '__backlog'
                      ? i.sprintId == null
                      : i.sprintId == sprintFilter)),
        )
        .toList();
  }

  Member? member(String? id) => _firstWhere(members, (m) => m.userId == id);
  Project? projectById(String id) => _firstWhere(projects, (p) => p.id == id);
  Future<void> loadMyWork() async {
    final selectedWorkspace = workspace?.id;
    final currentAccount = account?.id;
    final currentProjects = [...projects];
    if (selectedWorkspace == null || currentAccount == null) return;
    myWorkLoading = true;
    emit();
    try {
      final results = await Future.wait(
        currentProjects.map(
          (p) => api.request('GET', '/projects/${p.id}/board'),
        ),
      );
      if (workspace?.id != selectedWorkspace || account?.id != currentAccount) {
        return;
      }
      myIssues = results
          .expand(
            (data) => (data as Json).values.expand(
              (v) => (v as List).map((j) => Issue.fromJson(j as Json)),
            ),
          )
          .where((i) => i.assigneeId == currentAccount)
          .toList();
      emit();
    } catch (error) {
      message('$error', error: true);
    } finally {
      myWorkLoading = false;
      emit();
    }
  }

  Future<dynamic> mutate(
    String method,
    String path, {
    Json? body,
    Map<String, dynamic>? query,
    bool reloadData = true,
  }) async {
    _busy++;
    emit();
    try {
      final result = await api.request(method, path, body: body, query: query);
      if (reloadData && signedIn) await reload();
      if (signedIn) await loadNotices(quiet: true);
      return result;
    } on ApiException catch (error) {
      if (error.status == 409 || error.status == 403 || error.status == 404) {
        await reload();
      }
      rethrow;
    } finally {
      _busy--;
      emit();
    }
  }

  Future<void> moveIssue(Issue issue, String status, {String? beforeId}) async {
    if (status != issue.status &&
        (status == 'IN_REVIEW' ||
            (status == 'DONE' && issue.assigneeId != null))) {
      message(
        'Mở chi tiết công việc → Bàn giao để gửi link hoặc duyệt kết quả.',
        error: true,
      );
      return;
    }
    try {
      await mutate(
        'POST',
        '/issues/${issue.id}/move',
        body: {
          'status': status,
          'beforeIssueId': beforeId,
          'version': issue.version,
        },
      );
    } catch (error) {
      message('$error', error: true);
    }
  }

  Future<void> loadNotices({bool more = false, bool quiet = false}) async {
    if (!signedIn || (more && noticesLoading)) return;
    final userId = account!.id;
    final ticket = more ? _noticeEpoch : ++_noticeEpoch;
    final nextPage = more ? _noticePage + 1 : 0;
    noticesLoading = true;
    if (!quiet) emit();
    try {
      final results = await Future.wait<dynamic>([
        api.request(
          'GET',
          '/notifications',
          query: {'page': nextPage, 'size': 20, 'unreadOnly': unreadOnly},
        ),
        api.request('GET', '/notifications/unread-count'),
      ]);
      if (account?.id != userId || ticket != _noticeEpoch) return;
      final data = results[0] as Json;
      final rows = (data['content'] as List)
          .map((j) => Notice.fromJson(j as Json))
          .toList();
      notices = more ? [...notices, ...rows] : rows;
      _noticePage = nextPage;
      _noticeTotalPages = data['totalPages'] as int;
      unreadCount = (results[1] as Json)['count'] as int;
    } catch (error) {
      if (!quiet) message('$error', error: true);
    } finally {
      if (ticket == _noticeEpoch) {
        noticesLoading = false;
        emit();
      }
    }
  }

  Future<void> markRead(Notice notice) async {
    if (!notice.read) {
      await api.request('PATCH', '/notifications/${notice.id}/read');
      await loadNotices(quiet: true);
    }
  }

  Future<void> readAllNotices() async {
    await api.request('PATCH', '/notifications/read-all');
    await loadNotices();
  }

  Future<void> _connect({bool force = false}) async {
    if (!realtimeEnabled ||
        !signedIn ||
        _connecting ||
        _disposed ||
        (!force && _socket != null && realtimeConnected)) {
      return;
    }
    _connecting = true;
    _reconnect?.cancel();
    try {
      final token = await api.validAccessToken();
      final root = Uri.parse(api.baseUrl);
      final url = root.replace(
        scheme: root.scheme == 'https' ? 'wss' : 'ws',
        path: root.path.replaceFirst(RegExp(r'/api/v1/?$'), '/ws'),
        query: null,
      );
      final socket = await WebSocket.connect(
        url.toString(),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 12));
      if (_disposed || !signedIn) {
        await socket.close();
        return;
      }
      final old = _socket;
      _socket = socket;
      _socketToken = token;
      realtimeConnected = true;
      _reconnectAttempt = 0;
      await old?.close();
      emit();
      socket.listen(
        (raw) {
          if (!identical(socket, _socket)) return;
          try {
            final event = jsonDecode('$raw') as Json;
            final type = event['type'] as String? ?? '';
            if (type == 'heartbeat' || type == 'pong') return;
            if (type == 'notification.created' || type == 'connected') {
              unawaited(loadNotices(quiet: true));
            }
            if (type == 'notification.created' ||
                event['workspaceId'] == workspace?.id ||
                type == 'workspace.deleted' ||
                type == 'connected') {
              _eventDebounce?.cancel();
              _eventDebounce = Timer(const Duration(milliseconds: 450), () {
                if (signedIn) unawaited(reload());
              });
            }
          } catch (_) {
            /* Unknown future event types do not interrupt the session. */
          }
        },
        onDone: () {
          if (identical(socket, _socket)) {
            _socket = null;
            realtimeConnected = false;
            emit();
            _scheduleReconnect();
          }
        },
        onError: (_) {
          if (identical(socket, _socket)) {
            _socket = null;
            realtimeConnected = false;
            emit();
            _scheduleReconnect();
          }
        },
        cancelOnError: true,
      );
    } catch (_) {
      realtimeConnected = false;
      emit();
      _scheduleReconnect();
    } finally {
      _connecting = false;
    }
  }

  void _scheduleReconnect() {
    if (_disposed || !signedIn) return;
    _reconnect?.cancel();
    final seconds = [2, 4, 8, 15, 30][_reconnectAttempt.clamp(0, 4)];
    _reconnectAttempt++;
    _reconnect = Timer(Duration(seconds: seconds), () => unawaited(_connect()));
  }

  void _stopRealtime() {
    _reconnect?.cancel();
    _tokenCheck?.cancel();
    _eventDebounce?.cancel();
    final socket = _socket;
    _socket = null;
    unawaited(socket?.close() ?? Future<void>.value());
    realtimeConnected = false;
  }

  static T? _firstWhere<T>(Iterable<T> source, bool Function(T) test) {
    for (final item in source) {
      if (test(item)) return item;
    }
    return null;
  }

  @override
  void dispose() {
    _disposed = true;
    _stopRealtime();
    api.onSessionExpired = null;
    api.dispose();
    super.dispose();
  }
}
