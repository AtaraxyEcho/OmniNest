package com.omninest.modules.reader.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import jakarta.persistence.Version;
import java.time.Instant;
import java.util.UUID;
import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * 用户个人阅读目标实体（每日分钟、每周分钟、年度完本数）。
 */
@Entity
@Table(name = "reader_reading_goals", schema = "omni")
@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
public class ReaderReadingGoal {

    public static final int DEFAULT_DAILY_MINUTES = 30;
    public static final int DEFAULT_WEEKLY_MINUTES = 210;
    public static final int DEFAULT_YEARLY_BOOKS = 12;

    @Id
    private UUID id;

    @Column(name = "owner_user_id", nullable = false)
    private UUID ownerUserId;

    @Column(name = "daily_minutes_target", nullable = false)
    private int dailyMinutesTarget = DEFAULT_DAILY_MINUTES;

    @Column(name = "weekly_minutes_target", nullable = false)
    private int weeklyMinutesTarget = DEFAULT_WEEKLY_MINUTES;

    @Column(name = "yearly_books_target", nullable = false)
    private int yearlyBooksTarget = DEFAULT_YEARLY_BOOKS;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @Version
    @Column(nullable = false)
    private Long version;

    @PrePersist
    void fillCreatedFields() {
        if (id == null) {
            id = UUID.randomUUID();
        }
        if (updatedAt == null) {
            updatedAt = Instant.now();
        }
    }

    @PreUpdate
    void fillUpdatedAt() {
        updatedAt = Instant.now();
    }

    @Override
    public boolean equals(Object o) {
        if (this == o) {
            return true;
        }
        if (!(o instanceof ReaderReadingGoal other)) {
            return false;
        }
        return id != null && id.equals(other.getId());
    }

    @Override
    public int hashCode() {
        return getClass().hashCode();
    }

    @Override
    public String toString() {
        return "ReaderReadingGoal{ownerUserId=" + ownerUserId
                + ", daily=" + dailyMinutesTarget
                + ", weekly=" + weeklyMinutesTarget
                + ", yearly=" + yearlyBooksTarget + "}";
    }
}
