#!/usr/bin/env bash
# 一键部署 g1-web 到目标 Galbot G1 机器人
# 用法: ./deploy.sh [user@target_ip] [allowed_client_ip] [port]
# 示例: ./deploy.sh galbot@192.168.1.88 192.168.1.99 8088

set -euo pipefail

TARGET="${1:-galbot@192.168.1.88}"
TARGET_IP="${TARGET#*@}"

# 若未指定允许访问的客户端 IP，自动探测本机通往目标 IP 的出口网卡 IP
if [[ -n "${2:-}" ]]; then
  CLIENT_IP="$2"
else
  OUT_IF="$(route -n get "${TARGET_IP}" 2>/dev/null | awk '/interface:/{print $2; exit}')"
  CLIENT_IP="$(ipconfig getifaddr "${OUT_IF:-}" 2>/dev/null || echo "192.168.1.99")"
fi

PORT="${3:-8088}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "==> 准备部署 g1-web 到 ${TARGET}"
echo "    服务端监听: ${TARGET_IP}:${PORT}"
echo "    允许访问端: ${CLIENT_IP}"

ssh "${TARGET}" "mkdir -p ~/g1-web ~/.config/systemd/user"

echo "==> 1/4 上传核心代码与环境脚本..."
scp "${SCRIPT_DIR}/setup_galbo_env.sh" "${SCRIPT_DIR}/setup_galbot_deps.sh" "${TARGET}:~/"
scp "${SCRIPT_DIR}/g1-web/"* "${TARGET}:~/g1-web/"

echo "==> 2/4 配置软链接并适配目标机器 IP 与路径..."
ssh "${TARGET}" "bash -s" -- "${TARGET_IP}" "${CLIENT_IP}" "${PORT}" <<'EOF'
set -euo pipefail
TARGET_IP="$1"
CLIENT_IP="$2"
PORT="$3"

chmod +x ~/setup_galbot_deps.sh
~/setup_galbot_deps.sh

# 自动探测目标机 GalbotSDK 位置（兼容 ~/Documents/GalbotSDK 与 ~/GalbotSDK*）
SDK_BASE=""
for cand in "${HOME}/Documents/GalbotSDK" "${HOME}"/GalbotSDK*; do
  if [[ -d "${cand}/galbot_sdk/linux-aarch64-gcc940" ]]; then
    SDK_BASE="${cand}"
    break
  fi
done

if [[ -z "${SDK_BASE}" ]]; then
  echo "[ERROR] 未在 ${HOME}/Documents/GalbotSDK 或 ${HOME}/GalbotSDK* 下找到 linux-aarch64-gcc940" >&2
  exit 1
fi
echo "[OK] 检测到 GalbotSDK: ${SDK_BASE}"

# 若不在 ~/Documents/GalbotSDK，确保软链接存在（server.py 会读取该路径下的 __init__.pyi）
if [[ "${SDK_BASE}" != "${HOME}/Documents/GalbotSDK" && ! -e "${HOME}/Documents/GalbotSDK" ]]; then
  mkdir -p "${HOME}/Documents"
  ln -s "${SDK_BASE}" "${HOME}/Documents/GalbotSDK"
fi

# 适配 setup_galbo_env.sh 与 g1-web.service 中的家目录及 SDK 路径
sed -i "s|/home/galbot/Documents/GalbotSDK|${SDK_BASE}|g" ~/setup_galbo_env.sh
sed -i "s|/home/galbot|${HOME}|g" ~/setup_galbo_env.sh ~/g1-web/g1-web.service

# 适配 server.py 与 check.py 中的 IP 和端口
/usr/bin/python3 - "${HOME}/g1-web/server.py" "${HOME}/g1-web/check.py" "${TARGET_IP}" "${CLIENT_IP}" "${PORT}" <<'PY'
import sys, re
from pathlib import Path

server_py, check_py, target_ip, client_ip, port = sys.argv[1:]

p = Path(server_py)
s = p.read_text(encoding='utf-8')
s = re.sub(r"^HOST='[^']+'", f"HOST='{target_ip}:{port}'", s, flags=re.M)
s = re.sub(r"^CLIENT='[^']+'", f"CLIENT='{client_ip}'", s, flags=re.M)
s = re.sub(r"Server\(\('[^']+',\s*\d+\),\s*Web\)", f"Server(('{target_ip}',{port}),Web)", s)
p.write_text(s, encoding='utf-8')

cp = Path(check_py)
cs = cp.read_text(encoding='utf-8')
cs = re.sub(r"^url='http://[^']+'", f"url='http://{target_ip}:{port}'", cs, flags=re.M)
cp.write_text(cs, encoding='utf-8')
PY
EOF

echo "==> 3/4 校验目标机 GalbotSDK 与 Python 依赖..."
ssh "${TARGET}" "source ~/setup_galbo_env.sh && /usr/bin/python3 -c 'import numpy, galbot_sdk.g1; print(\"[OK] numpy & galbot_sdk 导入成功\")' && test -f ~/Documents/GalbotSDK/galbot_sdk/linux-aarch64-gcc940/lib/python/galbot_sdk/g1/__init__.pyi && echo '[OK] SDK 类型文件存在' && test -f /data/galbot/config/galbot_description/galbot_one_golf_description/galbot_one_golf_cali_user.urdf && echo '[OK] 机器人 URDF 文件存在'"

echo "==> 4/4 注册并启动 systemd 用户服务 g1-web.service..."
ssh "${TARGET}" "cp ~/g1-web/g1-web.service ~/.config/systemd/user/g1-web.service && systemctl --user daemon-reload && systemctl --user enable --now g1-web.service && systemctl --user restart g1-web.service && sleep 2 && systemctl --user status g1-web.service --no-pager"

echo ""
echo "==> 部署完成！请在 ${CLIENT_IP} 浏览器访问: http://${TARGET_IP}:${PORT}/"
echo "    (提示: 如需机器重启后未登录桌面也自动运行，可在目标机执行一次: sudo loginctl enable-linger \$USER)"
