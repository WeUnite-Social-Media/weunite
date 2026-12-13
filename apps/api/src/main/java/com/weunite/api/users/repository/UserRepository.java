package com.weunite.api.users.repository;

import com.weunite.api.users.domain.User;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface UserRepository extends JpaRepository<User, Long> {

  /** Ban/suspension flags only (no entity graph), for the per-token account status check. */
  interface AccountStatusProjection {
    Boolean getIsBanned();

    Boolean getIsSuspended();

    Instant getSuspendedUntil();
  }

  @Query(
      "SELECT u.isBanned AS isBanned, u.isSuspended AS isSuspended, "
          + "u.suspendedUntil AS suspendedUntil FROM User u WHERE u.id = :userId")
  Optional<AccountStatusProjection> findAccountStatusById(@Param("userId") Long userId);

  Optional<User> findByUsername(String username);

  @Query(
      "SELECT DISTINCT u FROM User u "
          + "LEFT JOIN FETCH u.role "
          + "LEFT JOIN FETCH TREAT(u AS Athlete).profile "
          + "LEFT JOIN FETCH TREAT(u AS Company).profile "
          + "WHERE u.username = :username")
  Optional<User> findByUsernameWithRoles(@Param("username") String username);

  @Query("SELECT u FROM User u WHERE u.accountCredentials.email.value = :email")
  Optional<User> findByEmail(@Param("email") String email);

  @Query(
      "SELECT DISTINCT u FROM User u "
          + "LEFT JOIN FETCH u.role "
          + "LEFT JOIN FETCH TREAT(u AS Athlete).profile "
          + "LEFT JOIN FETCH TREAT(u AS Company).profile "
          + "WHERE u.accountCredentials.email.value = :email")
  Optional<User> findByEmailWithRoles(@Param("email") String email);

  @Query(
      "SELECT COUNT(u) > 0 FROM User u "
          + "WHERE u.accountCredentials.verificationToken = :verificationToken")
  boolean existsByVerificationToken(@Param("verificationToken") String verificationToken);

  @Query("SELECT u FROM User u WHERE u.accountCredentials.verificationToken = :verificationToken")
  Optional<User> findByVerificationToken(@Param("verificationToken") String verificationToken);

  @Query(
      "SELECT DISTINCT u FROM User u "
          + "LEFT JOIN FETCH u.role "
          + "LEFT JOIN FETCH TREAT(u AS Athlete).profile "
          + "LEFT JOIN FETCH TREAT(u AS Company).profile "
          + "WHERE u.id = :id")
  Optional<User> findByIdWithRoles(@Param("id") Long id);

  @Query(
      "SELECT COUNT(u) > 0 FROM User u "
          + "WHERE u.username = :username OR u.accountCredentials.email.value = :email")
  boolean existsByUsernameOrEmail(@Param("username") String username, @Param("email") String email);

  boolean existsByUsername(String username);

  /**
   * True when the account is banned or currently suspended (an open-ended suspension counts), the
   * same rule the admin moderation listing uses.
   */
  @Query(
      "SELECT COUNT(u) > 0 FROM User u WHERE u.id = :id AND (u.isBanned = true "
          + "OR (u.isSuspended = true AND (u.suspendedUntil IS NULL OR u.suspendedUntil > :now)))")
  boolean isBlocked(@Param("id") Long id, @Param("now") Instant now);

  @Query("SELECT COUNT(u) > 0 FROM User u WHERE u.accountCredentials.email.value = :email")
  boolean existsByEmail(@Param("email") String email);

  @Query(
      "SELECT u FROM User u WHERE LOWER(u.name) LIKE LOWER(CONCAT('%', :name, '%')) AND u.accountCredentials.emailVerified = true")
  List<User> findByNameContainingIgnoreCaseAndEmailVerifiedTrue(
      @Param("name") String name, Pageable pageable);

  @Query(
      "SELECT u FROM User u WHERE (LOWER(u.username) LIKE LOWER(CONCAT('%', :query, '%')) OR u.accountCredentials.email.value LIKE LOWER(CONCAT('%', :query, '%')) OR LOWER(u.name) LIKE LOWER(CONCAT('%', :query, '%'))) AND u.accountCredentials.emailVerified = true")
  List<User> searchUsers(@Param("query") String query);

  @Query(
      "SELECT DISTINCT u FROM User u "
          + "LEFT JOIN FETCH u.role "
          + "LEFT JOIN FETCH TREAT(u AS Athlete).profile "
          + "LEFT JOIN FETCH TREAT(u AS Company).profile "
          + "WHERE (LOWER(u.username) LIKE LOWER(CONCAT('%', :query, '%')) "
          + "OR u.accountCredentials.email.value LIKE LOWER(CONCAT('%', :query, '%')) "
          + "OR LOWER(u.name) LIKE LOWER(CONCAT('%', :query, '%'))) "
          + "AND u.accountCredentials.emailVerified = true")
  List<User> searchUsersWithRoles(@Param("query") String query);

  @Query(
      "SELECT DISTINCT u FROM User u "
          + "LEFT JOIN FETCH u.role "
          + "LEFT JOIN FETCH TREAT(u AS Athlete).profile "
          + "LEFT JOIN FETCH TREAT(u AS Company).profile")
  List<User> findAllWithRoles(Sort sort);

  @Query("SELECT u.id FROM User u")
  Page<Long> findUserIds(Pageable pageable);

  @Query(
      value =
          "SELECT u.id FROM User u "
              + "WHERE (:query = '' "
              + "OR LOWER(u.name) LIKE LOWER(CONCAT('%', :query, '%')) "
              + "OR LOWER(u.username) LIKE LOWER(CONCAT('%', :query, '%')) "
              + "OR LOWER(u.accountCredentials.email.value) LIKE LOWER(CONCAT('%', :query, '%'))) "
              + "AND (:status = 'all' "
              + "OR (:status = 'banned' AND u.isBanned = true) "
              + "OR (:status = 'suspended' AND u.isBanned = false AND u.isSuspended = true "
              + "AND (u.suspendedUntil IS NULL OR u.suspendedUntil > :now)) "
              + "OR (:status = 'active' AND u.isBanned = false "
              + "AND (u.isSuspended = false "
              + "OR (u.isSuspended = true AND u.suspendedUntil IS NOT NULL AND u.suspendedUntil <= :now))))",
      countQuery =
          "SELECT COUNT(u) FROM User u "
              + "WHERE (:query = '' "
              + "OR LOWER(u.name) LIKE LOWER(CONCAT('%', :query, '%')) "
              + "OR LOWER(u.username) LIKE LOWER(CONCAT('%', :query, '%')) "
              + "OR LOWER(u.accountCredentials.email.value) LIKE LOWER(CONCAT('%', :query, '%'))) "
              + "AND (:status = 'all' "
              + "OR (:status = 'banned' AND u.isBanned = true) "
              + "OR (:status = 'suspended' AND u.isBanned = false AND u.isSuspended = true "
              + "AND (u.suspendedUntil IS NULL OR u.suspendedUntil > :now)) "
              + "OR (:status = 'active' AND u.isBanned = false "
              + "AND (u.isSuspended = false "
              + "OR (u.isSuspended = true AND u.suspendedUntil IS NOT NULL AND u.suspendedUntil <= :now))))")
  Page<Long> findUserIds(
      @Param("query") String query,
      @Param("status") String status,
      @Param("now") Instant now,
      Pageable pageable);

  @Query(
      "SELECT DISTINCT u FROM User u "
          + "LEFT JOIN FETCH u.role "
          + "LEFT JOIN FETCH TREAT(u AS Athlete).profile "
          + "LEFT JOIN FETCH TREAT(u AS Company).profile "
          + "WHERE u.id IN :ids")
  List<User> findAllWithRolesByIdIn(@Param("ids") List<Long> ids);

  @Query(
      "SELECT COUNT(DISTINCT p.user.id) FROM Post p WHERE COALESCE(p.updatedAt, p.createdAt) >= :since")
  Long countActiveUsersByPostActivity(@Param("since") Instant since);

  @Query(
      "SELECT COUNT(DISTINCT p.user.id) FROM Post p WHERE COALESCE(p.updatedAt, p.createdAt) >= :startDate AND COALESCE(p.updatedAt, p.createdAt) < :endDate")
  Long countActiveUsersByPostActivityBetweenDates(
      @Param("startDate") Instant startDate, @Param("endDate") Instant endDate);

  @Query("SELECT COUNT(u) FROM User u WHERE u.createdAt >= :startDate AND u.createdAt < :endDate")
  Long countUsersCreatedBetweenDates(
      @Param("startDate") Instant startDate, @Param("endDate") Instant endDate);

  @Query("SELECT COUNT(DISTINCT u) FROM User u JOIN u.role r WHERE r.name = :roleName")
  Long countByRoleName(@Param("roleName") String roleName);

  default Long countAthletes() {
    return countByRoleName("ATHLETE");
  }

  default Long countCompanies() {
    return countByRoleName("COMPANY");
  }
}
