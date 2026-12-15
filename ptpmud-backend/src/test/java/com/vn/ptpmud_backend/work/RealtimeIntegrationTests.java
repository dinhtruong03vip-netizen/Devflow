package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.ApiModels.*;
import static com.vn.ptpmud_backend.work.Types.*;

import static org.assertj.core.api.Assertions.*;

import com.vn.ptpmud_backend.auth.*;
import com.vn.ptpmud_backend.user.*;

import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.net.*;
import java.net.http.*;
import java.time.Duration;
import java.util.*;
import java.util.concurrent.*;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@ActiveProfiles("test")
class RealtimeIntegrationTests {
    @LocalServerPort int port;
    @Autowired UserRepository users;
    @Autowired AuthService auth;
    @Autowired WorkspaceService workspaces;
    @Autowired ProjectService projects;
    @Autowired IssueService issues;
    @Autowired PlatformTransactionManager manager;
    User owner, member, outsider;
    UUID workspaceId, projectId;
    String ownerToken, memberToken, outsiderToken;
    final HttpClient client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();

    @BeforeEach
    void setup() {
        new TransactionTemplate(manager)
                .executeWithoutResult(
                        status -> {
                            String hash = new BCryptPasswordEncoder(4).encode("Testing123!");
                            owner =
                                    users.saveAndFlush(
                                            new User(
                                                    UUID.randomUUID() + "@realtime.test",
                                                    "Owner",
                                                    hash));
                            member =
                                    users.saveAndFlush(
                                            new User(
                                                    UUID.randomUUID() + "@realtime.test",
                                                    "Member",
                                                    hash));
                            outsider =
                                    users.saveAndFlush(
                                            new User(
                                                    UUID.randomUUID() + "@realtime.test",
                                                    "Outsider",
                                                    hash));
                            ownerToken =
                                    auth.login(new LoginRequest(owner.getEmail(), "Testing123!"))
                                            .accessToken();
                            memberToken =
                                    auth.login(new LoginRequest(member.getEmail(), "Testing123!"))
                                            .accessToken();
                            outsiderToken =
                                    auth.login(new LoginRequest(outsider.getEmail(), "Testing123!"))
                                            .accessToken();
                            workspaceId =
                                    workspaces
                                            .create(
                                                    owner.getId(),
                                                    new WorkspaceRequest("Realtime test", null))
                                            .id();
                            workspaces.add(
                                    workspaceId,
                                    owner.getId(),
                                    new MemberRequest(member.getEmail(), Role.MEMBER));
                            projectId =
                                    projects.create(
                                                    workspaceId,
                                                    owner.getId(),
                                                    new ProjectRequest("LIVE", "Realtime", null))
                                            .id();
                        });
    }

    @AfterEach
    void cleanup() {
        new TransactionTemplate(manager)
                .executeWithoutResult(
                        status -> {
                            if (workspaceId != null) workspaces.delete(workspaceId, owner.getId());
                            if (owner != null)
                                users.deleteAllById(
                                        List.of(owner.getId(), member.getId(), outsider.getId()));
                            users.flush();
                        });
    }

