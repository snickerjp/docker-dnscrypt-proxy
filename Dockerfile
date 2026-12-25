FROM golang:1.27-alpine AS builder
ARG DNSCRYPT_PROXY_VERSION=2.1.22
RUN apk add --no-cache git ca-certificates
WORKDIR /src
RUN git clone --depth 1 --branch "${DNSCRYPT_PROXY_VERSION}" https://github.com/DNSCrypt/dnscrypt-proxy.git .
WORKDIR /src/dnscrypt-proxy
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/dnscrypt-proxy .

FROM alpine:3.20
RUN apk add --no-cache ca-certificates
COPY --from=builder /out/dnscrypt-proxy /usr/local/bin/dnscrypt-proxy
ENTRYPOINT ["/usr/local/bin/dnscrypt-proxy"]
CMD ["-config", "/config/dnscrypt-proxy.toml"]
