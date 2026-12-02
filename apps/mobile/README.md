# WeUnite Mobile

Flutter mobile client for WeUnite.

## Run on your own Android phone

This guide assumes you have never used Flutter. The app talks to the WeUnite API, so you run the API on your computer and the app on your phone.

### 1. Install the tools (once)

1. Install Flutter by following https://docs.flutter.dev/get-started/install and pick Android as the target.
2. Run `flutter doctor` in a terminal. Fix everything it marks with a red cross under "Flutter" and "Android toolchain". Android Studio is the easiest way to get the Android toolchain.
3. Install the repo dependencies from the repository root: `pnpm install`.

### 2. Prepare your phone (once)

1. Open Settings > About phone and tap "Build number" 7 times to unlock Developer options.
2. Open Settings > Developer options and turn on "USB debugging".
3. Connect the phone to the computer with a USB cable and accept the "Allow USB debugging?" prompt on the phone.
4. Run `flutter devices` and check that your phone is listed. Note its id (first column).

### 3. Start the API on your computer

From the repository root:

```sh
pnpm dev:local:api
```

The API listens on port 8080. It needs PostgreSQL, see the root docs (`pnpm dev:local:check-db` validates it).

### 4. Run the app

Inside `apps/mobile`:

```sh
flutter pub get
```

On the phone, `localhost` means the phone itself, not your computer, so the app needs to be told where the API is. Pick one option.

**Option A: USB (simplest, no IP needed).** This forwards the phone's port 8080 to your computer:

```sh
adb reverse tcp:8080 tcp:8080
flutter run -d <device-id>   --dart-define=WEUNITE_API_URL=http://localhost:8080/api   --dart-define=WEUNITE_WS_URL=http://localhost:8080/ws
```

Run `adb reverse` again every time you reconnect the cable. `adb` ships with Android Studio's platform-tools.

**Option B: Wi-Fi.** The phone and the computer must be on the same network, and the firewall must allow port 8080. Find your computer's IP with `ipconfig` (Windows) or `ifconfig` (macOS/Linux), for example `192.168.0.20`:

```sh
flutter run -d <device-id>   --dart-define=WEUNITE_API_URL=http://192.168.0.20:8080/api   --dart-define=WEUNITE_WS_URL=http://192.168.0.20:8080/ws
```

Both URLs are needed: `WEUNITE_API_URL` is used for REST calls and `WEUNITE_WS_URL` for chat and notifications. If you leave them out, the app uses `http://10.0.2.2:8080` on Android, which only works on the Android emulator.

The first build takes a few minutes. When it finishes the app opens on the phone. While `flutter run` is active, press `r` for hot reload and `q` to quit.

### Install a standalone APK (optional)

```sh
flutter build apk --release   --dart-define=WEUNITE_API_URL=https://<your-api-host>/api   --dart-define=WEUNITE_WS_URL=https://<your-api-host>/ws
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`; copy it to the phone and open it (allow "install unknown apps"). Release builds block plain `http://` traffic, so the API must be served over HTTPS and reachable from the phone. For a local `http://` API, use `flutter run` as above.

### Troubleshooting

- Phone not listed by `flutter devices`: check the cable (some are charge-only), USB debugging, and the prompt on the phone.
- Login or feed shows a network error: the API is not running, the IP is wrong, or the firewall blocks port 8080.
- Chat does not update live: `WEUNITE_WS_URL` is missing or wrong.
- Posting an image fails locally: the API's `CLOUDINARY_URL` needs real credentials.

## Run (emulator or desktop shortcut)

```sh
flutter pub get
flutter run --dart-define=WEUNITE_API_URL=http://localhost:8080/api
```

The monorepo adapter scripts also work once Flutter is installed:

```sh
pnpm --filter @weunite/mobile lint
pnpm --filter @weunite/mobile typecheck
pnpm --filter @weunite/mobile build
```

## Architecture

- `lib/app/bootstrap.dart`: assembles config, storage, `SessionEvents`, `ApiClient`, and every repository into `AppDependencies`.
- `lib/app/app.dart`: root `WeUniteMobileApp` widget and provider tree.
- `lib/main.dart`: only `runApp(WeUniteMobileApp(dependencies: bootstrap()))`.
- `lib/core`: configuration, Dio client, JWT storage/interceptors, theme tokens, shared widgets.
- `lib/core/session`: session-wide events (e.g. `SessionEvents.onExpired`) shared between `ApiClient` and `AuthCubit`.
- `lib/features/*/data`: REST datasources, DTOs, repository implementations.
- `lib/features/*/domain`: entities, repository contracts, use cases.
- `lib/features/*/presentation`: cubits, screens, and widgets.

