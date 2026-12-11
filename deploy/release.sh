#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
sha=$1
[[ "$sha" =~ ^[a-f0-9]{40}$ ]]
base=/data/mirinae-preview-631cad
state=/data/mirinae-demo-releases
project=mirinae-preview-631cad
env_file="$base/deploy/.env"
[[ -r "$env_file" && -f "$base/deploy/compose.yaml" ]]
mkdir -p "$state"
exec 9>"$state/.lock"
flock -n 9
previous="$base"
previous_tag=bootstrap
if [[ -f "$state/current" ]]; then
  read -r previous_tag < "$state/current"
  [[ "$previous_tag" =~ ^[a-f0-9]{40}$ ]]
  previous="$state/$previous_tag"
fi
candidate="$state/$sha"
if [[ "$previous_tag" == "$sha" ]]; then
  candidate="$previous"
elif [[ ! -d "$candidate/.git" ]]; then
  git init -q "$candidate"
fi
compose() {
  local dir="$1" tag="$2"
  shift 2
  MIRINAE_IMAGE_TAG="$tag" docker compose --env-file "$env_file" \
    --project-name "$project" -f "$dir/deploy/compose.yaml" "$@"
}
health() {
  for ((i=0; i<25; i++)); do
    if curl -fsS --max-time 2 http://127.0.0.1:18080/ | grep -q 'id="root"' &&
       compose "$1" "$2" exec -T web wget -qO- -T 2 http://api:8080/actuator/health | grep -q '"status":"UP"'; then
      return 0
    fi
    sleep 2
  done
  return 1
}
if [[ "$previous_tag" == "$sha" ]]; then
  health "$previous" "$previous_tag"
  echo MIRINAE_HEALTH_OK
  exit 0
fi
echo MIRINAE_BUILD
git -C "$candidate" fetch -q --depth 1 https://github.com/mxxdone/mirinae-market.git "$sha"
git -C "$candidate" checkout -q --detach FETCH_HEAD
[[ "$(git -C "$candidate" rev-parse HEAD)" == "$sha" ]]
# Check that the existing stateful services are healthy without replacing either one.
[[ "$(compose "$previous" "$previous_tag" ps --status running --services postgres redis | sort | tr '\n' ' ')" == "postgres redis " ]]
compose "$candidate" "$sha" build api web >/dev/null 2>&1
activated=0
rollback() {
  local rc=$?
  trap - EXIT
  if (( rc != 0 && activated == 1 )); then
    echo MIRINAE_ROLLBACK
    if compose "$previous" "$previous_tag" up -d --no-deps --no-build api web >/dev/null 2>&1 &&
       health "$previous" "$previous_tag"; then
      echo MIRINAE_ROLLBACK_OK
    else
      echo MIRINAE_ROLLBACK_FAILED
    fi
  fi
  exit "$rc"
}
trap rollback EXIT
echo MIRINAE_ACTIVATE
activated=1
compose "$candidate" "$sha" up -d --no-deps --no-build api web >/dev/null 2>&1
health "$candidate" "$sha"
printf '%s\n' "$sha" > "$state/current.next"
mv "$state/current.next" "$state/current"
activated=0
echo MIRINAE_HEALTH_OK
