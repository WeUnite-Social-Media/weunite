package com.weunite.api.support;

import jakarta.persistence.EntityManager;
import java.util.function.Supplier;
import org.hibernate.SessionFactory;
import org.hibernate.stat.Statistics;

/**
 * Counts the SQL statements Hibernate prepares while a block runs, to prove (and keep fixed) N+1
 * problems. Requires {@code hibernate.generate_statistics=true} on the test.
 */
public final class QueryCounter {

  private QueryCounter() {}

  /** Flushes and clears the persistence context so the block starts from a cold session. */
  public static <T> Measured<T> measure(EntityManager entityManager, Supplier<T> block) {
    entityManager.flush();
    entityManager.clear();
    Statistics statistics =
        entityManager.getEntityManagerFactory().unwrap(SessionFactory.class).getStatistics();
    statistics.clear();
    T result = block.get();
    return new Measured<>(result, statistics.getPrepareStatementCount());
  }

  public record Measured<T>(T result, long queries) {}
}
