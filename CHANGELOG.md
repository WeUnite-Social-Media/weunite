# Changelog — WeUnite

Cada versão é um patch. Cada patch lista as atualizações específicas, a branch onde
elas foram feitas e como foram verificadas. O app desktop (`.exe`) leva a versão do
último patch. Datas no fuso de São Paulo.

> **Verificação.** Web: `typecheck`, `lint`, testes (Vitest), `build` e `pnpm audit`
> rodados em ambiente limpo. API: sem erro de sintaxe e sem import faltando
> (checagem por script), mas **o Maven não roda no ambiente do Claude**; a suíte
> completa (`.\mvnw.cmd test` em `apps\api`) precisa ser rodada na máquina do projeto.
> Mobile (Flutter): nada compilado aqui, ver "Pendências".

---

## 1.0.16 — 2026-12-14

**Mobile: vagas para profissionais e gestão de oportunidades pela empresa** · branch `feat/mobile-opportunities-parity`

O mobile só listava peneiras (o app nunca enviava `type`, e a API assume `TRYOUT`) e a
empresa só conseguia criar. Agora o mobile faz o mesmo que a web e o `.exe`:
- **Abas Peneiras / Vagas** na tela de Oportunidades, cada uma com seu cubit
  (`OpportunitiesCubit` para `TRYOUT`, `JobOpportunitiesCubit` para `JOB`). O tipo vai em
  `GET /opportunities/get?type=` e no JSON de criação; a resposta sem `type` vale como peneira.
- **Paginação**: páginas de 20, carrega a próxima ao chegar perto do fim da lista (ou pelo
  botão "Carregar mais"); página que falha mantém a lista e avisa, e dá para tentar de novo.
  Antes só a primeira página era mostrada.
- **Empresa**: "Publicar vaga" na aba Vagas e "Criar peneira" na aba Peneiras; no detalhe da
  própria oportunidade, **Editar** (`PUT /opportunities/update/{companyId}/{id}`), **Excluir**
  (com confirmação, `DELETE /opportunities/delete/{companyId}/{id}`) e **Inscritos (N)**
  (`GET /subscriber/subscribers/{id}`, paginado, toque abre o perfil do atleta).
- Chip com o tipo (Peneira/Vaga) no detalhe; mensagem de lista vazia por aba.
- Sem mudança na API, na web nem no desktop; a versão do `.exe` segue 1.0.9.
- Testes novos/ajustados: cubit (`loadMore`, tipo), data source (tipo, paginação, PUT,
  DELETE, inscritos), modelos, cubit de inscritos, ações do dono e abas da tela. Os 7 fakes
  de `OpportunityRepository` receberam os novos métodos.
- Não feito: seletor de habilidades a partir de `/opportunities/skills` (as habilidades
  seguem como texto separado por vírgula, como já era), e o filtro por categoria da web.
- Verificação: **nada compilado nem testado aqui** (sem Flutter no ambiente do Claude); os
  arquivos `.g.dart` foram editados à mão e as chaves/parênteses conferidos por script.
  Rodar `flutter test` e `flutter build apk --debug` e testar no emulador com uma conta de
  atleta (abas, rolagem) e uma de empresa (publicar, editar, excluir, inscritos).

---

## 1.0.15 — 2026-12-13

**Mobile: aviso de vídeo com mais contraste** · branch `fix/mobile-video-placeholder-contrast`

Visto no emulador depois do 1.0.14: o aviso "Vídeo — assista no app web" ainda saía fraco
(`#737373` sobre `#F5F5F5`, ~4,2:1, em fonte fina). Agora ícone e texto usam `#525252`, o
fundo `#EDEDED` e a borda `#CFCFCF` (~6,5:1). Os tokens `AppColors` não foram alterados.
- Só o widget `_VideoPlaceholder` mudou; sem mudança no desktop, na API ou na web; a
  versão do `.exe` segue 1.0.9.
- Verificação: não compilado aqui; conferir no emulador depois de
  `flutter build apk --debug`.

---

## 1.0.14 — 2026-12-13

**Mobile: contraste do aviso de vídeo** · branch `fix/mobile-video-placeholder`

