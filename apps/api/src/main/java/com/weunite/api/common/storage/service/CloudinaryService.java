package com.weunite.api.common.storage.service;

import com.cloudinary.Cloudinary;
import com.cloudinary.Transformation;
import com.weunite.api.common.config.CloudinaryImageProperties;
import java.io.IOException;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

@Service
public class CloudinaryService {

  private final Cloudinary cloudinary;
  private final CloudinaryImageProperties imageProperties;
  private final LocalMediaStorage localStorage;
  private final boolean localMode;

  public CloudinaryService(
      Cloudinary cloudinary,
      CloudinaryImageProperties imageProperties,
      LocalMediaStorage localStorage,
      @Value("${cloudinary.url:}") String cloudinaryUrl,
      @Value("${app.media.storage:auto}") String storageMode) {
    this.cloudinary = cloudinary;
    this.imageProperties = imageProperties;
    this.localStorage = localStorage;
    this.localMode = isLocalMode(cloudinaryUrl, storageMode);
  }

  /**
   * Usa o disco quando pedido ({@code local}) ou, no modo {@code auto}, quando o Cloudinary nao foi
   * configurado de verdade (URL vazia ou o valor de exemplo do .env.example).
   */
  static boolean isLocalMode(String cloudinaryUrl, String storageMode) {
    String mode = storageMode == null ? "auto" : storageMode.trim().toLowerCase();
    if (mode.equals("local")) {
      return true;
    }
    if (mode.equals("cloudinary")) {
      return false;
    }
    String url = cloudinaryUrl == null ? "" : cloudinaryUrl.trim();
    return url.isEmpty() || url.contains("api_key:api_secret@cloud_name");
  }

  public String uploadPost(MultipartFile file, Long userId) {
    if (localMode) {
      return localPublicUrl("posts/" + userId, file);
    }
    try {
      if (isVideo(file)) {
        Map<?, ?> uploadResult =
            cloudinary
                .uploader()
                .upload(
                    file.getBytes(),
                    Map.of(
                        "folder",
                        "posts/" + userId,
                        "tags",
                        "post, user_content, video",
                        "resource_type",
                        "video"));

        return (String) uploadResult.get("secure_url");
      }

      // Primeiro, fazemos upload temporário para analisar dimensões
      Map<?, ?> tempUpload =
          cloudinary.uploader().upload(file.getBytes(), Map.of("resource_type", "auto"));

      int originalWidth = (Integer) tempUpload.get("width");
      int originalHeight = (Integer) tempUpload.get("height");
      String publicId = (String) tempUpload.get("public_id");

      // Calcula a proporção da imagem
      double aspectRatio = (double) originalWidth / originalHeight;

      Transformation transformation;
      String tags;

      // Aplica estratégias baseadas na orientação
      if (aspectRatio > 1.0) {
        // IMAGEM HORIZONTAL - usa dimensões completas
        transformation =
            new Transformation()
                .width(imageProperties.getPost().getWidth()) // 1280px
                .height(imageProperties.getPost().getHeight()) // 720px
                .crop("limit") // Mantém proporção
                .quality("auto:best")
                .fetchFormat("auto");
        tags = "post, user_content, horizontal";
      } else {
        // IMAGEM VERTICAL - usa limites reduzidos
        transformation =
            new Transformation()
                .width(imageProperties.getPost().getVerticalMaxWidth()) // 720px
                .height(imageProperties.getPost().getVerticalMaxHeight()) // 960px
                .crop("limit") // Mantém proporção
                .quality("auto:best")
                .fetchFormat("auto");
        tags = "post, user_content, vertical";
      }

      // Remove imagem temporária
      cloudinary.uploader().destroy(publicId, Map.of());

      // Faz upload final com transformação correta
      Map<String, Object> options =
          Map.of(
              "folder",
              "posts/" + userId,
              "tags",
              tags,
              "transformation",
              transformation,
              "resource_type",
              "auto");

      Map<?, ?> uploadResult = cloudinary.uploader().upload(file.getBytes(), options);
      return (String) uploadResult.get("secure_url");

    } catch (IOException e) {
      throw new RuntimeException("Erro ao fazer upload da imagem do post", e);
    }
  }

  public String uploadProfileImg(MultipartFile file, String username) {
    if (localMode) {
      return localPublicUrl("profile/" + username, file);
    }

    int profileHeight = imageProperties.getProfile().getHeight();

    // Imagem de perfil será exibida como uma bolinha (circular) no frontend
    Transformation transformation =
        new Transformation()
            .width(profileHeight)
            .height(profileHeight)
            .crop("fill")
            .gravity("face")
            .quality("auto")
            .fetchFormat("auto");

    Map<String, Object> options =
        Map.of(
            "folder",
            "profile/" + username,
            "tags",
            "profile, img, circular",
            "transformation",
            transformation,
            "resource_type",
            "auto");

    try {
      Map<?, ?> uploadResult = cloudinary.uploader().upload(file.getBytes(), options);
      return (String) uploadResult.get("secure_url");
    } catch (IOException e) {
      throw new RuntimeException("Erro ao fazer upload da imagem de perfil", e);
    }
  }

  public String uploadBannerImg(MultipartFile file, String username) {
    if (localMode) {
      return localPublicUrl("banner/" + username, file);
    }

    Transformation transformation =
        new Transformation()
            .height(imageProperties.getBanner().getHeight())
            .crop("fill")
            .gravity("center")
            .quality("auto")
            .fetchFormat("auto");

    Map<String, Object> options =
        Map.of(
            "folder",
            "banner/" + username,
            "tags",
            "profile, img, banner",
            "transformation",
            transformation,
            "resource_type",
            "auto");

    try {
      Map<?, ?> uploadResult = cloudinary.uploader().upload(file.getBytes(), options);
      return (String) uploadResult.get("secure_url");
    } catch (IOException e) {
      throw new RuntimeException("Erro ao fazer upload da imagem de banner", e);
    }
  }

  public String uploadChatAttachment(MultipartFile file, Long conversationId, Long senderId) {
    if (localMode) {
      // O chat monta a URL com o endereco da API no navegador, por isso devolve o caminho relativo.
      return localStorage.store("chat/" + conversationId + "/" + senderId, file);
    }
    Map<String, Object> options =
        Map.of(
            "folder",
            "chat/" + conversationId + "/" + senderId,
            "tags",
            "chat,attachment",
            "resource_type",
            "auto");

    try {
      Map<?, ?> uploadResult = cloudinary.uploader().upload(file.getBytes(), options);
      return (String) uploadResult.get("secure_url");
    } catch (IOException e) {
      throw new RuntimeException("Erro ao fazer upload do anexo do chat", e);
    }
  }

  private String localPublicUrl(String folder, MultipartFile file) {
    return localStorage.toPublicUrl(localStorage.store(folder, file));
  }

  /** Get image URL with custom height while maintaining aspect ratio */
  public String getImageWithHeight(String publicId, int height) {
    return cloudinary
        .url()
        .transformation(
            new Transformation().height(height).crop("limit").quality("auto").fetchFormat("auto"))
        .generate(publicId);
  }

  /** Get the configured height values for different image types */
  public CloudinaryImageProperties getImageProperties() {
    return imageProperties;
  }

  private boolean isVideo(MultipartFile file) {
    String contentType = file.getContentType();
    return contentType != null && contentType.startsWith("video/");
  }
}