    @Test
    void authenticatedWebSocketDeliversOnlyAuthorizedCommittedEventsAndClosesRevokedSession()
            throws Exception {
        URI endpoint = URI.create("ws://localhost:" + port + "/ws");
        assertThatThrownBy(
                        () ->
                                client.newWebSocketBuilder()
                                        .buildAsync(endpoint, new Messages())
                                        .join())
                .isInstanceOf(CompletionException.class)
                .hasCauseInstanceOf(WebSocketHandshakeException.class);
        Messages ownerMessages = new Messages(),
                memberMessages = new Messages(),
                outsiderMessages = new Messages();
        WebSocket ownerSocket = connect(ownerToken, ownerMessages),
                memberSocket = connect(memberToken, memberMessages),
                outsiderSocket = connect(outsiderToken, outsiderMessages);
        try {
            ownerMessages.await("connected");
            memberMessages.await("connected");
            outsiderMessages.await("connected");
            HttpResponse<String> response =
                    request(
                            "/api/v1/projects/" + projectId + "/issues",
                            ownerToken,
                            "{\"title\":\"Live"
                                + " issue\",\"type\":\"TASK\",\"priority\":\"HIGH\",\"assigneeId\":\""
                                    + member.getId()
                                    + "\"}");
            assertThat(response.statusCode()).isEqualTo(201);
            assertThat(ownerMessages.await("issue.created")).contains(projectId.toString());
            assertThat(memberMessages.await("notification.created")).contains("ISSUE_ASSIGNED");
            assertThat(memberMessages.await("issue.created")).contains(projectId.toString());
            String leaked = outsiderMessages.messages.poll(500, TimeUnit.MILLISECONDS);
            assertThat(
                            leaked == null
                                    || !leaked.contains("issue.created")
                                            && !leaked.contains("notification.created"))
                    .isTrue();
            assertThat(request("/api/v1/auth/logout", memberToken, "{}").statusCode())
                    .isEqualTo(204);
            assertThat(
                            request(
                                            "/api/v1/projects/" + projectId + "/issues",
                                            ownerToken,
                                            "{\"title\":\"After"
                                                + " logout\",\"type\":\"TASK\",\"priority\":\"LOW\"}")
                                    .statusCode())
                    .isEqualTo(201);
            assertThat(memberMessages.closed.get(10, TimeUnit.SECONDS)).isEqualTo(1008);
        } finally {
            ownerSocket.abort();
            memberSocket.abort();
            outsiderSocket.abort();
        }
    }

    @Test
    void simultaneousIssueCreationAllocatesUniqueNumbers() throws Exception {
        CyclicBarrier barrier = new CyclicBarrier(2);
        try (ExecutorService executor = Executors.newFixedThreadPool(2)) {
            Callable<IssueView> create =
                    () -> {
                        barrier.await(5, TimeUnit.SECONDS);
                        return issues.create(
                                projectId,
                                owner.getId(),
                                new IssueRequest(
                                        "Concurrent",
                                        null,
                                        IssueType.TASK,
                                        Priority.MEDIUM,
                                        null,
                                        null,
                                        null,
                                        null));
                    };
            Future<IssueView> first = executor.submit(create), second = executor.submit(create);
            assertThat(
                            Set.of(
                                    first.get(15, TimeUnit.SECONDS).key(),
                                    second.get(15, TimeUnit.SECONDS).key()))
                    .containsExactlyInAnyOrder("LIVE-1", "LIVE-2");
        }
    }

    WebSocket connect(String token, Messages listener) throws Exception {
        return client.newWebSocketBuilder()
                .header("Authorization", "Bearer " + token)
                .buildAsync(URI.create("ws://localhost:" + port + "/ws"), listener)
                .get(10, TimeUnit.SECONDS);
    }

    HttpResponse<String> request(String path, String token, String body) throws Exception {
        return client.send(
                HttpRequest.newBuilder(URI.create("http://localhost:" + port + path))
                        .timeout(Duration.ofSeconds(10))
                        .header("Authorization", "Bearer " + token)
                        .header("Content-Type", "application/json")
                        .POST(HttpRequest.BodyPublishers.ofString(body))
                        .build(),
                HttpResponse.BodyHandlers.ofString());
    }

    static class Messages implements WebSocket.Listener {
        final BlockingQueue<String> messages = new LinkedBlockingQueue<>();
        final CompletableFuture<Integer> closed = new CompletableFuture<>();
        final StringBuilder buffer = new StringBuilder();

        @Override
        public void onOpen(WebSocket socket) {
            socket.request(1);
        }

        @Override
        public CompletionStage<?> onText(WebSocket socket, CharSequence data, boolean last) {
            buffer.append(data);
            if (last) {
                messages.add(buffer.toString());
                buffer.setLength(0);
            }
            socket.request(1);
            return CompletableFuture.completedFuture(null);
        }

        @Override
        public CompletionStage<?> onClose(WebSocket socket, int status, String reason) {
            closed.complete(status);
            return CompletableFuture.completedFuture(null);
        }

        @Override
        public void onError(WebSocket socket, Throwable error) {
            closed.completeExceptionally(error);
        }

        String await(String type) throws Exception {
            long deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(10);
            while (System.nanoTime() < deadline) {
                String message = messages.poll(100, TimeUnit.MILLISECONDS);
                if (message != null && message.contains("\"type\":\"" + type + "\""))
                    return message;
            }
            throw new AssertionError("Expected WebSocket event: " + type);
        }
    }
}
