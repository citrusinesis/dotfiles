#!/bin/sh

set -eu

state_file=$1
token_file=$2
lock_file=$3
default_pf_conf=$4
lock_attempts=0

if [ ! -f "$state_file" ]; then
  exit 0
fi

while ! /usr/bin/shlock -p "$$" -f "$lock_file"; do
  lock_attempts=$((lock_attempts + 1))
  if [ "$lock_attempts" -ge 30 ]; then
    /usr/bin/printf 'Timed out waiting for the PF activation lock: %s\n' "$lock_file" >&2
    exit 1
  fi
  /bin/sleep 1
done
trap '/bin/rm -f "$lock_file"' EXIT
trap 'exit 1' HUP INT TERM

managed_anchor=$(/bin/cat "$state_file")
if ! /usr/bin/printf '%s\n' "$managed_anchor" | /usr/bin/grep -Eq '^[A-Za-z0-9_.-]+$'; then
  /usr/bin/printf 'Refusing to clean an invalid managed PF anchor: %s\n' "$managed_anchor" >&2
  exit 1
fi

runtime_anchor="com.apple/$managed_anchor"
legacy_top_level_anchor="$managed_anchor"
anchor_path="/etc/pf.anchors/$managed_anchor"
anchor_backup="$anchor_path.before-nix-darwin"
pf_conf_backup=/etc/pf.conf.before-nix-darwin

flush_current_and_legacy_anchors() {
  /sbin/pfctl -a "$runtime_anchor" -F rules
  /sbin/pfctl -a "$legacy_top_level_anchor" -F rules
}

restore_and_validate_pf_conf_before_removing_backup() {
  /bin/rm -f /etc/pf.conf
  if [ -e "$pf_conf_backup" ]; then
    /bin/cp -p "$pf_conf_backup" /etc/pf.conf
  else
    /usr/bin/install -o root -g wheel -m 0644 "$default_pf_conf" /etc/pf.conf
  fi

  /bin/rm -f "$anchor_path"
  if [ -e "$anchor_backup" ]; then
    /bin/mv -f "$anchor_backup" "$anchor_path"
  fi

  /sbin/pfctl -q -nf /etc/pf.conf
  /sbin/pfctl -q -f /etc/pf.conf
}

release_owned_pf_enable_token() {
  if [ -f "$token_file" ]; then
    enable_token=$(/bin/cat "$token_file")
    if ! /usr/bin/printf '%s\n' "$enable_token" | /usr/bin/grep -Eq '^[0-9]+$'; then
      /usr/bin/printf '%s\n' 'Refusing to release an invalid PF enable token' >&2
      exit 1
    fi

    /sbin/pfctl -X "$enable_token"
    /bin/rm -f "$token_file"
  fi
}

flush_current_and_legacy_anchors
restore_and_validate_pf_conf_before_removing_backup
release_owned_pf_enable_token

/bin/rm -f "$pf_conf_backup"
/usr/bin/find /var/log -maxdepth 1 -type f \
  \( -name 'pf-tailscale.log' -o -name 'pf-tailscale.log.[0-9]*' \) -delete
/bin/rm -f /Library/Scripts/nix-darwin/pf-tailscale-*
/bin/rm -rf "/Library/Application Support/nix-darwin/pf-tailscale"
/bin/rm -f /var/run/pf-tailscale.last-anchor /var/run/pf-tailscale.reload-main
/bin/rm -f "$state_file"
