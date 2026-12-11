package com.weunite.api.users.controller;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.weunite.api.common.response.ResponseDTO;
import com.weunite.api.common.security.service.AuthenticatedUserService;
import com.weunite.api.users.dto.UpdateUserRequestDTO;
import com.weunite.api.users.dto.UserDTO;
import java.util.List;
import com.weunite.api.users.service.UserService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.ResponseEntity;
import org.springframework.security.oauth2.jwt.Jwt;

@ExtendWith(MockitoExtension.class)
class UserControllerTest {

  @Mock private UserService userService;
  @Mock private AuthenticatedUserService authenticatedUserService;

  @InjectMocks private UserController userController;

  private static UserDTO userWithEmail(String id, String email) {
    return new UserDTO(
        id, "Maria Silva", "maria", "ATHLETE", null, "bio", email, null, null, false, null, null,
        null, 1.7, 60.0, "RIGHT", "GK", null, null, null, null);
  }

  @Test
  @DisplayName("Should hide the e-mail of other users from anonymous callers")
  void getUserHidesEmailFromAnonymousCallers() {
    when(userService.getUser("maria"))
        .thenReturn(new ResponseDTO<>("ok", userWithEmail("7", "maria@example.com")));
    when(authenticatedUserService.getUserIdOrNull(null)).thenReturn(null);

    UserDTO result = userController.getUser(null, "maria").getBody().data();

    assertEquals("", result.email());
    assertEquals("maria", result.username());
    assertEquals(Double.valueOf(1.7), result.height());
  }

  @Test
  @DisplayName("Should hide the e-mail of other users from authenticated callers")
  void getUserByIdHidesEmailFromOtherUsers() {
    Jwt jwt = mock(Jwt.class);
    when(userService.getUser(7L))
        .thenReturn(new ResponseDTO<>("ok", userWithEmail("7", "maria@example.com")));
    when(authenticatedUserService.getUserIdOrNull(jwt)).thenReturn(8L);

    UserDTO result = userController.getUserById(jwt, 7L).getBody().data();

    assertEquals("", result.email());
  }

  @Test
  @DisplayName("Should keep the e-mail when users look at their own profile")
  void getUserKeepsEmailForOwner() {
    Jwt jwt = mock(Jwt.class);
    when(userService.getUser("maria"))
        .thenReturn(new ResponseDTO<>("ok", userWithEmail("7", "maria@example.com")));
    when(authenticatedUserService.getUserIdOrNull(jwt)).thenReturn(7L);

    UserDTO result = userController.getUser(jwt, "maria").getBody().data();

    assertEquals("maria@example.com", result.email());
  }

  @Test
  @DisplayName("Should hide e-mails in search results except for the caller")
  void searchUsersHidesEmailsExceptForCaller() {
    Jwt jwt = mock(Jwt.class);
    when(userService.searchUsers("ma"))
        .thenReturn(
            new ResponseDTO<>(
                "ok",
                List.of(
                    userWithEmail("7", "maria@example.com"),
                    userWithEmail("8", "marcos@example.com"))));
    when(authenticatedUserService.getUserIdOrNull(jwt)).thenReturn(7L);

    List<UserDTO> result = userController.searchUsers(jwt, "ma").getBody().data();

    assertEquals("maria@example.com", result.get(0).email());
    assertEquals("", result.get(1).email());
  }

  @Test
  @DisplayName("Should use the authenticated username for profile updates")
  void updateUserUsesAuthenticatedUsername() {
    Jwt jwt = mock(Jwt.class);
    UpdateUserRequestDTO request = mock(UpdateUserRequestDTO.class);
    ResponseDTO<UserDTO> expected = new ResponseDTO<>("ok", null);

    when(authenticatedUserService.requireMatchingUsername(jwt, "current")).thenReturn("current");
    when(userService.updateUser(request, "current", null, null)).thenReturn(expected);

    ResponseEntity<ResponseDTO<UserDTO>> result =
        userController.updateUser(jwt, "current", request, null, null);

    assertSame(expected, result.getBody());
    verify(userService).updateUser(request, "current", null, null);
  }

  @Test
  @DisplayName("Should use the authenticated username for account deletion")
  void deleteUserUsesAuthenticatedUsername() {
    Jwt jwt = mock(Jwt.class);
    ResponseDTO<UserDTO> expected = new ResponseDTO<>("ok", null);

    when(authenticatedUserService.requireMatchingUsername(jwt, "current")).thenReturn("current");
    when(userService.deleteUser("current")).thenReturn(expected);

    ResponseEntity<ResponseDTO<UserDTO>> result = userController.deleteUser(jwt, "current");

    assertSame(expected, result.getBody());
    verify(userService).deleteUser("current");
  }

  @Test
  @DisplayName("Should use the authenticated username for banner deletion")
  void deleteBannerUsesAuthenticatedUsername() {
    Jwt jwt = mock(Jwt.class);
    ResponseDTO<UserDTO> expected = new ResponseDTO<>("ok", null);

    when(authenticatedUserService.requireMatchingUsername(jwt, "current")).thenReturn("current");
    when(userService.deleteBanner("current")).thenReturn(expected);

    ResponseEntity<ResponseDTO<UserDTO>> result = userController.deleteBanner(jwt, "current");

    assertSame(expected, result.getBody());
    verify(userService).deleteBanner("current");
  }
}
