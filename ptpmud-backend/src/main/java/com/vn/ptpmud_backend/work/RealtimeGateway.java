package com.vn.ptpmud_backend.work;

import com.vn.ptpmud_backend.auth.SessionAuthenticationService;

import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionalEventListener;
import org.springframework.web.socket.*;
import org.springframework.web.socket.handler.*;

import tools.jackson.databind.json.JsonMapper;

import java.time.Instant;
import java.util.*;
import java.util.concurrent.ConcurrentHashMap;

@Component
public class RealtimeGateway extends TextWebSocketHandler {
    private record Connection(UUID userId, Jwt jwt, WebSocketSession socket) {}

    private final Map<String, Connection> connections = new ConcurrentHashMap<>();
    final SessionAuthenticationService sessions;
    final WorkspaceMemberRepository members;
    final JsonMapper json;

    RealtimeGateway(
            SessionAuthenticationService sessions,
            WorkspaceMemberRepository members,
            JsonMapper json) {
        this.sessions = sessions;
        this.members = members;
        this.json = json;
    }

    @Override
    public void afterConnectionEstablished(WebSocketSession socket) throws Exception {
        if (!(socket.getPrincipal() instanceof JwtAuthenticationToken principal)
                || !sessions.active(principal.getToken())) {
            socket.close(CloseStatus.POLICY_VIOLATION);
            return;
        }
        socket.setTextMessageSizeLimit(1024);
        var safe = new ConcurrentWebSocketSessionDecorator(socket, 10000, 512 * 1024);
        Connection connection =
                new Connection(
                        UUID.fromString(principal.getToken().getSubject()),
                        principal.getToken(),
                        safe);
        connections.put(socket.getId(), connection);
        send(connection, Map.of("type", "connected", "at", Instant.now().toString()));
    }

    @Override
    protected void handleTextMessage(WebSocketSession socket, TextMessage message)
            throws Exception {
        Connection connection = connections.get(socket.getId());
        if (connection == null) {
            socket.close(CloseStatus.POLICY_VIOLATION);
            return;
        }
        if ("ping".equals(message.getPayload())) send(connection, Map.of("type", "pong"));
        else
            socket.close(CloseStatus.NOT_ACCEPTABLE.withReason("Only ping messages are accepted."));
    }

    @Override
    public void afterConnectionClosed(WebSocketSession socket, CloseStatus status) {
        connections.remove(socket.getId());
    }

    @Override
    public void handleTransportError(WebSocketSession socket, Throwable exception)
            throws Exception {
        connections.remove(socket.getId());
        socket.close(CloseStatus.SERVER_ERROR);
    }

    @TransactionalEventListener
    public void change(DomainEvents.Change event) {
        try {
            Set<UUID> recipients = new HashSet<>(members.userIds(event.workspaceId()));
            for (Connection connection : connections.values())
                if (recipients.contains(connection.userId())) send(connection, event);
        } catch (RuntimeException exception) {
            org.slf4j.LoggerFactory.getLogger(getClass())
                    .warn(
                            "Realtime change could not be delivered; clients can reload through"
                                + " REST.");
        }
    }

    @TransactionalEventListener
    public void notice(DomainEvents.Notice event) {
        for (Connection connection : connections.values())
            if (connection.userId().equals(event.userId()))
                send(
                        connection,
                        Map.of(
                                "type",
                                "notification.created",
                                "notification",
                                event.notification()));
    }

    @TransactionalEventListener
    public void removed(DomainEvents.Removed event) {
        for (Connection connection : connections.values())
            if (event.recipients().contains(connection.userId()))
                send(
                        connection,
                        Map.of("type", "workspace.deleted", "workspaceId", event.workspaceId()));
    }

    @Scheduled(fixedDelay = 30000)
    public void heartbeat() {
        for (Connection connection : connections.values())
            send(connection, Map.of("type", "heartbeat", "at", Instant.now().toString()));
    }

    private void send(Connection connection, Object payload) {
        try {
            if (!connection.socket().isOpen() || !sessions.active(connection.jwt())) {
                connections.remove(connection.socket().getId());
                connection.socket().close(CloseStatus.POLICY_VIOLATION);
                return;
            }
            connection.socket().sendMessage(new TextMessage(json.writeValueAsString(payload)));
        } catch (Exception exception) {
            connections.remove(connection.socket().getId());
            try {
                connection.socket().close(CloseStatus.SERVER_ERROR);
            } catch (Exception ignored) {
            }
        }
    }
}
