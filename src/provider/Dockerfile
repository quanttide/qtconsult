# qtconsult provider：多阶段构建，静态编译。
# 存储与鉴权全部走环境变量（QTCONSULT_*），容器内无配置文件。

FROM golang:1.26-alpine AS build

# 自有 module 走 git 直连，需要 git；公共依赖走国内代理
RUN apk add --no-cache git

WORKDIR /src

ARG GOPROXY=https://goproxy.cn,direct
ENV GOPROXY=${GOPROXY}
ENV GOPRIVATE=github.com/quanttide/*

COPY go.mod go.sum ./
RUN go mod download

COPY . .
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /out/qtconsult-server ./cmd/server

FROM alpine:3.20

RUN addgroup -S app && adduser -S -G app app
COPY --from=build /out/qtconsult-server /usr/local/bin/qtconsult-server

USER app
EXPOSE 8080

CMD ["/usr/local/bin/qtconsult-server"]
