typedef Json = Map<String, dynamic>;

DateTime? parseDate(dynamic value) =>
    value == null ? null : DateTime.tryParse('$value')?.toLocal();
String? dateValue(DateTime? value) => value == null
    ? null
    : '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

class Account {
  final String id, email, displayName;
  const Account({
    required this.id,
    required this.email,
    required this.displayName,
  });
  factory Account.fromJson(Json j) => Account(
    id: j['id'] as String,
    email: j['email'] as String,
    displayName: j['displayName'] as String,
  );
}

class Workspace {
  final String id, ownerId, name, role;
  final String? description;
  final int version;
  const Workspace({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.role,
    this.description,
    this.version = 0,
  });
  factory Workspace.fromJson(Json j) => Workspace(
    id: j['id'],
    ownerId: j['ownerId'],
    name: j['name'],
    role: j['role'],
    description: j['description'],
    version: j['version'] ?? 0,
  );
  bool get canManage => role == 'OWNER' || role == 'ADMIN';
  bool get canWrite => role != 'VIEWER';
  bool get isOwner => role == 'OWNER';
}

class Project {
  final String id, workspaceId, key, name;
  final String? description;
  final bool archived;
  final int version;
  const Project({
    required this.id,
    required this.workspaceId,
    required this.key,
    required this.name,
    this.description,
    this.archived = false,
    this.version = 0,
  });
  factory Project.fromJson(Json j) => Project(
    id: j['id'],
    workspaceId: j['workspaceId'],
    key: j['key'],
    name: j['name'],
    description: j['description'],
    archived: j['archived'] ?? false,
    version: j['version'] ?? 0,
  );
}

class Member {
  final String userId, email, displayName, role;
  const Member({
    required this.userId,
    required this.email,
    required this.displayName,
    required this.role,
  });
  factory Member.fromJson(Json j) => Member(
    userId: j['userId'],
    email: j['email'],
    displayName: j['displayName'],
    role: j['role'],
  );
}

class Issue {
  final String id, projectId, key, createdBy, title, type, priority, status;
  final String? description, assigneeId, sprintId, parentId;
  final DateTime? dueDate, createdAt, updatedAt;
  final int version, position;
  const Issue({
    required this.id,
    required this.projectId,
    required this.key,
    required this.createdBy,
    required this.title,
    required this.type,
    required this.priority,
    required this.status,
    this.description,
    this.assigneeId,
    this.sprintId,
    this.parentId,
    this.dueDate,
    this.createdAt,
    this.updatedAt,
    this.version = 0,
    this.position = 0,
  });
  factory Issue.fromJson(Json j) => Issue(
    id: j['id'],
    projectId: j['projectId'],
    key: j['key'],
    createdBy: j['createdBy'],
    title: j['title'],
    type: j['type'],
    priority: j['priority'],
    status: j['status'],
    description: j['description'],
    assigneeId: j['assigneeId'],
    sprintId: j['sprintId'],
    parentId: j['parentId'],
    dueDate: parseDate(j['dueDate']),
    createdAt: parseDate(j['createdAt']),
    updatedAt: parseDate(j['updatedAt']),
    version: j['version'] ?? 0,
    position: j['position'] ?? 0,
  );
  bool get closed => status == 'DONE' || status == 'CANCELED';
  bool get overdue {
    final now = DateTime.now();
    return !closed &&
        dueDate != null &&
        dueDate!.isBefore(DateTime(now.year, now.month, now.day));
  }

  Json editableBody() => {
    'title': title,
    'description': description,
    'type': type,
    'priority': priority,
    'assigneeId': assigneeId,
    'sprintId': sprintId,
    'dueDate': dateValue(dueDate),
    'version': version,
  };
}

