package com.weunite.api.common.exception;

/** Too many attempts in a short time: HTTP 429. */
public class TooManyRequestsException extends BaseException {

  private final long retryAfterSeconds;

  public TooManyRequestsException(String message, long retryAfterSeconds) {
    super(message, "TOO_MANY_REQUESTS_EXCEPTION");
    this.retryAfterSeconds = retryAfterSeconds;
  }

  public long getRetryAfterSeconds() {
    return retryAfterSeconds;
  }
}
