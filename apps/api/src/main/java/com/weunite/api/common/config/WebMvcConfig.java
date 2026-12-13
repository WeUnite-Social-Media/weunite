package com.weunite.api.common.config;

import com.weunite.api.common.storage.service.LocalMediaStorage;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.ResourceHandlerRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

@Configuration
public class WebMvcConfig implements WebMvcConfigurer {

  private final LocalMediaStorage localMediaStorage;

  public WebMvcConfig(LocalMediaStorage localMediaStorage) {
    this.localMediaStorage = localMediaStorage;
  }

  @Override
  public void addResourceHandlers(ResourceHandlerRegistry registry) {
    String location = localMediaStorage.root().toUri().toString();
    if (!location.endsWith("/")) {
      location = location + "/";
    }
    registry.addResourceHandler("/uploads/**").addResourceLocations(location);
  }
}
