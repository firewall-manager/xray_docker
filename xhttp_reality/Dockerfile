# 第一阶段：构建阶段（builder）
# 使用 Go 语言的 Alpine 镜像作为构建环境
FROM golang:alpine AS builder
LABEL maintainer="wulabing <wulabing@gmail.com>"
LABEL version="0.0.29"

# 可选：设置 Go 代理（用于加速依赖下载，当前已注释）
# 如果需要在中国大陆使用，可以取消注释以使用国内代理
#ENV GOPROXY=https://goproxy.cn,direct
WORKDIR /app

# 构建 Xray-core
# 1. 安装必要的工具：git（用于克隆仓库）、curl（用于下载）、jq（用于解析 JSON）
# 2. 从 GitHub API 获取 Xray-core 的最新版本标签
# 3. 克隆 Xray-core 仓库到当前目录
# 4. 切换到最新版本标签
# 5. 下载 Go 模块依赖
# 6. 编译生成 xray 可执行文件
RUN apk add --no-cache git curl jq && \ 
    LATEST_VERSION_TAG=$(curl -s https://api.github.com/repos/XTLS/Xray-core/releases | jq -r '.[0].tag_name') && \
    git clone https://github.com/XTLS/Xray-core.git . && \
    git checkout $LATEST_VERSION_TAG && \
    go mod download -x && \
    go build -v -o xray /app/main/

# 第二阶段：运行阶段（runner）
# 使用 Alpine Linux 作为运行时环境（体积小，安全性高）
FROM alpine:latest AS runner

# 环境变量配置
# 这些变量可以在容器运行时通过 docker run -e 参数传入
ENV UUID=""                    # VLESS 客户端 UUID
ENV DEST=""                    # Reality 伪装目标地址（格式：域名:端口）
ENV SERVERNAMES=""             # Reality 服务器名称列表（SNI，多个用逗号分隔）
ENV PRIVATEKEY=""              # Reality 私钥
ENV SHORTIDS=""                # Reality 短 ID 列表（可选，多个用逗号分隔）
ENV NETWORK="xhttp"            # 传输协议类型（xhttp 模式）
ENV XHTTP_PATH=""              # xhttp 协议的 HTTP 请求路径（如 /path/to/resource）
ENV INTERNAL_PORT=""           # 内部端口（VLESS 监听端口）
ENV HOSTMODE_PORT=""           # 主机模式端口（外部访问端口）
ENV TZ=Asia/Shanghai           # 时区设置

WORKDIR /

# 复制必要的文件到容器中
COPY ./entrypoint.sh /         # 复制启动脚本
COPY ./config.json /           # 复制配置文件

# 从构建阶段复制编译好的 xray 可执行文件
COPY --from=builder /app/xray /

# 安装运行时依赖和下载必要的资源文件
RUN apk add --no-cache tzdata ca-certificates jq curl libqrencode-tools && \
    # tzdata: 时区数据
    # ca-certificates: CA 证书（用于 HTTPS 连接）
    # jq: JSON 处理工具
    # curl: HTTP 客户端工具
    # libqrencode-tools: 二维码生成工具（用于生成配置二维码）
    mkdir -p /var/log/xray && \
    # 创建日志目录
    wget -O /geosite.dat https://github.com/v2fly/domain-list-community/releases/latest/download/dlc.dat && \
    # 下载域名列表数据库（用于路由规则中的域名匹配）
    wget -O /geoip.dat https://github.com/v2fly/geoip/releases/latest/download/geoip.dat && \
    # 下载 IP 地理位置数据库（用于路由规则中的 IP 匹配）
    chmod +x /entrypoint.sh
    # 给启动脚本添加执行权限

# 设置容器启动时执行的入口点脚本
ENTRYPOINT ["./entrypoint.sh"]

# 暴露端口 443（HTTPS 标准端口）
# 实际映射的端口需要在 docker run 时通过 -p 参数指定
EXPOSE 443
