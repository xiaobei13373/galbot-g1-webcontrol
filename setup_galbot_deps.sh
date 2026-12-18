#!/usr/bin/env bash
set -euo pipefail

DEPS_DIR="${HOME}/galbot_deps"
mkdir -p "${DEPS_DIR}"

LIBS=(
  libcore_proto.so.0
  libcrypto.so.3
  libembosa_basic_interface.so.2
  libembosa.so.9
  libfastcdr.so.2
  libfastrtps.so.2.14
  libfoonathan_memory-0.7.3.so
  libjpeg.so.62
  libopencv_core.so.409
  libopencv_imgcodecs.so.409
  libopencv_imgproc.so.409
  libpcl_common.so.1.13
  libperception_proto.so.0
  libprotobuf.so.25
  libsensor_proto.so.0
  libspatial_proto.so.0
  libspdlog.so.1.14
  libssl.so.3
  libtf2_base.so.2
  libtf2_embosa.so.2
  libtf2_proto.so.0
  libtinyxml2.so.10
)

SEARCH_DIRS=(
  /userdata/update/manual_update/lib
  /data/galbot/lib
)

missing=0
for lib in "${LIBS[@]}"; do
  if [[ -e "${DEPS_DIR}/${lib}" ]]; then
    continue
  fi
  found=""
  for dir in "${SEARCH_DIRS[@]}"; do
    if [[ -e "${dir}/${lib}" ]]; then
      found="${dir}/${lib}"
      break
    fi
  done
  if [[ -n "${found}" ]]; then
    ln -sf "${found}" "${DEPS_DIR}/${lib}"
  else
    echo "[WARN] 未在系统目录中找到 ${lib}" >&2
    missing=$((missing + 1))
  fi
done

echo "[OK] galbot_deps 软链接检查完毕 (${DEPS_DIR}), 缺失数: ${missing}"