class Sprint {
  final String id, projectId, name, status;
  final String? goal;
  final DateTime startDate, endDate;
  final int version;
  const Sprint({
    required this.id,
    required this.projectId,
    required this.name,
    required this.status,
    required this.startDate,
    required this.endDate,
    this.goal,
    this.version = 0,
  });
  factory Sprint.fromJson(Json j) => Sprint(
    id: j['id'],
    projectId: j['projectId'],
    name: j['name'],
    status: j['status'],
    goal: j['goal'],
    startDate: parseDate(j['startDate'])!,
    endDate: parseDate(j['endDate'])!,
    version: j['version'] ?? 0,
  );
}

class IssueComment {
  final String id, issueId, authorId, body;
  final int version;
  final DateTime? createdAt, updatedAt;
  const IssueComment({
    required this.id,
    required this.issueId,
    required this.authorId,
    required this.body,
    this.version = 0,
    this.createdAt,
    this.updatedAt,
  });
  factory IssueComment.fromJson(Json j) => IssueComment(
    id: j['id'],
    issueId: j['issueId'],
    authorId: j['authorId'],
    body: j['body'],
    version: j['version'] ?? 0,
    createdAt: parseDate(j['createdAt']),
    updatedAt: parseDate(j['updatedAt']),
  );
}

class IssueSubmission {
  final String id, issueId, submittedBy, url, status;
  final String? note, reviewedBy, reviewComment;
  final DateTime? reviewedAt, createdAt;
  const IssueSubmission({
    required this.id,
    required this.issueId,
    required this.submittedBy,
    required this.url,
    required this.status,
    this.note,
    this.reviewedBy,
    this.reviewComment,
    this.reviewedAt,
    this.createdAt,
  });
  factory IssueSubmission.fromJson(Json j) => IssueSubmission(
    id: j['id'],
    issueId: j['issueId'],
    submittedBy: j['submittedBy'],
    url: j['url'],
    status: j['status'],
    note: j['note'],
    reviewedBy: j['reviewedBy'],
    reviewComment: j['reviewComment'],
    reviewedAt: parseDate(j['reviewedAt']),
    createdAt: parseDate(j['createdAt']),
  );
}

class Notice {
  final String id, workspaceId, type, message;
  final String? issueId;
  final bool read;
  final DateTime? createdAt;
  const Notice({
    required this.id,
    required this.workspaceId,
    required this.type,
    required this.message,
    this.issueId,
    this.read = false,
    this.createdAt,
  });
  factory Notice.fromJson(Json j) => Notice(
    id: j['id'],
    workspaceId: j['workspaceId'],
    issueId: j['issueId'],
    type: j['type'],
    message: j['message'],
    read: j['read'] ?? false,
    createdAt: parseDate(j['createdAt']),
  );
}

const issueStatuses = [
  'BACKLOG',
  'TODO',
  'IN_PROGRESS',
  'IN_REVIEW',
  'DONE',
  'CANCELED',
];
const priorities = ['LOW', 'MEDIUM', 'HIGH', 'URGENT'];
const statusNames = {
  'BACKLOG': 'Chờ lên kế hoạch',
  'TODO': 'Cần làm',
  'IN_PROGRESS': 'Đang thực hiện',
  'IN_REVIEW': 'Đang kiểm tra',
  'DONE': 'Hoàn thành',
  'CANCELED': 'Đã hủy',
};
const priorityNames = {
  'LOW': 'Thấp',
  'MEDIUM': 'Trung bình',
  'HIGH': 'Cao',
  'URGENT': 'Khẩn cấp',
};
const typeNames = {'TASK': 'Công việc', 'BUG': 'Lỗi', 'STORY': 'Tính năng'};
const roleNames = {
  'OWNER': 'Chủ sở hữu',
  'ADMIN': 'Quản trị viên',
  'MEMBER': 'Thành viên',
  'VIEWER': 'Chỉ xem',
};
const sprintNames = {
  'PLANNED': 'Đã lên kế hoạch',
  'ACTIVE': 'Đang diễn ra',
  'COMPLETED': 'Đã kết thúc',
};
