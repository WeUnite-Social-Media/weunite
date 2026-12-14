package com.weunite.api.common.exception;

/** The caller is known (or anonymous) but not allowed to see this resource: HTTP 403. */
public class ForbiddenException extends BaseException {
  public ForbiddenException(String message) {
    super(message, "FORBIDDEN_EXCEPTION");
  }
}
