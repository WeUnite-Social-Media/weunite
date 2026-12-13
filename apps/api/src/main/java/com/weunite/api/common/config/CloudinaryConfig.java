package com.weunite.api.common.config;

import com.cloudinary.Cloudinary;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class CloudinaryConfig {

  @Value("${cloudinary.url:}")
  private String cloudinaryUrl;

  @Bean
  public Cloudinary cloudinary() {
    if (cloudinaryUrl == null || cloudinaryUrl.isBlank()) {
      // Sem URL o cliente nao e usado: as midias vao para o disco (LocalMediaStorage).
      return new Cloudinary(Map.of());
    }
    return new Cloudinary(cloudinaryUrl);
  }
}
