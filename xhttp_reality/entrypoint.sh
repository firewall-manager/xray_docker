#!/bin/sh
# 入口脚本：用于初始化 Xray 配置并启动服务
# 如果配置信息文件已存在（说明已经初始化过），则跳过初始化步骤
if [ -f /config_info.txt ]; then
  echo "config.json exist"
else
  # 初始化配置阶段
  # 获取服务器的 IPv6 地址（3秒超时，重试2次）
  IPV6=$(curl -6 -sSL --connect-timeout 3 --retry 2  ip.sb || echo "null")
  # 获取服务器的 IPv4 地址（3秒超时，重试2次）
  IPV4=$(curl -4 -sSL --connect-timeout 3 --retry 2  ip.sb || echo "null")
  
  # 检查 UUID 环境变量
  # 如果 UUID 未设置，则使用 xray 工具生成随机 UUID
  if [ -z "$UUID" ]; then
    echo "UUID is not set, generate random UUID "
    UUID="$(/xray uuid)"
    echo "UUID: $UUID"
  fi

  # 检查 XHTTP_PATH 环境变量（xhttp 协议的 HTTP 请求路径）
  # 如果未设置，自动生成一个随机路径
  if [ -z "$XHTTP_PATH" ]; then
    echo "XHTTP_PATH is not set, generate random XHTTP_PATH "
    # 生成随机路径长度（8-11 个字符）
    PATH_LENGTH="$(( RANDOM % 4 + 8 ))"
    # 使用 UUID（去除横线）的前 N 个字符作为路径
    XHTTP_PATH="/""$(/xray uuid | tr -d '-' | cut -c 1-$PATH_LENGTH)"
    echo "XHTTP_PATH: $XHTTP_PATH"
  fi

  # 检查外部端口环境变量
  # 如果 EXTERNAL_PORT 未设置，使用默认值 443（HTTPS 标准端口）
  if [ -z "$EXTERNAL_PORT" ]; then
    echo "EXTERNAL_PORT is not set, use default value 443"
    EXTERNAL_PORT=443
  fi

  # 如果设置了 HOSTMODE_PORT（主机模式端口），则使用该端口
  # 并更新 config.json 中第二个入站（VLESS）的端口配置
  if [ -n "$HOSTMODE_PORT" ];then
    EXTERNAL_PORT=$HOSTMODE_PORT
    jq ".inbounds[1].port=$HOSTMODE_PORT" /config.json >/config.json_tmp && mv /config.json_tmp /config.json
  fi

  # 检查 DEST 环境变量（Reality 伪装目标地址）
  # 如果未设置，使用默认值 www.apple.com:443
  if [ -z "$DEST" ]; then
    echo "DEST is not set. default value www.apple.com:443"
    DEST="www.apple.com:443"
  fi

  # 检查 SERVERNAMES 环境变量（Reality 服务器名称列表）
  # 如果未设置，使用默认值（Apple 域名列表）
  if [ -z "$SERVERNAMES" ]; then
    echo "SERVERNAMES is not set. use default value [\"www.apple.com\",\"images.apple.com\"]"
    SERVERNAMES="www.apple.com images.apple.com"
  fi

  # 检查 PRIVATEKEY 环境变量（Reality 私钥）
  # 如果未设置，使用 xray 工具生成新的密钥对
  if [ -z "$PRIVATEKEY" ]; then
    echo "PRIVATEKEY is not set. generate new key"
    /xray x25519 >/key
    # 从生成的密钥文件中提取私钥
    PRIVATEKEY=$(cat /key | grep "Private" | awk -F ': ' '{print $2}')
    # 从生成的密钥文件中提取公钥（客户端配置需要）
    PUBLICKEY=$(cat /key | grep "Password" | awk -F ': ' '{print $2}')
    echo "Private key: $PRIVATEKEY"
    echo "Public key: $PUBLICKEY"
  fi

  # 检查 NETWORK 环境变量（传输协议类型）
  # 如果未设置，使用默认值 xhttp（xhttp 模式）
  if [ -z "$NETWORK" ]; then
    echo "NETWORK is not set,set default value xhttp"
    NETWORK="xhttp"
  fi

  # 使用 jq 工具修改 config.json 配置文件
  # 更新 VLESS 客户端的 UUID
  jq ".inbounds[1].settings.clients[0].id=\"$UUID\"" /config.json >/config.json_tmp && mv /config.json_tmp /config.json
  # 更新 Reality 伪装目标地址
  jq ".inbounds[1].streamSettings.realitySettings.dest=\"$DEST\"" /config.json >/config.json_tmp && mv /config.json_tmp /config.json
  # 更新 xhttp 协议的请求路径（xhttp 模式特有配置）
  jq ".inbounds[1].streamSettings.xhttpSettings.path=\"$XHTTP_PATH\"" /config.json >/config.json_tmp && mv /config.json_tmp /config.json

  # 将 SERVERNAMES（空格分隔的字符串）转换为 JSON 数组格式
  # 例如："www.apple.com images.apple.com" -> ["www.apple.com","images.apple.com"]
  SERVERNAMES_JSON_ARRAY="$(echo "[$(echo $SERVERNAMES | awk '{for(i=1;i<=NF;i++) printf "\"%s\",", $i}' | sed 's/,$//')]")"
  # 更新 Reality 服务器名称列表
  jq --argjson serverNames "$SERVERNAMES_JSON_ARRAY" '.inbounds[1].streamSettings.realitySettings.serverNames = $serverNames' /config.json >/config.json_tmp && mv /config.json_tmp /config.json
  # 注释掉的路由规则更新（如果需要允许这些域名直连，可以取消注释）
  # jq --argjson serverNames "$SERVERNAMES_JSON_ARRAY" '.routing.rules[0].domain = $serverNames' /config.json >/config.json_tmp && mv /config.json_tmp /config.json

  # 更新 Reality 私钥
  jq ".inbounds[1].streamSettings.realitySettings.privateKey=\"$PRIVATEKEY\"" /config.json >/config.json_tmp && mv /config.json_tmp /config.json
  # 更新传输协议类型
  jq ".inbounds[1].streamSettings.network=\"$NETWORK\"" /config.json >/config.json_tmp && mv /config.json_tmp /config.json



  # 获取第一个服务器名称（用于生成订阅链接）
  FIRST_SERVERNAME=$(echo $SERVERNAMES | awk '{print $1}')
  # 生成配置信息文件（使用绿色字体）
  echo -e "\033[32m" >/config_info.txt
  echo "IPV6: $IPV6" >>/config_info.txt
  echo "IPV4: $IPV4" >>/config_info.txt
  echo "UUID: $UUID" >>/config_info.txt
  echo "DEST: $DEST" >>/config_info.txt
  echo "PORT: $EXTERNAL_PORT" >>/config_info.txt
  echo "SERVERNAMES: $SERVERNAMES (任选其一)" >>/config_info.txt
  echo "PRIVATEKEY: $PRIVATEKEY" >>/config_info.txt
  echo "PUBLICKEY/PASSWORD: $PUBLICKEY" >>/config_info.txt
  echo "NETWORK: $NETWORK" >>/config_info.txt
  echo "XHTTP_PATH: $XHTTP_PATH" >>/config_info.txt
  
  # 如果有 IPv4 地址，生成 IPv4 订阅链接和二维码
  if [ "$IPV4" != "null" ]; then
    # 生成 VLESS 协议的订阅链接（xhttp 模式，包含 path 和 mode 参数）
    # path: xhttp 协议的请求路径
    # mode: auto（自动模式）
    SUB_IPV4="vless://$UUID@$IPV4:$EXTERNAL_PORT?encryption=none&security=reality&type=$NETWORK&sni=$FIRST_SERVERNAME&fp=chrome&pbk=$PUBLICKEY&path=$XHTTP_PATH&mode=auto#${IPV4}-wulabing_docker_xhttp_reality"
    echo "IPV4 订阅连接: $SUB_IPV4" >>/config_info.txt
    # 生成二维码（UTF8 文本格式）
    echo -e "IPV4 订阅二维码:\n$(echo "$SUB_IPV4" | qrencode -o - -t UTF8)" >>/config_info.txt
  fi
  # 如果有 IPv6 地址，生成 IPv6 订阅链接和二维码
  if [ "$IPV6" != "null" ];then
    # 生成 IPv6 的 VLESS 订阅链接（xhttp 模式）
    SUB_IPV6="vless://$UUID@$IPV6:$EXTERNAL_PORT?encryption=none&security=reality&type=$NETWORK&sni=$FIRST_SERVERNAME&fp=chrome&pbk=$PUBLICKEY&path=$XHTTP_PATH&mode=auto#${IPV6}-wulabing_docker_xhttp_reality"
    echo "IPV6 订阅连接: $SUB_IPV6" >>/config_info.txt
    # 生成二维码（UTF8 文本格式）
    echo -e "IPV6 订阅二维码:\n$(echo "$SUB_IPV6" | qrencode -o - -t UTF8)" >>/config_info.txt
  fi


  # 重置终端颜色（恢复默认）
  echo -e "\033[0m" >>/config_info.txt

fi

# 显示配置信息（包含订阅链接和二维码）
cat /config_info.txt

# 启动 Xray 服务
# 使用 exec 替换当前进程，使 xray 成为 PID 1 进程（便于信号处理）
exec /xray -config /config.json
