# syntax=docker/dockerfile:1.7
FROM golang:1.24-alpine AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/netfuse-api ./cmd/api
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/netfuse-bondd ./cmd/bondd
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/netfuse-echo ./cmd/echo

FROM gcr.io/distroless/static-debian12:nonroot AS api
COPY --from=build /out/netfuse-api /usr/local/bin/netfuse-api
EXPOSE 8080
ENTRYPOINT ["/usr/local/bin/netfuse-api"]

FROM alpine:3.21 AS bondd
RUN apk add --no-cache iproute2 nftables ca-certificates
COPY --from=build /out/netfuse-bondd /usr/local/bin/netfuse-bondd
COPY --from=build /out/netfuse-echo /usr/local/bin/netfuse-echo
COPY docker/bondd-entrypoint.sh /usr/local/bin/bondd-entrypoint.sh
RUN sed -i 's/\r$//' /usr/local/bin/bondd-entrypoint.sh && chmod +x /usr/local/bin/bondd-entrypoint.sh
EXPOSE 51820/udp 8443/tcp 9103/tcp
ENTRYPOINT ["/usr/local/bin/bondd-entrypoint.sh"]
