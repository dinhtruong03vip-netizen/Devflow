CREATE TABLE workspaces (
    id UUID PRIMARY KEY, owner_id UUID NOT NULL REFERENCES users(id),
    name VARCHAR(150) NOT NULL, description TEXT,
    version BIGINT NOT NULL DEFAULT 0,
    created_at TIMESTAMP(6) WITH TIME ZONE NOT NULL, updated_at TIMESTAMP(6) WITH TIME ZONE NOT NULL
);
CREATE TABLE workspace_members (
    id UUID PRIMARY KEY, workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    role VARCHAR(20) NOT NULL CHECK (role IN ('OWNER','ADMIN','MEMBER','VIEWER')),
    version BIGINT NOT NULL DEFAULT 0,
    created_at TIMESTAMP(6) WITH TIME ZONE NOT NULL, updated_at TIMESTAMP(6) WITH TIME ZONE NOT NULL,
    CONSTRAINT uk_workspace_member UNIQUE (workspace_id, user_id)
);
CREATE INDEX idx_members_user ON workspace_members(user_id);
CREATE TABLE projects (
    id UUID PRIMARY KEY, workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
    project_key VARCHAR(10) NOT NULL, name VARCHAR(150) NOT NULL, description TEXT,
    archived BOOLEAN NOT NULL DEFAULT FALSE, issue_counter BIGINT NOT NULL DEFAULT 0,
    version BIGINT NOT NULL DEFAULT 0,
    created_at TIMESTAMP(6) WITH TIME ZONE NOT NULL, updated_at TIMESTAMP(6) WITH TIME ZONE NOT NULL,
    CONSTRAINT uk_project_key UNIQUE (workspace_id, project_key)
);
CREATE TABLE sprints (
    id UUID PRIMARY KEY, project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    name VARCHAR(150) NOT NULL, goal TEXT, start_date DATE NOT NULL, end_date DATE NOT NULL,
    status VARCHAR(20) NOT NULL CHECK (status IN ('PLANNED','ACTIVE','COMPLETED')),
    started_at TIMESTAMP(6) WITH TIME ZONE, completed_at TIMESTAMP(6) WITH TIME ZONE,
    version BIGINT NOT NULL DEFAULT 0,
    created_at TIMESTAMP(6) WITH TIME ZONE NOT NULL, updated_at TIMESTAMP(6) WITH TIME ZONE NOT NULL,
    CONSTRAINT ck_sprint_dates CHECK (end_date >= start_date)
);
CREATE INDEX idx_sprints_project ON sprints(project_id);
CREATE TABLE issues (
    id UUID PRIMARY KEY, project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    issue_number BIGINT NOT NULL, created_by UUID NOT NULL REFERENCES users(id),
    assignee_id UUID REFERENCES users(id) ON DELETE SET NULL,
    sprint_id UUID REFERENCES sprints(id) ON DELETE SET NULL,
    parent_id UUID REFERENCES issues(id) ON DELETE CASCADE,
    title VARCHAR(200) NOT NULL, description TEXT,
    status VARCHAR(20) NOT NULL CHECK (status IN ('BACKLOG','TODO','IN_PROGRESS','IN_REVIEW','DONE','CANCELED')),
    priority VARCHAR(20) NOT NULL CHECK (priority IN ('LOW','MEDIUM','HIGH','URGENT')),
    issue_type VARCHAR(20) NOT NULL CHECK (issue_type IN ('TASK','BUG','STORY')),
    due_date DATE, position BIGINT NOT NULL DEFAULT 0,
    version BIGINT NOT NULL DEFAULT 0,
    created_at TIMESTAMP(6) WITH TIME ZONE NOT NULL, updated_at TIMESTAMP(6) WITH TIME ZONE NOT NULL,
    CONSTRAINT uk_issue_number UNIQUE (project_id, issue_number),
    CONSTRAINT ck_issue_parent CHECK (parent_id IS NULL OR parent_id <> id)
);
CREATE INDEX idx_issues_board ON issues(project_id, status, position);
CREATE INDEX idx_issues_sprint ON issues(sprint_id);
CREATE INDEX idx_issues_assignee ON issues(assignee_id);
CREATE INDEX idx_issues_parent ON issues(parent_id);
CREATE TABLE comments (
    id UUID PRIMARY KEY, issue_id UUID NOT NULL REFERENCES issues(id) ON DELETE CASCADE,
    author_id UUID NOT NULL REFERENCES users(id), body TEXT NOT NULL,
    version BIGINT NOT NULL DEFAULT 0,
    created_at TIMESTAMP(6) WITH TIME ZONE NOT NULL, updated_at TIMESTAMP(6) WITH TIME ZONE NOT NULL
);
CREATE INDEX idx_comments_issue ON comments(issue_id, created_at);
CREATE TABLE notifications (
    id UUID PRIMARY KEY, user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
    issue_id UUID REFERENCES issues(id) ON DELETE SET NULL,
    notification_type VARCHAR(40) NOT NULL, message VARCHAR(500) NOT NULL, is_read BOOLEAN NOT NULL DEFAULT FALSE,
    version BIGINT NOT NULL DEFAULT 0,
    created_at TIMESTAMP(6) WITH TIME ZONE NOT NULL, updated_at TIMESTAMP(6) WITH TIME ZONE NOT NULL
);
CREATE INDEX idx_notifications_user ON notifications(user_id, is_read, created_at);