The API base URL defaults to `http://localhost:8080/api` and can be overridden with `WEUNITE_API_URL`.

## Session expiration

The API does not expose a refresh endpoint; a login response only returns `jwt` and `expiresIn`. When any authenticated request gets a 401, `ApiClient` clears the stored token and emits `SessionEvents.onExpired` (a 401 from `/auth/login` is treated as a bad credential, not an expired session, and does not emit). `AuthCubit` listens for that event and returns to `unauthenticated` with a "session expired" message, sending the user back to `LoginScreen`.

## Session-scoped state and navigation

Only `AuthCubit` lives above `MaterialApp`. The feature cubits (`FeedCubit`, `OpportunitiesCubit`, `ChatCubit`, `ProfileCubit`) are created inside the `authenticated` branch of `lib/app/app.dart`, under a `MultiBlocProvider` keyed with `ValueKey(user.id)`. Logging out and back in as a different user rebuilds that whole subtree, so no data from the previous session leaks into the next one.

`AppShell` renders its four tabs with an `IndexedStack`, so switching tabs does not rebuild the screens: scroll position and already-loaded data are preserved. Each screen only triggers its initial load when its cubit state has not been loaded yet (`hasLoaded == false`); pull-to-refresh always forces a new request. Feature states separate `loadErrorMessage` (blocks the whole screen only when there is no data yet) from `actionErrorMessage` (shown as a transient `SnackBar`, e.g. a failed like, comment, post, or a refresh that failed while data was already on screen).

## Posts: images and profile sync

Creating a post can attach one image picked from the device gallery (`image_picker`). It is sent as the optional multipart `image` part of `POST /posts/create/{userId}`, and the API uploads it to Cloudinary, so the API's `CLOUDINARY_URL` needs real credentials for local uploads. Images are downscaled before upload and rejected above 10 MB (the API's multipart limit). A post can be text-only, image-only, or both.

The "Posts" tab of your own profile lists your posts (`ProfilePostsCubit`, `GET /posts/get/user/{userId}`). Feed and profile stay in sync through the session-scoped `PostEvents` bus: publishing a post reloads both lists immediately, and a like or comment made in one list updates the same post in the other, with no manual refresh.

## Current user id

Screens and cubits never read `AuthCubit.state.user?.id` to act on behalf of the signed-in user. `lib/core/session/current_user_provider.dart` defines `CurrentUserProvider` (`currentUserId`, `requireUserId()`), implemented by `AuthCurrentUserProvider` on top of `AuthRepository.currentUser`. `FeedRepositoryImpl`, `ChatRepositoryImpl`, and `ProfileRepositoryImpl` receive it and resolve the logged-in user's id internally, so their domain contracts (`FeedRepository.toggleLike`, `createPost`, `createComment`; `ChatRepository.getConversations`, `getMessages`, `sendMessage`; `ProfileRepository.getMyProfile`, `toggleFollow`) no longer take a `userId` parameter. `ProfileRepository.getProfile(int userId)` still takes an explicit id because it is used to look up a third party's profile. The one exception is display-only: the message bubble in `ConversationScreen` reads `state.user?.id` purely to align its own messages to the right.

## Chat realtime

Tapping a conversation in `ConversationsScreen` navigates to `/chat/{id}` with `go_router`. Each conversation screen owns a `ConversationCubit` that loads history over REST (`GET /conversations/{id}/messages/{userId}`) and subscribes to `ChatRepository.watchConversation(id)` for live updates, merging by message `id` so the REST snapshot and the realtime echo of a just-sent message never duplicate.

