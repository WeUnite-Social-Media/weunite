package com.weunite.api.users.dto;

import com.fasterxml.jackson.core.JsonGenerator;
import com.fasterxml.jackson.databind.JsonSerializer;
import com.fasterxml.jackson.databind.SerializerProvider;
import com.weunite.api.common.security.service.EmailDisclosure;
import java.io.IOException;

/**
 * Writes {@link UserDTO#email()} only when {@link EmailDisclosure} allows it; otherwise an empty
 * string. The key stays (as a string) so web and mobile, which read it as a required string, keep
 * parsing every response.
 */
public class UserEmailSerializer extends JsonSerializer<String> {

  @Override
  public void serialize(String email, JsonGenerator generator, SerializerProvider serializers)
      throws IOException {
    String userId = generator.currentValue() instanceof UserDTO user ? user.id() : null;
    generator.writeString(EmailDisclosure.mayShow(userId) ? email : "");
  }
}
