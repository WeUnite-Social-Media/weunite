package com.weunite.api.common.config;

import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.jwk.JWKSet;
import com.nimbusds.jose.jwk.RSAKey;
import com.nimbusds.jose.jwk.source.ImmutableJWKSet;
import com.nimbusds.jose.jwk.source.JWKSource;
import com.nimbusds.jose.proc.SecurityContext;
import com.weunite.api.common.security.service.AccountStatusValidator;
import java.nio.charset.StandardCharsets;
import java.security.KeyFactory;
import java.security.NoSuchAlgorithmException;
import java.security.interfaces.RSAPrivateKey;
import java.security.interfaces.RSAPublicKey;
import java.security.spec.InvalidKeySpecException;
import java.security.spec.PKCS8EncodedKeySpec;
import java.security.spec.X509EncodedKeySpec;
import java.util.Base64;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.oauth2.core.DelegatingOAuth2TokenValidator;
import org.springframework.security.oauth2.jose.jws.SignatureAlgorithm;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtValidators;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.security.oauth2.jwt.NimbusJwtEncoder;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter;

@Configuration
public class JwtConfig {

  @Value("${jwt.public.key}")
  private String jwtPublicKeyBase64Env;

  @Value("${jwt.private.key}")
  private String jwtPrivateKeyBase64Env;

  private RSAPublicKey loadPublicKey() throws Exception {
    String publicKeyPem =
        new String(Base64.getDecoder().decode(jwtPublicKeyBase64Env), StandardCharsets.UTF_8);

    String publicKeyPemContent =
        publicKeyPem
            .replace("-----BEGIN PUBLIC KEY-----", "")
            .replace("-----END PUBLIC KEY-----", "")
            .replaceAll("\\s", "");

    byte[] encodedKeyBytes = Base64.getDecoder().decode(publicKeyPemContent);

    KeyFactory keyFactory = KeyFactory.getInstance("RSA");
    X509EncodedKeySpec keySpec = new X509EncodedKeySpec(encodedKeyBytes);
    return (RSAPublicKey) keyFactory.generatePublic(keySpec);
  }

  private RSAPrivateKey loadPrivateKey() throws Exception {
    String privateKeyPem =
        new String(Base64.getDecoder().decode(jwtPrivateKeyBase64Env), StandardCharsets.UTF_8);

    String privateKeyPemContent =
        privateKeyPem
            .replace("-----BEGIN PRIVATE KEY-----", "")
            .replace("-----END PRIVATE KEY-----", "")
            .replaceAll("\\s", "");

    byte[] encodedKeyBytes = Base64.getDecoder().decode(privateKeyPemContent);

    KeyFactory keyFactory = KeyFactory.getInstance("RSA");
    PKCS8EncodedKeySpec keySpec = new PKCS8EncodedKeySpec(encodedKeyBytes);
    return (RSAPrivateKey) keyFactory.generatePrivate(keySpec);
  }

  @Bean
  public RSAPublicKey rsaPublicKey() throws Exception {
    return loadPublicKey();
  }

  @Bean
  public RSAPrivateKey rsaPrivateKey() throws Exception {
    return loadPrivateKey();
  }

  @Bean
  public JwtEncoder jwtEncoder(RSAPublicKey publicKey, RSAPrivateKey privateKey) {
    RSAKey rsaKey =
        new RSAKey.Builder(publicKey).privateKey(privateKey).algorithm(JWSAlgorithm.RS256).build();
    JWKSet jwkSet = new JWKSet(rsaKey);
    JWKSource<SecurityContext> jwkSource = new ImmutableJWKSet<>(jwkSet);
    return new NimbusJwtEncoder(jwkSource);
  }

  @Bean
  public JwtDecoder jwtDecoder(
      RSAPublicKey publicKey, AccountStatusValidator accountStatusValidator)
      throws NoSuchAlgorithmException, InvalidKeySpecException {
    NimbusJwtDecoder decoder =
        NimbusJwtDecoder.withPublicKey(publicKey)
            .signatureAlgorithm(SignatureAlgorithm.RS256)
            .build();
    // Signature + expiry + issuer (what JwtService issues), then the user must not be banned,
    // suspended or deleted.
    decoder.setJwtValidator(
        new DelegatingOAuth2TokenValidator<>(
            JwtValidators.createDefaultWithIssuer("weunite"), accountStatusValidator));
    return decoder;
  }

  @Bean
  public JwtAuthenticationConverter jwtAuthenticationConverter() {
    return new JwtAuthenticationConverter();
  }
}