Visto no emulador depois do 1.0.12: o aviso "Vídeo — assista no app web" saía quase
invisível (cinza claro sobre fundo claro). Agora usa `AppColors.mutedForeground` no texto e
no ícone, `AppColors.muted` no fundo e uma borda `AppColors.border`.
- Sem mudança no desktop, na API ou na web; a versão do `.exe` segue 1.0.9.
- Verificação: não compilado aqui; conferir no emulador depois de
  `flutter build apk --debug`.

---

## 1.0.13 — 2026-12-13

**Mobile: testes que não compilavam e um teste preso a uma data** · branch `fix/mobile-tests`

Achados no primeiro `flutter test` do app Flutter (341 passaram, 8 falharam). Tudo anterior
a este patch; nenhuma mudança no código do app.

- O commit `f1942c5` (tela de detalhes da publicação) acrescentou `getPost` a
  `FeedRepository`, mas os 7 fakes dos testes não foram atualizados, então 7 arquivos de
  teste nem compilavam: `router_test`, `session_scoped_state_test`, `comments_cubit_test`,
  `create_post_cubit_test`, `feed_cubit_test`, `profile_posts_cubit_test` e
  `search_cubit_test`. Cada fake ganhou um `getPost` que lança `UnimplementedError`.
- `my_applications_cubit_test` usava `DateTime(2026, 12, 1)` como "prazo futuro". A data
  passou (hoje é 13/12/2026), as duas candidaturas viraram expiradas e a ordem esperada
  mudou. O prazo agora é `DateTime.now()` + 365 dias.
- Verificação: não rodado aqui. Rodar `flutter test` na máquina do projeto.

---

## 1.0.12 — 2026-12-13

**Mobile: mídia do disco local, vídeo e overflow do carrossel** · branch `fix/mobile-media-urls`

Achados no teste do app Flutter no emulador do Android Studio, contra a API do `.exe` 1.0.9
(`10.0.2.2:18080`). Login, feed, chat, perfil e oportunidades funcionam; estes três não:

- **Imagens do disco local não carregavam.** Com a API gravando em disco (1.0.9), o anexo
  de chat volta como caminho relativo (`/uploads/chat/...`) e posts, avatares e banners
  voltam absolutos com o host de quem enviou (`http://127.0.0.1:18080/...`), que no celular
  ou emulador é o próprio aparelho. Novo `resolveMediaUrl`
  (`lib/core/network/media_url.dart`) completa o caminho relativo e troca host de loopback
  pela origem da API configurada, só para caminhos `/uploads/`. URLs `https` (Cloudinary) e
  hosts não locais passam sem mudança. Aplicado nos 17 pontos de `Image.network`,
  `NetworkImage` e `AudioMessagePlayer` (feed, comentários, chat, busca, notificações,
  oportunidades e perfil). Equivale ao `resolveMediaBaseUrl` do web.
- **Post com vídeo aparecia como bloco vazio.** O mobile só desenha imagem. Agora mostra
  um aviso "Vídeo — assista no app web" para `.mp4`, `.webm` e `.mov`. Player de vídeo
  fica como pendência (exige um pacote novo).
- **`BOTTOM OVERFLOWED BY 34 PIXELS` no carrossel de sugestões** de Oportunidades: a altura
  fixa do cartão passou de 168 para 208.
- Testes novos em `test/core/network/media_url_test.dart` (8 casos).
- Sem mudança no desktop, na API ou na web; a versão do `.exe` segue 1.0.9.
- Verificação: contagem de parênteses, colchetes e chaves conferida nos 12 arquivos
  alterados. Não compilado nem testado aqui; precisa de `flutter test` e de
  `flutter build apk --debug` na máquina do projeto.

---

## 1.0.11 — 2026-12-13

**Mobile: erro de sintaxe no `post_card.dart`** · branch `fix/mobile-post-card-syntax`

Achado ao gerar o primeiro APK debug (`flutter build apk`): o app Flutter não compilava.
O commit `f1942c5` (tela de detalhes da publicação) envolveu o conteúdo do card num
`InkWell`, mas deixou um `)` sobrando no menu de três pontos e não fechou o `InkWell`.
O compilador acusava `Can't find ']' to match '['` na linha 84 e erros em cascata.

- `apps/mobile/lib/features/feed/presentation/widgets/post_card.dart`: removido o `)`
  sobrando e fechado o `InkWell`. Nenhuma mudança de comportamento.
