package com.weunite.api.common.security.service;

import java.util.Collection;
import java.util.Locale;
import java.util.Map;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.context.request.RequestAttributes;
import org.springframework.web.context.request.RequestContextHolder;

/**
 * Who may see a user's e-mail address in an API response.
 *
 * <p>The e-mail is personal data and the same {@code UserDTO} is embedded in public responses
 * (profile, search, post/comment authors, follower lists...). It is only written for the user
 * themself, for admins, and for the few flows that explicitly disclose it for the current request
 * (the login response; a club reading its own opportunity's applicants).
 */
public final class EmailDisclosure {

  private static final String REQUEST_ATTRIBUTE = EmailDisclosure.class.getName() + ".ALLOW";

  private EmailDisclosure() {}

  /** Lets every user e-mail in the current request's response through. */
  public static void allowForCurrentRequest() {
    RequestAttributes attributes = RequestContextHolder.getRequestAttributes();
    if (attributes != null) {
      attributes.setAttribute(REQUEST_ATTRIBUTE, Boolean.TRUE, RequestAttributes.SCOPE_REQUEST);
    }
  }

  /** Whether the e-mail of user [userId] may be written in the current response. */
  public static boolean mayShow(String userId) {
    RequestAttributes attributes = RequestContextHolder.getRequestAttributes();
    if (attributes != null
        && Boolean.TRUE.equals(
            attributes.getAttribute(REQUEST_ATTRIBUTE, RequestAttributes.SCOPE_REQUEST))) {
      return true;
    }

    Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
    if (authentication == null
        || !authentication.isAuthenticated()
        || !(authentication.getPrincipal() instanceof Jwt jwt)) {
      return false;
    }

    Object id = jwt.getClaim("id");
    if (id != null && userId != null && id.toString().equals(userId)) {
      return true;
    }

    return hasAdminRole(jwt.getClaim("role"));
  }

  private static boolean hasAdminRole(Object roleClaim) {
    if (roleClaim instanceof Collection<?> roles) {
      return roles.stream().anyMatch(EmailDisclosure::isAdmin);
    }
    return isAdmin(roleClaim);
  }

  private static boolean isAdmin(Object roleEntry) {
    if (roleEntry instanceof Map<?, ?> roleMap) {
      Object name = roleMap.get("name");
      return name != null && "ADMIN".equalsIgnoreCase(name.toString());
    }
    return roleEntry instanceof String name && "ADMIN".equals(name.toUpperCase(Locale.ROOT));
  }
}
