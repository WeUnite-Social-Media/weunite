package com.weunite.api.common.storage.service;

import jakarta.annotation.PostConstruct;
import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.servlet.support.ServletUriComponentsBuilder;

/**
 * Guarda as midias em disco quando o Cloudinary nao esta configurado (por exemplo no app desktop).
 *
 * <p>O nome do arquivo e sempre um UUID e a extensao vem de uma lista fixa de tipos, nunca do nome
 * enviado pelo cliente. Assim um HTML ou SVG enviado nao vira uma pagina servida pela API.
 */
@Component
public class LocalMediaStorage {

  private static final Logger logger = LoggerFactory.getLogger(LocalMediaStorage.class);

  /** Prefixo publico servido por {@code WebMvcConfig}. */
  public static final String URL_PREFIX = "/uploads/";

  private static final Map<String, String> EXTENSIONS =
      Map.ofEntries(
          Map.entry("image/jpeg", "jpg"),
          Map.entry("image/png", "png"),
          Map.entry("image/webp", "webp"),
          Map.entry("image/gif", "gif"),
          Map.entry("video/mp4", "mp4"),
          Map.entry("video/webm", "webm"),
          Map.entry("video/quicktime", "mov"),
          Map.entry("audio/mpeg", "mp3"),
          Map.entry("audio/wav", "wav"),
          Map.entry("audio/ogg", "ogg"),
          Map.entry("audio/webm", "webm"),
          Map.entry("audio/mp4", "m4a"),
          Map.entry("application/pdf", "pdf"));

  private final Path root;
  private final String publicBaseUrl;

  public LocalMediaStorage(
      @Value("${app.media.dir:uploads}") String dir,
      @Value("${app.media.public-base-url:}") String publicBaseUrl) {
    this.root = Path.of(dir).toAbsolutePath().normalize();
    this.publicBaseUrl = publicBaseUrl == null ? "" : publicBaseUrl.trim();
  }

  @PostConstruct
  void ensureRootExists() {
    try {
      Files.createDirectories(root);
    } catch (IOException e) {
      logger.warn("Nao foi possivel criar a pasta de midias {}", root, e);
    }
  }

  public Path root() {
    return root;
  }

  /** Salva o arquivo e devolve o caminho relativo, por exemplo {@code /uploads/posts/1/x.png}. */
  public String store(String folder, MultipartFile file) {
    String safeFolder = sanitizeFolder(folder);
    String extension = extensionFor(file.getContentType());
    Path target = root.resolve(safeFolder).resolve(UUID.randomUUID() + "." + extension).normalize();
    if (!target.startsWith(root)) {
      throw new IllegalArgumentException("Pasta de destino invalida");
    }
    try {
      Files.createDirectories(target.getParent());
      try (InputStream in = file.getInputStream()) {
        Files.copy(in, target);
      }
    } catch (IOException e) {
      throw new UncheckedIOException("Erro ao salvar a midia em disco", e);
    }
    return URL_PREFIX + safeFolder + "/" + target.getFileName();
  }

  /**
   * Monta a URL absoluta que o navegador consegue abrir. Usa a URL publica configurada ou, sem ela,
   * o endereco pelo qual a requisicao atual chegou na API.
   */
  public String toPublicUrl(String relativePath) {
    String base = publicBaseUrl;
    if (base.isEmpty() && RequestContextHolder.getRequestAttributes() != null) {
      base = ServletUriComponentsBuilder.fromCurrentContextPath().build().toUriString();
    }
    if (base.endsWith("/")) {
      base = base.substring(0, base.length() - 1);
    }
    return base + relativePath;
  }

  static String extensionFor(String contentType) {
    if (contentType == null) {
      return "bin";
    }
    String normalized = contentType.toLowerCase(Locale.ROOT);
    int parameters = normalized.indexOf(';');
    if (parameters >= 0) {
      normalized = normalized.substring(0, parameters);
    }
    return EXTENSIONS.getOrDefault(normalized.trim(), "bin");
  }

  static String sanitizeFolder(String folder) {
    List<String> parts = new ArrayList<>();
    if (folder != null) {
      for (String part : folder.split("/")) {
        String clean = part.replaceAll("[^A-Za-z0-9_-]", "_");
        if (!clean.isBlank()) {
          parts.add(clean);
        }
      }
    }
    return parts.isEmpty() ? "misc" : String.join("/", parts);
  }
}
