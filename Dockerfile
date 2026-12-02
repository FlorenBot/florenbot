# ЭТАП 1: Сборка (Build)
FROM golang:1.25-alpine AS builder

RUN apk add --no-cache git gcc musl-dev

WORKDIR /app

COPY go.mod go.sum ./
RUN go mod download

COPY . .

# Собираем оба бинарника в отдельную директорию вне исходников
RUN mkdir -p /build && \
    CGO_ENABLED=1 GOOS=linux GOARCH=amd64 go build -ldflags="-s -w" -o /build/bot ./bot && \
    CGO_ENABLED=1 GOOS=linux GOARCH=amd64 go build -ldflags="-s -w" -o /build/backend ./backend


# ЭТАП 2: Финальный образ (Run)
FROM alpine:latest

RUN apk --no-cache add ca-certificates bash gnupg

WORKDIR /app

COPY --from=builder /build/bot /app/bot
COPY --from=builder /build/backend /app/backend

# Скрипт запускает оба процесса и завершает контейнер, если один из них упал
RUN printf '#!/usr/bin/env bash\nset -euo pipefail\n\n/app/backend &\nBACKEND_PID=$!\n\n/app/bot --skip &\nBOT_PID=$!\n\ntrap "kill -TERM $BACKEND_PID $BOT_PID 2>/dev/null || true; wait" SIGTERM SIGINT\n\nwait -n $BACKEND_PID $BOT_PID\nEXIT_CODE=$?\nkill -TERM $BACKEND_PID $BOT_PID 2>/dev/null || true\nwait\nexit $EXIT_CODE\n' > /entrypoint.sh && \
    chmod +x /entrypoint.sh

CMD ["/entrypoint.sh"]