`ChatRealtimeClient` keeps a single STOMP-over-SockJS connection per session, opened lazily on the first subscription. The API publishes every event for a conversation — new message, edit, delete — on `/topic/conversation/{id}`; a delete is a `{"type":"DELETE","messageId":...}` map rather than a `MessageDTO`, so `parseChatRealtimeEvent` checks that shape first. Sending a message posts to `/app/chat.sendMessage` with a `jsonEncode`d body, so quotes, backslashes, and newlines in the message content round-trip correctly. Because `stomp_dart_client` freezes its connect headers and reconnect delay for the lifetime of a `StompClient`, reconnection is handled by `ChatRealtimeClient` itself: `reconnectDelay: Duration.zero` on the underlying client, plus our own exponential backoff (1s to 30s) that builds a fresh `StompClient` and rereads the current token on every attempt. A successful reconnect emits `ChatRealtimeReconnected`, which makes `ConversationCubit` reload history over REST to catch anything missed while offline.

`ChatRepository.disconnectRealtime()` runs from a `BlocListener<AuthCubit, AuthState>` in `lib/app/app.dart` whenever the session leaves `authenticated` (logout or session expiration from above); the same listener pops the navigator back to its first route, since a pushed `ConversationScreen` would otherwise survive a swap of `MaterialApp.home`.

Known gaps: there is no realtime read-receipt (the API only broadcasts `/topic/conversation/{id}/read` in response to `/app/chat.markAsRead`, which nothing currently calls) and no mobile UI to mark a conversation as read.

## Navigation (go_router)

`lib/app/router.dart` builds the app's single `GoRouter`, used by `MaterialApp.router` in `lib/app/app.dart`. Route map:

| Route                                          | Notes                                                                                                                                                                                                                                           |
| ---------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `/splash`                                      | Shown while `AuthCubit` is restoring the session (`status == checking`).                                                                                                                                                                        |
| `/login`, `/signup`                            | Unauthenticated screens.                                                                                                                                                                                                                        |
| `/feed`, `/opportunities`, `/chat`, `/profile` | The four bottom-nav tabs, as branches of a `StatefulShellRoute.indexedStack`. Each branch keeps its own `Navigator` and screen state when switching tabs, same as the previous manual `IndexedStack`.                                           |
| `/chat/:conversationId`                        | Pushed full-screen. Resolves the id to a `Conversation` (`ChatRepository.getConversation`) before rendering `ConversationScreen`, so it also works as a cold-start deep link.                                                                   |
| `/profile/:userId`                             | Pushed full-screen. A read-only view of a third party's profile (`UserProfileCubit` + `UserProfileScreen`), separate from the session-scoped `ProfileCubit` used by the `/profile` tab, which only ever holds the signed-in user's own profile. |
| `/posts/:postId`                               | Placeholder (`PostDetailScreen`). `GET /posts/get/{postId}` exists on the API but returns a different DTO shape (`ResponseDTO<PostDTO>`, with `likes`/`comments` lists) than the feed list; a real detail view is still pending.                |

A top-level `redirect` reads `AuthCubit.state.status` and re-runs on every auth change via a `GoRouterRefreshStream` (adapts `AuthCubit.stream` into a `Listenable`): unauthenticated goes to `/login`, authenticated while on `/login`/`/signup`/`/splash` goes to `/feed`, and `checking` goes to `/splash`. The session-scoped `MultiBlocProvider` (`FeedCubit`, `OpportunitiesCubit`, `ChatCubit`, `ProfileCubit`, keyed by `ValueKey(user.id)`) is built inside the shell route's `builder`, so it exists only while authenticated, matching the scoping described above.

## API contracts

DTOs are generated with `json_serializable` from the real API shapes (field names match the Java DTOs exactly, no name fallbacks), and any payload that doesn't match — a missing field, the wrong JSON type, an unknown enum value — throws instead of silently producing a default value like `''`, `0`, or `DateTime.now()`; `mapDioError` turns that into `AppException('Resposta do servidor em formato inesperado.')`.

```sh
pnpm --filter @weunite/mobile codegen          # regenerate *.g.dart after editing a DTO
pnpm --filter @weunite/mobile contracts:update # refresh openapi/weunite-api.json (needs the API running)
pnpm --filter @weunite/mobile test             # includes test/contracts/openapi_contract_test.dart
```

`*.g.dart` files are committed, since `flutter test` runs without codegen in CI. Two effects of the real API shapes worth knowing: a profile's `followersCount`/`followingCount` are fetched from `GET /follow/{followers,following}/{userId}/count` (there's no such field on `UserDTO`), and a chat conversation's peer name/avatar are fetched from `GET /user/id/{id}` after resolving the peer id client-side, since `ConversationDTO` only has `participantIds`.
