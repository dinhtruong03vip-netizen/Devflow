package com.vn.ptpmud_backend.user;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceException;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.UUID;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class UserPersistenceTests {

    @Autowired private EntityManager entityManager;

    @Test
    void persistsAndLoadsUserWithNormalizedEmailAndTimestamps() {
        User user = new User("  Developer@Example.com  ", "Developer", "test-only-hash");
        entityManager.persist(user);
        entityManager.flush();
        UUID id = user.getId();
        entityManager.clear();

        User loaded = entityManager.find(User.class, id);

        assertThat(id).isNotNull();
        assertThat(loaded.getEmail()).isEqualTo("developer@example.com");
        assertThat(loaded.getDisplayName()).isEqualTo("Developer");
        assertThat(loaded.isActive()).isTrue();
        assertThat(loaded.getCreatedAt()).isNotNull();
        assertThat(loaded.getUpdatedAt()).isEqualTo(loaded.getCreatedAt());
        assertThat(
                        entityManager
                                .createNativeQuery("SELECT password_hash FROM users WHERE id = :id")
                                .setParameter("id", id)
                                .getSingleResult())
                .isEqualTo("test-only-hash");
    }

    @Test
    void updatesDisplayNameAndTimestampWithoutChangingCreationTime() {
        User user = new User("update@example.com", "Before", "test-only-hash");
        entityManager.persist(user);
        entityManager.flush();
        UUID id = user.getId();
        Instant oldUpdatedAt = Instant.parse("2000-01-01T00:00:00Z");
        entityManager
                .createQuery("update User u set u.updatedAt = :old where u.id = :id")
                .setParameter("old", oldUpdatedAt)
                .setParameter("id", id)
                .executeUpdate();
        entityManager.clear();
        User loaded = entityManager.find(User.class, id);
        Instant createdAt = loaded.getCreatedAt();
        loaded.changeDisplayName("After");
        entityManager.flush();
        entityManager.clear();

        User updated = entityManager.find(User.class, id);
        assertThat(updated.getDisplayName()).isEqualTo("After");
        assertThat(updated.getCreatedAt()).isEqualTo(createdAt);
        assertThat(updated.getUpdatedAt()).isAfter(oldUpdatedAt);
        assertThat(updated.getUpdatedAt()).isAfterOrEqualTo(createdAt);
    }

    @Test
    void rejectsDuplicateEmailsEvenWithDifferentCase() {
        entityManager.persist(new User("duplicate@example.com", "First", "test-only-hash"));
        entityManager.flush();

        entityManager.persist(new User("DUPLICATE@EXAMPLE.COM", "Second", "test-only-hash"));

        assertThatThrownBy(() -> entityManager.flush()).isInstanceOf(PersistenceException.class);
    }
}
