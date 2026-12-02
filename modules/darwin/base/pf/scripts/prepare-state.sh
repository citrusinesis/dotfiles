#!/bin/sh

set -eu
umask 077

state_file=$1
current_anchor=$2
managed_pf_conf=$3
deny_rules=$4
default_pf_conf=$5
rule_directory=$6
reload_marker=$7
state_candidate=

if ! /usr/bin/printf '%s\n' "$current_anchor" | /usr/bin/grep -Eq '^[A-Za-z0-9_.-]+$'; then
  /usr/bin/printf 'Refusing to install an invalid PF anchor: %s\n' "$current_anchor" >&2
  exit 1
fi

if [ -f "$state_file" ]; then
  previous_anchor=$(/bin/cat "$state_file")
  if ! /usr/bin/printf '%s\n' "$previous_anchor" | /usr/bin/grep -Eq '^[A-Za-z0-9_.-]+$'; then
    /usr/bin/printf 'Refusing to replace an invalid managed PF anchor: %s\n' "$previous_anchor" >&2
    exit 1
  fi

  if [ "$previous_anchor" != "$current_anchor" ]; then
    /sbin/pfctl -a "com.apple/$previous_anchor" -F rules
    /sbin/pfctl -a "$previous_anchor" -F rules

    previous_anchor_path="/etc/pf.anchors/$previous_anchor"
    if [ -e "$previous_anchor_path.before-nix-darwin" ]; then
      /bin/mv -f "$previous_anchor_path.before-nix-darwin" "$previous_anchor_path"
    fi
  fi
fi

cleanup() {
  if [ -n "$state_candidate" ]; then
    /bin/rm -f "$state_candidate"
  fi
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

state_candidate=$(/usr/bin/mktemp "$state_file.XXXXXX")
/usr/bin/printf '%s\n' "$current_anchor" > "$state_candidate"
/bin/chmod 600 "$state_candidate"
/usr/sbin/chown root:wheel "$state_candidate"
/bin/mv -f "$state_candidate" "$state_file"
state_candidate=

pf_conf_backup=/etc/pf.conf.before-nix-darwin
previous_pf_conf="$rule_directory/managed-pf.conf"

# Preserve custom rules, but recognize both Apple's stock file and earlier managed generations.
if [ -e /etc/pf.conf ]; then
  current_hash=$(/usr/bin/shasum -a 256 /etc/pf.conf | /usr/bin/awk '{print $1}')
  if ! /usr/bin/cmp -s /etc/pf.conf "$managed_pf_conf" \
    && ! /usr/bin/cmp -s /etc/pf.conf "$default_pf_conf" \
    && ! { [ -f "$previous_pf_conf" ] && /usr/bin/cmp -s /etc/pf.conf "$previous_pf_conf"; } \
    && [ "$current_hash" != 6fb5b260918922ca5ca4dfb296967d8edb9c12f2c043f26b64590758441d682d ]; then
    if [ -e "$pf_conf_backup" ]; then
      /usr/bin/printf '%s\n' 'Refusing to overwrite the existing PF configuration backup.' >&2
      exit 1
    fi
    /bin/cp -pL /etc/pf.conf "$pf_conf_backup"
  fi
fi

anchor_path="/etc/pf.anchors/$current_anchor"
if [ -e "$anchor_path" ] && ! /usr/bin/cmp -s "$anchor_path" "$deny_rules" \
  && [ ! -L "$anchor_path" ] \
  && ! { [ -f "$rule_directory/managed-anchor" ] && /usr/bin/cmp -s "$anchor_path" "$rule_directory/managed-anchor"; }; then
  if [ -e "$anchor_path.before-nix-darwin" ]; then
    /usr/bin/printf '%s\n' 'Refusing to overwrite the existing PF anchor backup.' >&2
    exit 1
  fi
  /bin/cp -p "$anchor_path" "$anchor_path.before-nix-darwin"
fi

if ! /usr/bin/cmp -s /etc/pf.conf "$managed_pf_conf"; then
  /usr/bin/touch "$reload_marker"
fi

# Remove store links first so install always creates real boot-accessible files.
/bin/rm -f /etc/pf.conf "$anchor_path"
/usr/bin/install -o root -g wheel -m 0644 "$managed_pf_conf" /etc/pf.conf
/usr/bin/install -d -o root -g wheel -m 0755 /etc/pf.anchors
/usr/bin/install -o root -g wheel -m 0644 "$deny_rules" "$anchor_path"
/usr/bin/install -o root -g wheel -m 0644 "$managed_pf_conf" "$previous_pf_conf"
/usr/bin/install -o root -g wheel -m 0644 "$deny_rules" "$rule_directory/managed-anchor"
