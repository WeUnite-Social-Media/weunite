package com.weunite.api.users.controller;

import com.weunite.api.common.response.ResponseDTO;
import com.weunite.api.common.security.service.AuthenticatedUserService;
import com.weunite.api.users.dto.UpdateUserRequestDTO;
import com.weunite.api.users.dto.UserDTO;
import com.weunite.api.users.service.UserService;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/user")
@Validated
public class UserController {

  private final UserService userService;
  private final AuthenticatedUserService authenticatedUserService;

  public UserController(
      UserService userService, AuthenticatedUserService authenticatedUserService) {
    this.userService = userService;
    this.authenticatedUserService = authenticatedUserService;
  }

  @GetMapping("/username/{username}")
  public ResponseEntity<ResponseDTO<UserDTO>> getUser(
      @AuthenticationPrincipal Jwt jwt, @PathVariable String username) {
    ResponseDTO<UserDTO> userDTO = userService.getUser(username);
    return ResponseEntity.ok(hidePrivateFields(jwt, userDTO));
  }

  @GetMapping("/id/{id}")
  public ResponseEntity<ResponseDTO<UserDTO>> getUserById(
      @AuthenticationPrincipal Jwt jwt, @PathVariable Long id) {
    ResponseDTO<UserDTO> userDTO = userService.getUser(id);
    return ResponseEntity.ok(hidePrivateFields(jwt, userDTO));
  }

  @DeleteMapping("/delete/{username}")
  public ResponseEntity<ResponseDTO<UserDTO>> deleteUser(
      @AuthenticationPrincipal Jwt jwt, @PathVariable String username) {
    String authenticatedUsername = authenticatedUserService.requireMatchingUsername(jwt, username);
    ResponseDTO<UserDTO> userDTO = userService.deleteUser(authenticatedUsername);
    return ResponseEntity.ok(userDTO);
  }

  @DeleteMapping("/banner/delete/{username}")
  public ResponseEntity<ResponseDTO<UserDTO>> deleteBanner(
      @AuthenticationPrincipal Jwt jwt, @PathVariable String username) {
    String authenticatedUsername = authenticatedUserService.requireMatchingUsername(jwt, username);
    ResponseDTO<UserDTO> userDTO = userService.deleteBanner(authenticatedUsername);
    return ResponseEntity.ok(userDTO);
  }

  @PutMapping("/update/{username}")
  public ResponseEntity<ResponseDTO<UserDTO>> updateUser(
      @AuthenticationPrincipal Jwt jwt,
      @PathVariable String username,
      @RequestPart(value = "user") @Valid UpdateUserRequestDTO requestDTO,
      @RequestPart(value = "profileImage", required = false) MultipartFile profileImage,
      @RequestPart(value = "bannerImage", required = false) MultipartFile bannerImage) {
    String authenticatedUsername = authenticatedUserService.requireMatchingUsername(jwt, username);
    ResponseDTO<UserDTO> userDTO =
        userService.updateUser(requestDTO, authenticatedUsername, profileImage, bannerImage);
    return ResponseEntity.ok(userDTO);
  }

  @GetMapping("/search")
  public ResponseEntity<ResponseDTO<List<UserDTO>>> searchUsers(
      @AuthenticationPrincipal Jwt jwt, @RequestParam String query) {
    ResponseDTO<List<UserDTO>> response = userService.searchUsers(query);
    if (response == null || response.data() == null) {
      return ResponseEntity.ok(response);
    }

    Long viewerId = authenticatedUserService.getUserIdOrNull(jwt);
    List<UserDTO> users = response.data().stream().map(user -> forViewer(viewerId, user)).toList();
    return ResponseEntity.ok(new ResponseDTO<>(response.message(), users));
  }

  // These lookups are public, so only the account owner gets the e-mail address back. The field
  // stays in the payload (as an empty string) because the mobile client requires it.
  private ResponseDTO<UserDTO> hidePrivateFields(Jwt jwt, ResponseDTO<UserDTO> response) {
    if (response == null || response.data() == null) {
      return response;
    }

    Long viewerId = authenticatedUserService.getUserIdOrNull(jwt);
    return new ResponseDTO<>(response.message(), forViewer(viewerId, response.data()));
  }

  private static UserDTO forViewer(Long viewerId, UserDTO user) {
    if (viewerId != null && String.valueOf(viewerId).equals(user.id())) {
      return user;
    }

    return new UserDTO(
        user.id(),
        user.name(),
        user.username(),
        user.role(),
        user.profileMode(),
        user.bio(),
        "",
        user.profileImg(),
        user.bannerImg(),
        user.isPrivate(),
        user.createdAt(),
        user.updatedAt(),
        user.cnpj(),
        user.height(),
        user.weight(),
        user.footDomain(),
        user.position(),
        user.birthDate(),
        user.skills(),
        user.athleteSkills(),
        user.professionalSkills());
  }
}
