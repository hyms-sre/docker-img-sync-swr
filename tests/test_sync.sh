#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

mkdir "$tmp_dir/bin"
cat > "$tmp_dir/bin/docker" <<'STUB'
#!/usr/bin/env bash
printf 'docker %s\n' "$*" >> "$CALL_LOG"
if [[ "$1" == "manifest" && "$2" == "inspect" ]]; then
  [[ "$3" == *"/existing:1" ]]
fi
STUB
cat > "$tmp_dir/bin/python" <<'STUB'
#!/usr/bin/env bash
printf 'python %s\n' "$*" >> "$CALL_LOG"
STUB
chmod +x "$tmp_dir/bin/docker" "$tmp_dir/bin/python"

run_sync() {
  local image="$1"
  : > "$tmp_dir/calls"
  printf '%s\n' "$image" > "$tmp_dir/images.txt"

  (
    cd "$tmp_dir"
    PATH="$tmp_dir/bin:$PATH" \
      CALL_LOG="$tmp_dir/calls" \
      SWR_REGION="cn-north-4" \
      SWR_AK="test-ak" \
      SWR_SK="test-sk" \
      SWR_ORGANIZATION="test-org" \
      bash "$repo_root/sync.sh"
  )
}

run_sync "existing:1"
if grep -q '^python ' "$tmp_dir/calls"; then
  printf 'Existing images must not update repository properties\n' >&2
  exit 1
fi
if grep -q '^docker push ' "$tmp_dir/calls"; then
  printf 'Existing images must not be pushed again\n' >&2
  exit 1
fi

run_sync "new:1"
grep -q '^docker push ' "$tmp_dir/calls"
grep -q '^python ./set_repo_public.py test-org new$' "$tmp_dir/calls"
