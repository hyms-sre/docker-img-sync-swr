#!/usr/bin/env bash
set -euo pipefail

: "${SWR_REGION:?Set SWR_REGION to the Huawei Cloud region, for example cn-north-4}"
: "${SWR_AK:?Set SWR_AK to the Huawei Cloud access key ID}"
: "${SWR_SK:?Set SWR_SK to the Huawei Cloud secret access key}"
: "${SWR_ORGANIZATION:?Set SWR_ORGANIZATION to an organization created in SWR}"

registry="swr.${SWR_REGION}.myhuaweicloud.com"

# Huawei Cloud SWR's long-term Docker login password is HMAC-SHA256(AK, SK).
login_key="$(
  printf '%s' "$SWR_AK" |
    openssl dgst -binary -sha256 -hmac "$SWR_SK" |
    od -An -vtx1 |
    tr -d ' \n'
)"
printf '%s' "$login_key" |
  docker login --username "${SWR_REGION}@${SWR_AK}" --password-stdin "$registry"
unset login_key

while IFS= read -r line || [[ -n "$line" ]]; do
  image="${line%%#*}"
  image="$(printf '%s' "$image" | xargs)"
  [[ -z "$image" ]] && continue

  if [[ "$image" == *@* ]]; then
    printf 'Digest references are not supported; use a tagged image instead: %s\n' "$image" >&2
    exit 1
  fi

  last_component="${image##*/}"
  if [[ "$last_component" == *:* ]]; then
    tag="${last_component##*:}"
    source_name="${image%:*}"
  else
    tag="latest"
    source_name="$image"
  fi
  if [[ -z "$tag" || -z "$source_name" ]]; then
    printf 'Invalid image reference: %s\n' "$image" >&2
    exit 1
  fi

  # Exclude an explicitly specified source registry from the destination name.
  if [[ "$source_name" == */* ]]; then
    first_component="${source_name%%/*}"
    if [[ "$first_component" == *.* || "$first_component" == *:* || "$first_component" == "localhost" ]]; then
      source_name="${source_name#*/}"
    fi
  fi

  repository="${source_name//\//-}"
  target="${registry}/${SWR_ORGANIZATION}/${repository}:${tag}"

  if docker manifest inspect "$target" >/dev/null 2>&1; then
    printf 'Already present, skipping: %s\n' "$target"
  else
    source="${image}"
    if [[ "$last_component" != *:* ]]; then
      source="${image}:latest"
    fi

    printf 'Syncing %s -> %s\n' "$source" "$target"
    docker pull "$source"
    docker tag "$source" "$target"
    docker push "$target"

    printf 'Setting SWR repository public: %s/%s\n' "$SWR_ORGANIZATION" "$repository"
    python ./set_repo_public.py "$SWR_ORGANIZATION" "$repository"
  fi
done < images.txt
