package com.weunite.api.common.storage.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.nio.file.Files;
import java.nio.file.Path;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.mock.web.MockMultipartFile;

class LocalMediaStorageTest {

  @TempDir Path tempDir;

  @Test
  void storesTheFileUnderAGeneratedNameAndReturnsARelativePath() throws Exception {
    LocalMediaStorage storage = new LocalMediaStorage(tempDir.toString(), "");
    byte[] bytes = {1, 2, 3, 4};

    String relative =
        storage.store("posts/7", new MockMultipartFile("file", "meu foto.PNG", "image/png", bytes));

    assertTrue(relative.matches("/uploads/posts/7/[0-9a-f-]{36}\\.png"), relative);
    Path saved = tempDir.resolve(relative.substring(LocalMediaStorage.URL_PREFIX.length()));
    assertTrue(Files.exists(saved));
    assertEquals(4, Files.readAllBytes(saved).length);
  }

  @Test
  void neverTakesTheExtensionFromTheClientFileName() {
    LocalMediaStorage storage = new LocalMediaStorage(tempDir.toString(), "");

    String html =
        storage.store(
            "chat/1/2",
            new MockMultipartFile("file", "x.html", "text/html", "<script>".getBytes()));
    String svg =
        storage.store(
            "chat/1/2",
            new MockMultipartFile("file", "x.svg", "image/svg+xml", "<svg/>".getBytes()));
    String unknown =
        storage.store("chat/1/2", new MockMultipartFile("file", "x.png", null, new byte[] {1}));

    assertTrue(html.endsWith(".bin"), html);
    assertTrue(svg.endsWith(".bin"), svg);
    assertTrue(unknown.endsWith(".bin"), unknown);
  }

  @Test
  void keepsTheFileInsideTheMediaFolderEvenWithAHostileFolderName() {
    LocalMediaStorage storage = new LocalMediaStorage(tempDir.toString(), "");

    String relative =
        storage.store(
            "profile/../../etc/passwd",
            new MockMultipartFile("file", "a.png", "image/png", new byte[] {1}));

    Path saved = tempDir.resolve(relative.substring(LocalMediaStorage.URL_PREFIX.length()));
    assertTrue(saved.normalize().startsWith(tempDir.toAbsolutePath().normalize()));
    assertTrue(Files.exists(saved));
    assertTrue(relative.startsWith("/uploads/profile/"), relative);
  }

  @Test
  void buildsThePublicUrlFromTheConfiguredBaseUrl() {
    LocalMediaStorage storage =
        new LocalMediaStorage(tempDir.toString(), "http://127.0.0.1:18080/");

    assertEquals(
        "http://127.0.0.1:18080/uploads/posts/1/a.png",
        storage.toPublicUrl("/uploads/posts/1/a.png"));
  }

  @Test
  void fallsBackToTheRelativePathOutsideARequest() {
    LocalMediaStorage storage = new LocalMediaStorage(tempDir.toString(), "");

    assertEquals("/uploads/posts/1/a.png", storage.toPublicUrl("/uploads/posts/1/a.png"));
  }
}