- A indentação do bloco interno ficou como estava; `dart format` no arquivo ajusta.
- Sem mudança no desktop, na API ou na web; a versão do `.exe` segue 1.0.9.
- Verificação: contagem de `()`, `[]` e `{}` do arquivo balanceada (76/76, 7/7, 12/12).
  Não compilado aqui; falta rodar `flutter build apk --debug` na máquina do projeto.

---

## 1.0.10 — 2026-12-13

**Mobile: HTTP local liberado só no build de debug** · branch `feat/mobile-debug-cleartext`

Para testar o app Flutter no celular ou no emulador contra a API local, que fala HTTP.
O Android 9+ bloqueia tráfego HTTP puro por padrão, então o login falharia mesmo com a
URL certa.

- `apps/mobile/android/app/src/debug/AndroidManifest.xml`: `usesCleartextTraffic="true"`
  apenas no manifest de debug. O build release não muda e o `AppConfig` continua
  exigindo HTTPS/WSS fora do modo debug.
- Sem mudança no desktop, na API ou na web; a versão do `.exe` segue 1.0.9.
- Verificação: nada compilado aqui (Flutter não instala neste ambiente); precisa ser
  conferido com `flutter build apk --debug` na máquina do projeto.

---

## 1.0.9 — 2026-12-13

**Mídias em disco quando o Cloudinary não está configurado** · branch
`fix/local-media-storage`

Achado no teste manual do `.exe` 1.0.8: publicar imagem ou vídeo respondia 500
(`Must supply api_key` no log), porque o `CLOUDINARY_URL` do `.env` é o valor de exemplo.
O app desktop não deveria depender de uma conta externa para funcionar.

- Novo `LocalMediaStorage`: grava o arquivo em `app.media.dir` (padrão `uploads/`) com
  nome UUID e devolve a URL em `/uploads/...`. A extensão vem de uma lista fixa de tipos
  (jpg, png, webp, gif, mp4, webm, mov, mp3, wav, ogg, m4a, pdf); qualquer outro tipo vira
  `.bin`. HTML ou SVG enviados nunca ganham extensão servível, e as pastas são
  higienizadas contra `../`.
- `CloudinaryService` escolhe o destino em `app.media.storage` (`MEDIA_STORAGE`):
  `auto` (padrão) usa o disco quando o `CLOUDINARY_URL` está vazio ou é o valor de exemplo
  e usa o Cloudinary quando a URL é real; `local` e `cloudinary` forçam um dos dois.
  Posts, foto de perfil e banner recebem URL absoluta (a do endereço pelo qual a API foi
  chamada, ou `MEDIA_PUBLIC_BASE_URL`); anexos do chat recebem o caminho relativo, que é
  como a tela do chat monta o endereço.
- `CloudinaryConfig` e `application.properties` aceitam `CLOUDINARY_URL` ausente (antes a
  API nem subia sem ele). `WebMvcConfig` serve `/uploads/**` a partir da mesma pasta.
- Desktop: `compose.desktop.yml` ganha o volume `uploads_data` em `/app/uploads`
  (os arquivos sobrevivem a recriar o container) e o `Dockerfile` cria a pasta com o
  dono certo. A CSP do `.exe` passou a permitir imagem e vídeo vindos da API local.
- Limitação: no modo disco não há redimensionamento nem transcodificação (o Cloudinary
  fazia isso). O limite de 10 MB por arquivo continua.
- Testes novos: `LocalMediaStorageTest` e `CloudinaryServiceLocalModeTest`.
- Versão do app desktop: 1.0.9.
- **Verificação:** a suíte completa precisa ser rodada com `.\mvnw.cmd test` (o Maven não
  roda no ambiente do Claude).

---

## 1.0.8 — 2026-12-13

**Recuperação de senha não responde mais 500 para e-mail inexistente** · branch
`fix/reset-unknown-email`

Achado no teste manual do `.exe` 1.0.7 (contas de teste de atleta e clube) e confirmado
no log da API: `Transaction silently rolled back because it has been marked as
rollback-only`.

