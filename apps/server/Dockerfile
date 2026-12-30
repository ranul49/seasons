# Multi-stage Dockerfile for Seasons authoritative WebSocket server
# Build context: repository root (.)
FROM dart:stable AS build

WORKDIR /app

# Copy workspace packages needed by apps/server
COPY packages/rules_engine ./packages/rules_engine
COPY packages/simulator ./packages/simulator
COPY packages/game_data ./packages/game_data
COPY apps/server ./apps/server

# Resolve dependencies and compile native AOT binary
WORKDIR /app/apps/server
RUN dart pub get --offline || dart pub get
RUN dart compile exe bin/server.dart -o /app/seasons_server

FROM debian:bookworm-slim AS runtime

RUN useradd --create-home --shell /bin/bash seasons
WORKDIR /app

COPY --from=build /app/seasons_server /app/seasons_server
COPY --from=build /app/packages/game_data /app/packages/game_data

ENV HOST=0.0.0.0
ENV PORT=8080
ENV MAX_ROOMS=100
ENV TURN_TIMEOUT_MS=45000

EXPOSE 8080
USER seasons

HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
  CMD ["sh", "-c", "exec 3<>/dev/tcp/127.0.0.1/${PORT:-8080} && printf 'GET /health HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n' >&3 && grep -q 'ok' <&3"]

ENTRYPOINT ["/app/seasons_server"]
