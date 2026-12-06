#!/usr/bin/env bash
set -eo pipefail

APPS_DIR="${OWNCLOUD_VOLUME_APPS:-/mnt/data/apps}"
CONFIG_DIR="${OWNCLOUD_VOLUME_CONFIG:-/mnt/data/config}"
TARGET_DIR="${APPS_DIR}/onlyoffice"
DYNAMIC_TRUSTED_FILE="${CONFIG_DIR}/99-trusted-domains.config.php"

# Copy the pre-baked ONLYOFFICE app into the persistent apps volume on first run
# (or whenever it is missing from /mnt/data/apps).
if [[ ! -d "${TARGET_DIR}" ]]; then
  echo "Installing pre-baked ONLYOFFICE connector app into ${TARGET_DIR}..."
  mkdir -p "${APPS_DIR}"
  if [[ -d "/opt/onlyoffice/onlyoffice/appinfo" ]]; then
    cp -a /opt/onlyoffice/onlyoffice "${TARGET_DIR}"
  elif [[ -d "/opt/onlyoffice/appinfo" ]]; then
    cp -a /opt/onlyoffice "${TARGET_DIR}"
  else
    echo "ERROR: Pre-baked ONLYOFFICE app files not found under /opt/onlyoffice" >&2
    exit 1
  fi
  chown -R www-data:www-data "${TARGET_DIR}"
fi

# Allow access from any IP/domain when OWNCLOUD_ALLOW_ANY_DOMAIN=true by writing a
# drop-in *.config.php override that trusts the incoming forwarded Host header.
if [[ "${OWNCLOUD_ALLOW_ANY_DOMAIN:-true}" == "true" ]]; then
  mkdir -p "${CONFIG_DIR}"
  cat <<'EOF' > "${DYNAMIC_TRUSTED_FILE}"
<?php
// Managed by 90-onlyoffice.sh when OWNCLOUD_ALLOW_ANY_DOMAIN=true
if (!empty($_SERVER['HTTP_X_FORWARDED_HOST']) || !empty($_SERVER['HTTP_HOST'])) {
    $dynamicHosts = ['proxy', 'localhost', '127.0.0.1'];
    if (!empty($_SERVER['HTTP_X_FORWARDED_HOST'])) {
        foreach (explode(',', $_SERVER['HTTP_X_FORWARDED_HOST']) as $hostEntry) {
            $hostEntry = trim($hostEntry);
            if ($hostEntry !== '' && strpos($hostEntry, '/') === false) {
                $dynamicHosts[] = $hostEntry;
            }
        }
    }
    if (!empty($_SERVER['HTTP_HOST'])) {
        $hostEntry = trim($_SERVER['HTTP_HOST']);
        if ($hostEntry !== '' && strpos($hostEntry, '/') === false) {
            $dynamicHosts[] = $hostEntry;
        }
    }
    $CONFIG = [
        'trusted_domains' => array_values(array_unique($dynamicHosts)),
    ];
}
EOF
  chown www-data:www-data "${DYNAMIC_TRUSTED_FILE}"
  chmod 0640 "${DYNAMIC_TRUSTED_FILE}"
else
  rm -f "${DYNAMIC_TRUSTED_FILE}"
fi

echo "Enabling ONLYOFFICE app..."
occ --no-warnings app:enable -n onlyoffice

echo "Configuring ONLYOFFICE integration settings..."
occ --no-warnings config:system:set onlyoffice DocumentServerUrl --value="${ONLYOFFICE_PUBLIC_URL:-/ds-vpath/}"
occ --no-warnings config:system:set onlyoffice DocumentServerInternalUrl --value="${ONLYOFFICE_INTERNAL_URL:-http://onlyoffice/}"
occ --no-warnings config:system:set onlyoffice StorageUrl --value="${ONLYOFFICE_STORAGE_URL:-http://proxy/}"
occ --no-warnings config:system:set onlyoffice allow_local_address --type=boolean --value=true
occ --no-warnings config:system:set onlyoffice verify_peer_off --type=boolean --value="${ONLYOFFICE_VERIFY_PEER_OFF:-false}"

if [[ -n "${ONLYOFFICE_JWT_SECRET:-}" ]]; then
  occ --no-warnings config:system:set onlyoffice jwt_secret --value="${ONLYOFFICE_JWT_SECRET}"
fi

occ --no-warnings config:system:set onlyoffice jwt_header --value="${ONLYOFFICE_JWT_HEADER:-AuthorizationJwt}"

# Make ONLYOFFICE the default document editor for Office, OpenDocument, text, and PDF formats.
if [[ "${ONLYOFFICE_FORCE_DEFAULT_FORMATS:-true}" == "true" ]] || [[ -z "$(occ --no-warnings config:app:get onlyoffice defFormats 2>/dev/null || true)" ]]; then
  echo "Setting ONLYOFFICE as the default document editor..."
  occ --no-warnings config:app:set onlyoffice defFormats --value='{"docx":true,"xlsx":true,"pptx":true,"odt":true,"ods":true,"odp":true,"doc":true,"xls":true,"ppt":true,"rtf":true,"csv":true,"txt":true,"pdf":true,"docxf":true,"oform":true,"vsdx":true}'
  occ --no-warnings config:app:set onlyoffice editFormats --value='{"csv":true,"txt":true,"rtf":true,"odt":true,"ods":true,"odp":true}'
  occ --no-warnings config:app:set onlyoffice sameTab --value="${ONLYOFFICE_SAME_TAB:-false}"
fi
