# API Chat Agent Notes

## Scope

This module owns chat conversations, messages, and user chat presence in `com.weunite.api.chat`.

## Responsibilities

- Expose chat endpoints for conversations and messages.
- Expose user status endpoints for chat availability.
- Persist and map chat domain entities.

## Does not own

- Platform-wide websocket/security infrastructure from `common`.
- Social feed and reporting/moderation logic.

## Key entrypoints

- `controller/ChatController.java`
- `controller/ConversationController.java`
- `controller/UserStatusController.java`
- `service/MessageService.java`
- `service/ConversationService.java`
- `service/UserStatusService.java`
- `service/ChatSubscriptionAuthorizer.java`: who may subscribe to which STOMP topic.

## Core use cases

- Send and list messages by conversation.
- Edit and delete messages by conversation.
- Manage user conversations.
- Update and query user chat status.

## Working rules

- Keep transport concerns in controllers and domain logic in services.
- Keep chat DTO/entity mappings inside this module.
- Preserve existing message and conversation contracts unless explicitly requested.
- Keep `UserStatus` as the availability value exposed by chat flows and `UserPresence` as the
  persisted latest-status record mapped to the existing presence table.
- Keep message deletion semantics explicit: if a transport flag advertises "delete for everyone",
  the service must honor that mode or reject unsupported alternatives instead of treating every
  delete request the same way.
- Keep default chat relationships lazy and use repository-owned fetch plans when a use case needs
  participants or senders.
- For conversation/message HTTP endpoints that receive a user id, validate that id against the JWT
  before delegating to services.
- Derive websocket presence user ids from the authenticated websocket session instead of trusting
  client-supplied payload ids.
- STOMP payloads that carry a user id (`/app/chat.sendMessage` `senderId`, `/app/chat.markAsRead`
  `userId`) must match the session user (`AuthenticatedUserService.requireMatchingSessionUserId`).
- Every topic a client may SUBSCRIBE to is allow-listed in `service/ChatSubscriptionAuthorizer`:
  conversation topics need a participant, notification topics only their owner, status topics are
  open to signed-in users, anything else is refused. Publishing to a new topic means adding its
  rule there.
- A refused frame gets a STOMP ERROR (then the session closes) built by
  `common/config/StompErrorHandler`: it echoes the frame's `receipt` as `receipt-id` and reports the
  `AccessDeniedException` message, so clients that put a receipt on each SUBSCRIBE know which
  subscription was refused. Keep a handler registered in `WebSocketConfig`.

## Validation

- `pnpm --filter @weunite/api test`
- `pnpm --filter @weunite/api build`

## Keep this file updated when

- Chat endpoints or message lifecycle flows change.
- Conversation/status ownership changes.