- `POST /api/auth/send-reset-password` com e-mail sem conta respondia 500. A busca do
  usuário (`UserService.findUserEntityByEmail`) lança `UserNotFoundException` dentro da
  transação do `AuthService`; o `AuthService` captura a exceção, mas a transação já
  estava marcada como rollback-only e o commit falhava. Efeito colateral: a tela
  diferenciava e-mail existente de inexistente (um responde 200, o outro 500), o que
  desfazia a proteção contra descobrir e-mails cadastrados.
- Correção: `@Transactional(readOnly = true, noRollbackFor = UserNotFoundException.class)`
  em `findUserEntityByEmail`. A resposta volta a ser o "Código enviado!" genérico, sem
  enviar e-mail.
- Teste de regressão `SendResetPasswordUnknownEmailTest`, de propósito **sem**
  `@Transactional` (dentro de uma transação de teste o commit nunca acontece e o bug não
  aparece). Os testes unitários com mock do `AuthService` não pegavam esse caso.
- Versão do app desktop e dos nomes de arquivo nos READMEs → 1.0.8.

**Não é código, mas apareceu no mesmo teste:** upload de imagem e vídeo em post
retornava 500 (`Must supply api_key`) porque o `.env` local ainda tem o valor de exemplo
`cloudinary://api_key:api_secret@cloud_name`. É preciso colocar a `CLOUDINARY_URL` real
no `.env` e reabrir o app. Nada no repositório foi alterado por isso.

## 1.0.7 — 2026-12-13

**Anexos de post só aceitam imagem ou vídeo** · branch `fix/post-upload-allowlist`

- `createPost` e `updatePost` enviavam qualquer arquivo ao Cloudinary
  (`resource_type=auto`), limitado só pelo teto de 10 MB. Agora há uma lista de tipos
  permitidos (JPG, PNG, GIF, WEBP, AVIF, HEIC/HEIF, BMP; MP4, WEBM, MOV) conferida
  **antes** do upload. PDF, SVG, HTML e tipo ausente respondem 400.
- O tipo é o declarado pelo cliente: é uma lista de permissão, não prova do formato
  real. Validar os bytes do arquivo é um próximo passo possível.
- Testes novos em `PostServiceTest` (recusa e aceite de vídeo).

## 1.0.6 — 2026-12-13

**Acessibilidade, notificações e qualidade da API (trabalho do Matheus)** ·
branches `integrate/web-polish` e `integrate/api-quality`

- Web: acessibilidade em feed, comentários, chat, perfil, login/cadastro e oportunidades;
  remoção de `console.log`; notificações com rolagem infinita e testes.
  Conflito resolvido em oportunidades mantendo os textos por modo de perfil
  (atleta x profissional) e adicionando o `aria-label` de busca.
- API: notificações paginadas, listas de conversa e comentários sem consultas N+1
  (`default_batch_fetch_size=50`), listagens paginadas em memória, datas de
  oportunidade e estatísticas do admin no fuso de São Paulo, validação e regras de
  denúncia, comentário apagado no detalhe.
- JWT de usuário banido, suspenso ou removido deixa de valer no decoder (cache de 10 s).
  Convive com o `AccountStatusFilter` da 1.0.3, que cobre também a conexão WebSocket.
  Na prática o decoder barra primeiro; os dois são redundantes de propósito.
- Mantido `spring.flyway.baseline-on-migrate=false` (a `main` tinha `true`).

## 1.0.5 — 2026-12-13

**Autenticação: reset de senha por e-mail, 403 em recusas e códigos únicos** ·
branches `integrate/auth-reset-by-email`, `integrate/auth-unique-codes`,
`integrate/403-and-private-lists`

- `POST /api/auth/reset-password`, `/verify-email` e `/verify-reset-token` agora levam
  e-mail e código no corpo; o código só vale para o dono daquele e-mail. As rotas antigas
  (com o código na URL) ficam marcadas como `@Deprecated` até web e mobile migrarem.
  Isso resolve a pendência "reset identifica a conta só pelo código" da 1.0.3.
- `AuthRateLimiter` (por e-mail e por IP) nos endpoints de código, em cima do
  `RateLimitFilter` da 1.0.3, que ganhou 3 regras para as rotas novas.
- Código de 6 dígitos de reset/verificação passa a ser único entre usuários
  (resolve a pendência de colisão da 1.0.3).
