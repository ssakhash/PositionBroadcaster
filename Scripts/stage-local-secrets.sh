#!/bin/sh

set -eu

LOCAL_SECRETS_DIR="${SRCROOT}/Config/LocalSecrets"
LOCAL_SECRETS_XCCONFIG="${SRCROOT}/Config/LocalSecrets.xcconfig"
DESTINATION_DIR="${TARGET_BUILD_DIR}/${UNLOCALIZED_RESOURCES_FOLDER_PATH}/Secrets"
APP_INFO_PLIST="${TARGET_BUILD_DIR}/${INFOPLIST_PATH}"

missing_setting() {
  setting_name="$1"
  echo "error: Missing ${setting_name}. Copy Config/LocalSecrets.example.xcconfig to Config/LocalSecrets.xcconfig and provide the required value." >&2
  exit 1
}

load_setting_from_xcconfig() {
  setting_name="$1"

  if [ ! -f "${LOCAL_SECRETS_XCCONFIG}" ]; then
    missing_setting "${setting_name}"
  fi

  sed -n "s/^${setting_name}[[:space:]]*=[[:space:]]*//p" "${LOCAL_SECRETS_XCCONFIG}" | tail -n 1
}

require_setting() {
  setting_name="$1"
  eval "setting_value=\${${setting_name}:-}"
  if [ -z "${setting_value}" ]; then
    setting_value="$(load_setting_from_xcconfig "${setting_name}")"
  fi
  if [ -z "${setting_value}" ]; then
    missing_setting "${setting_name}"
  fi

  eval "${setting_name}=\${setting_value}"
}

set_info_plist_value() {
  key="$1"
  value="$2"

  /usr/libexec/PlistBuddy -c "Set :${key} ${value}" "${APP_INFO_PLIST}" >/dev/null 2>&1 || \
    /usr/libexec/PlistBuddy -c "Add :${key} string ${value}" "${APP_INFO_PLIST}" >/dev/null
}

require_filename_only() {
  setting_name="$1"
  eval "file_name=\${${setting_name}:-}"
  case "${file_name}" in
    */*)
      echo "error: ${setting_name} must be a file name only. Place the file in Config/LocalSecrets/ and reference it without a path." >&2
      exit 1
      ;;
  esac
}

stage_secret_file() {
  setting_name="$1"
  require_filename_only "${setting_name}"
  eval "file_name=\${${setting_name}:-}"
  source_path="${LOCAL_SECRETS_DIR}/${file_name}"
  destination_path="${DESTINATION_DIR}/${file_name}"

  if [ ! -f "${source_path}" ]; then
    echo "error: Missing ${source_path}. Add the file to Config/LocalSecrets/ before building." >&2
    exit 1
  fi

  cp -f "${source_path}" "${destination_path}"
}

require_setting "PB_MQTT_ENDPOINT"
require_setting "PB_MQTT_TOPIC"
require_setting "PB_CLIENT_CERT_FILE"
require_setting "PB_PRIVATE_KEY_FILE"
require_setting "PB_ROOT_CA_FILE"

mkdir -p "${DESTINATION_DIR}"

stage_secret_file "PB_CLIENT_CERT_FILE"
stage_secret_file "PB_PRIVATE_KEY_FILE"
stage_secret_file "PB_ROOT_CA_FILE"

set_info_plist_value "PositionBroadcasterMQTTEndpoint" "${PB_MQTT_ENDPOINT}"
set_info_plist_value "PositionBroadcasterMQTTTopic" "${PB_MQTT_TOPIC}"
set_info_plist_value "PositionBroadcasterClientCertificateFile" "${PB_CLIENT_CERT_FILE}"
set_info_plist_value "PositionBroadcasterPrivateKeyFile" "${PB_PRIVATE_KEY_FILE}"
set_info_plist_value "PositionBroadcasterRootCAFile" "${PB_ROOT_CA_FILE}"

touch "${DESTINATION_DIR}/.staged-local-secrets"
