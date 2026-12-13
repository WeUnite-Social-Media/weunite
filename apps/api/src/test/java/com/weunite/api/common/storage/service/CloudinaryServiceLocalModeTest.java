package com.weunite.api.common.storage.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verifyNoInteractions;

import com.cloudinary.Cloudinary;
import com.weunite.api.common.config.CloudinaryImageProperties;
import java.nio.file.Files;
import java.nio.file.Path;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.mock.web.MockMultipartFile;

class CloudinaryServiceLocalModeTest {

  private static final String PLACEHOLDER = "cloudinary://api_key:api_secret@cloud_name";

  @TempDir Path tempDir;

  @Test
  void autoModeUsesTheDiskWhenTheCloudinaryUrlIsAPlaceholderOrEmpty() {
    assertTrue(CloudinaryService.isLocalMode(PLACEHOLDER, "auto"));
    assertTrue(CloudinaryService.isLocalMode("", "auto"));
    assertTrue(CloudinaryService.isLocalMode(null, null));
  }

  @Test
  void autoModeKeepsCloudinaryWhenTheUrlLooksReal() {
    assertFalse(CloudinaryService.isLocalMode("cloudinary://123:abc@my-cloud", "auto"));
  }

  @Test
  void theModeCanBeForcedEitherWay() {
    assertTrue(CloudinaryService.isLocalMode("cloudinary://123:abc@my-cloud", "local"));
    assertFalse(CloudinaryService.isLocalMode(PLACEHOLDER, "cloudinary"));
  }

  @Test
  void localModeStoresPostsProfilesBannersAndChatFilesOnDiskWithoutCallingCloudinary() {
    Cloudinary cloudinary = mock(Cloudinary.class);
    LocalMediaStorage storage =
        new LocalMediaStorage(tempDir.toString(), "http://127.0.0.1:18080");
    CloudinaryService service =
        new CloudinaryService(
            cloudinary, new CloudinaryImageProperties(), storage, PLACEHOLDER, "auto");
    MockMultipartFile image = new MockMultipartFile("file", "a.png", "image/png", new byte[] {1});
    MockMultipartFile video = new MockMultipartFile("file", "a.mp4", "video/mp4", new byte[] {2});

    String post = service.uploadPost(video, 5L);
    String profile = service.uploadProfileImg(image, "marcus");
    String banner = service.uploadBannerImg(image, "marcus");
    String chat = service.uploadChatAttachment(image, 3L, 5L);

    assertTrue(
        post.matches("http://127\\.0\\.0\\.1:18080/uploads/posts/5/[0-9a-f-]{36}\\.mp4"), post);
    assertTrue(profile.startsWith("http://127.0.0.1:18080/uploads/profile/marcus/"), profile);
    assertTrue(banner.startsWith("http://127.0.0.1:18080/uploads/banner/marcus/"), banner);
    assertTrue(chat.matches("/uploads/chat/3/5/[0-9a-f-]{36}\\.png"), chat);
    assertTrue(Files.isDirectory(tempDir.resolve("posts/5")));
    assertEquals(1, tempDir.resolve("posts/5").toFile().list().length);
    verifyNoInteractions(cloudinary);
  }
}