- Recusas de regra de negócio com token válido respondem **403** em vez de 401, porque
  web e mobile tratam 401 como sessão expirada e deslogam o usuário. Nossas recusas
  novas (chat) seguem a mesma regra. Conta banida/suspensa continua 401 de propósito.
- Listas de seguidores e curtidas respeitam conta privada (`PrivateAccountGuard`).
- Web: telas de reset e verificação sem e-mail e código na URL.
- Corrigido no merge: `MessageService` ficou sem o import de `UnauthorizedException`
  (erro de compilação que o merge automático teria deixado).

## 1.0.4 — 2026-12-13

**Integração da `main` (Matheus) com a branch de segurança** · branches
`integrate/main-into-security`, `integrate/user-email-privacy`

- Traz o que foi para a `main` desde 27/09: code splitting por rota, Vitest, tratamento
  de 401, limpeza do cache no logout, correções de comentários e notificações em tempo
  real, posts com vídeo, seguidores em comum, cache do Maven no CI.
- **Migration:** a `main` tinha `V8__add_post_media_type` e a nossa `V8__add_opportunity_type`
  (o Flyway não sobe com duas V8). A da `main` virou **`V10__add_post_media_type`**.
  Bancos que já aplicaram a V8 antiga da `main` precisam ser recriados ou passar por
  `flyway repair` (só ambiente de desenvolvimento do Matheus).
- Vitest `3.2.7` → `4.1.12`: o `pnpm audit` acusava 5 avisos (2 críticos, via
  `tinypool`) na versão anterior; agora 0.
- E-mail de usuário só aparece para o próprio, para admin e para o clube dono da
  oportunidade (`UserEmailSerializer`), em **todas** as respostas que embutem o
  `UserDTO`. Substitui a correção por controller da 1.0.3, que só cobria 3 endpoints.
- `apps/mobile` **não foi mesclado** (155 arquivos Dart). Ver "Pendências".

## 1.0.3 — 2026-12-11

**Endurecimento de segurança** · branch `fix/security-hardening`

- Chat: STOMP `SUBSCRIBE`/`SEND` autorizados por participante; remetente amarrado à
  sessão; `markAsRead` e upload de anexo exigem participação na conversa.
- Autenticação: código de reset com expiração e comparação em tempo constante; conta
  não verificada não redefine senha; login e recuperação não revelam se o usuário ou
  e-mail existe.
- Contas banidas ou suspensas barradas em toda requisição e na conexão WebSocket.
- Limite de tentativas nos endpoints de autenticação (`RateLimitFilter`).
- Swagger e actuator fechados; erro 500 genérico; lista de tipos permitidos no upload
  do chat; Postgres de desenvolvimento só em `127.0.0.1`.
- Spring Boot `3.4.5` → `3.4.13` (última 3.4.x gratuita).
- Chave JWT de teste trocada (a antiga estava versionada); executável desktop não leva
  mais as fontes de teste da API.
- Web: avatar sem `innerHTML`.

---

## 1.0.2 e anteriores

Versões `1.0.0`, `1.0.1` e `1.0.2` do app desktop (pasta `apps/desktop/release`, tags
`v1.0.0` a `v1.0.2`): app Windows local com Docker, ícone, separação de vagas de
emprego e peneiras. O `.exe` 1.0.2 **ainda contém** a chave JWT de teste antiga; use a
1.0.7 ou superior.

## Pendências (precisam de você ou de uma máquina com as ferramentas)

- Rodar `.\mvnw.cmd test` em `apps\api` (suíte completa da API).
- Mobile: mesclar os 155 arquivos Dart da `main` e as branches `support/mobile-*`
  e `fix/combo-*`, rodando `flutter analyze` e `flutter test`. O mobile ainda chama os
  endpoints antigos de reset/verificação (continuam funcionando, `@Deprecated`).
- Gerar o `.exe` (`corepack pnpm desktop:build`, no Windows).
- Trocar a senha de QA do commit `7c21bf6`; tirar o repositório e o `.env` do OneDrive.
- `.exe` sem assinatura (aviso do SmartScreen) e CSP com `unsafe-inline` nos estilos.
- Data de nascimento, altura e peso seguem públicos no perfil (decisão de produto).
- CI usa `pnpm install --no-frozen-lockfile`; `apps/api/package-lock.json` veio da `main`
  e provavelmente não deveria existir.
