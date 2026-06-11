#!/bin/sh

set -eu

repo_root="$(git rev-parse --show-toplevel)"
cd "${repo_root}"

public_file_list="$(mktemp)"
scan_file_list="$(mktemp)"
trap 'rm -f "${public_file_list}" "${scan_file_list}"' EXIT INT TERM HUP

git ls-files -z --cached --others --exclude-standard > "${public_file_list}"

while IFS= read -r -d '' file_path; do
  case "${file_path}" in
    Scripts/audit-public-release.sh)
      ;;
    *)
      printf '%s\0' "${file_path}" >> "${scan_file_list}"
      ;;
  esac
done < "${public_file_list}"

fail() {
  echo "error: $1" >&2
  exit 1
}

require_ignored() {
  path="$1"
  git check-ignore -q "${path}" || fail "${path} must stay ignored by git."
}

check_pattern_absent() {
  pattern="$1"
  description="$2"

  if xargs -0 rg -n -i --color never "${pattern}" < "${scan_file_list}" >/tmp/position-broadcaster-audit-match.$$ 2>/dev/null; then
    cat /tmp/position-broadcaster-audit-match.$$ >&2
    rm -f /tmp/position-broadcaster-audit-match.$$
    fail "${description}"
  fi

  rm -f /tmp/position-broadcaster-audit-match.$$
}

require_ignored "Config/LocalSecrets.xcconfig"
require_ignored "Config/LocalSecrets"
require_ignored "Vendor.noindex"

while IFS= read -r -d '' file_path; do
  case "${file_path}" in
    *.pem|*.crt|*.key|*.p12|*.mobileprovision)
      fail "Sensitive credential file appears in the public tree: ${file_path}"
      ;;
  esac
done < "${public_file_list}"

legacy_brand_pattern='tia''mi|tia''mi networks'
check_pattern_absent "${legacy_brand_pattern}" "Found legacy organization branding or topic content in the public tree."
check_pattern_absent '-----BEGIN (CERTIFICATE|RSA PRIVATE KEY|PRIVATE KEY|EC PRIVATE KEY)-----' "Found certificate or private key material in the public tree."

while IFS= read -r -d '' file_path; do
  case "${file_path}" in
    Config/OpenSourceDefaults.xcconfig|Config/LocalSecrets.example.xcconfig)
      ;;
    *)
      if rg -n --color never '^PB_(MQTT_ENDPOINT|MQTT_TOPIC|CLIENT_CERT_FILE|PRIVATE_KEY_FILE|ROOT_CA_FILE)[[:space:]]*=' "${file_path}" >/dev/null 2>&1; then
        fail "Unexpected tracked config assignment found in ${file_path}"
      fi
      ;;
  esac
done < "${public_file_list}"

for expected_line in \
  'PB_MQTT_ENDPOINT =' \
  'PB_MQTT_TOPIC =' \
  'PB_CLIENT_CERT_FILE =' \
  'PB_PRIVATE_KEY_FILE =' \
  'PB_ROOT_CA_FILE ='
do
  rg -qx --color never "${expected_line}" Config/OpenSourceDefaults.xcconfig >/dev/null || \
    fail "Config/OpenSourceDefaults.xcconfig must keep blank public defaults."
done

for expected_line in \
  'PB_MQTT_ENDPOINT = your-account-prefix-ats.iot.us-west-2.amazonaws.com' \
  'PB_MQTT_TOPIC = your/project/ground-truth/gps' \
  'PB_CLIENT_CERT_FILE = device.pem.crt' \
  'PB_PRIVATE_KEY_FILE = private.pem.key' \
  'PB_ROOT_CA_FILE = Amazon-root-CA-1.pem'
do
  rg -qx --color never "${expected_line}" Config/LocalSecrets.example.xcconfig >/dev/null || \
    fail "Config/LocalSecrets.example.xcconfig must keep the documented placeholder values."
done

echo "Public release audit passed."
