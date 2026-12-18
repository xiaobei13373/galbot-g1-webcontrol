# Galbot SDK (aarch64) 环境配置
# 用法: source setup_galbot_sdk_env.sh
# 注意: 请搭配系统 python3 (/usr/bin/python3, Python 3.8) 使用，
#       conda 环境 (如 vlapy38) 自带的 libffi 与系统 libp11-kit 存在版本冲突。

_GALBOT_SDK_ROOT="/home/galbot/Documents/GalbotSDK/galbot_sdk/linux-aarch64-gcc940"

export PYTHONPATH="${_GALBOT_SDK_ROOT}/lib/python${PYTHONPATH:+:$PYTHONPATH}"
export LD_LIBRARY_PATH="${_GALBOT_SDK_ROOT}/lib:/home/galbot/galbot_deps${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
