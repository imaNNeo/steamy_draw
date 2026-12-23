#!/usr/bin/env bash
# Signs release APKs and app bundles with the store key, or stops with a clear
# reason.
#
#   tool/sign_apk.sh check                    opens the key and checks it is the store key
#   tool/sign_apk.sh sign <in-dir> <out-dir>  signs every APK and .aab of <in-dir> into <out-dir>
#
# An .aab is copied as it is, with a .bin file next to it that holds the
# signatures for Cafe Bazaar. That needs Bazaar's bundlesigner jar, whose path is
# in BUNDLE_SIGNER.
#
# Reads KEYSTORE_BASE64, KEYSTORE_PASSWORD, KEY_ALIAS, KEY_PASSWORD and
# EXPECTED_CERT_SHA256 from the environment. The passwords are only ever passed
# on by variable name, so they don't show up in logs or process lists.
set -euo pipefail

fail() {
  echo "::error::$1"
  exit 1
}

missing=()
for name in KEYSTORE_BASE64 KEYSTORE_PASSWORD KEY_ALIAS KEY_PASSWORD; do
  [[ -n "${!name:-}" ]] || missing+=("$name")
done
((${#missing[@]} == 0)) || fail "Missing repository secrets: ${missing[*]}"
[[ -n "${EXPECTED_CERT_SHA256:-}" ]] || fail "EXPECTED_CERT_SHA256 is not set"

normalize() { tr -d ':[:space:]' | tr '[:upper:]' '[:lower:]'; }
expected=$(normalize <<<"$EXPECTED_CERT_SHA256")

umask 077
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
keystore="$work/release.keystore"

base64 --decode --ignore-garbage <<<"$KEYSTORE_BASE64" >"$keystore" 2>/dev/null ||
  fail "KEYSTORE_BASE64 is not valid base64"

check_key() {
  local store=(-keystore "$keystore" -storepass:env KEYSTORE_PASSWORD)

  keytool -list "${store[@]}" >/dev/null 2>&1 ||
    fail "The keystore does not open: KEYSTORE_PASSWORD is wrong or KEYSTORE_BASE64 is incomplete"
  keytool -exportcert "${store[@]}" -alias "$KEY_ALIAS" -file "$work/cert.der" >/dev/null 2>&1 ||
    fail "The keystore has no key with the name in KEY_ALIAS"
  # Making a certificate request needs the private key, so it tests KEY_PASSWORD.
  keytool -certreq "${store[@]}" -alias "$KEY_ALIAS" -keypass:env KEY_PASSWORD \
    -file "$work/request.csr" >/dev/null 2>&1 ||
    fail "KEY_PASSWORD does not open the key"

  local actual
  actual=$(sha256sum "$work/cert.der" | cut -d' ' -f1)
  [[ "$actual" == "$expected" ]] ||
    fail "This is not the store key: its certificate is $actual, expected $expected"
  echo "The key opens and is the store key."
}

# Stops unless every signer of the APK is the store key, not just one of them.
verify_apk() {
  local apksigner=$1 apk=$2 certs
  certs=$("$apksigner" verify --print-certs "$apk" |
    sed -n 's/.*certificate SHA-256 digest: //p' | sort -u)
  [[ "$certs" == "$expected" ]]
}

find_apksigner() {
  local sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
  find "$sdk/build-tools" -mindepth 2 -maxdepth 2 -name apksigner | sort -V | tail -1
}

sign_all() {
  local in_dir=$1 out_dir=$2 apksigner apk bundle out
  apksigner=$(find_apksigner)
  [[ -n "$apksigner" ]] || fail "apksigner was not found in the Android SDK"

  shopt -s nullglob
  local apks=("$in_dir"/*.apk) bundles=("$in_dir"/*.aab)
  ((${#apks[@]} + ${#bundles[@]} > 0)) || fail "There is no APK or bundle in $in_dir"

  mkdir -p "$out_dir"
  for apk in "${apks[@]}"; do
    out="$out_dir/$(basename "$apk")"
    # Replaces the debug signature that the build put on.
    "$apksigner" sign --ks "$keystore" --ks-key-alias "$KEY_ALIAS" \
      --ks-pass env:KEYSTORE_PASSWORD --key-pass env:KEY_PASSWORD \
      --v4-signing-enabled false --out "$out" "$apk"

    if ! verify_apk "$apksigner" "$out"; then
      rm -f "$out"
      fail "$(basename "$apk") is not signed with the store key"
    fi
    chmod 644 "$out"
    echo "Signed and verified $(basename "$out")"
  done

  for bundle in "${bundles[@]}"; do
    sign_bundle "$apksigner" "$bundle" "$out_dir"
  done
}

sign_bundle() {
  local apksigner=$1 bundle=$2 out_dir=$3 name apk apks
  name=$(basename "$bundle" .aab)
  [[ -f "${BUNDLE_SIGNER:-}" ]] || fail "BUNDLE_SIGNER is not the path of the bundlesigner jar"

  # The tool names the .bin after the bundle, but only up to the first dot.
  cp "$bundle" "$work/bundle.aab"
  java -jar "$BUNDLE_SIGNER" genbin --bundle "$work/bundle.aab" --bin "$work/bin" \
    --v2-signing-enabled true --v3-signing-enabled false \
    --ks "$keystore" --ks-key-alias "$KEY_ALIAS" \
    --ks-pass env:KEYSTORE_PASSWORD --key-pass env:KEY_PASSWORD

  # Do what Bazaar does with the two files, and check every APK that comes out.
  java -jar "$BUNDLE_SIGNER" signbundle --bundle "$work/bundle.aab" \
    --bin "$work/bin/bundle.bin" --out "$work/apks"
  apks=("$work/apks"/*.apk)
  ((${#apks[@]} > 0)) || fail "No APK could be made from $name.aab"
  for apk in "${apks[@]}"; do
    verify_apk "$apksigner" "$apk" ||
      fail "$(basename "$apk") from $name.aab is not signed with the store key"
  done

  cp "$work/bundle.aab" "$out_dir/$name.aab"
  cp "$work/bin/bundle.bin" "$out_dir/$name.bin"
  chmod 644 "$out_dir/$name.aab" "$out_dir/$name.bin"
  rm -rf "$work/bundle.aab" "$work/bin" "$work/apks"
  echo "Signed $name.aab and verified the ${#apks[@]} APKs made from it"
}

case "${1:-}" in
  check) check_key ;;
  sign)
    [[ $# -eq 3 ]] || fail "Usage: sign_apk.sh sign <in-dir> <out-dir>"
    check_key
    sign_all "$2" "$3"
    ;;
  *) fail "Usage: sign_apk.sh check | sign <in-dir> <out-dir>" ;;
esac
