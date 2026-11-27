#!/bin/sh

set -eu

readonly WG="/run/current-system/sw/bin/wg"
readonly WG_QUICK="/run/current-system/sw/bin/wg-quick"

# Your WireGuard peer public key.
readonly WG_PEER_PUBLIC_KEY="auqb0WVA1Mba3/zw75AHjgBH+QwVwdrW5Kkbg2fSgD8="

readonly BACKUP_PLUGIN="$HOME/.config/swiftbar/backup.1s.sh"

is_connected() {
    sudo -n "$WG" show 2>/dev/null |
        grep -Fq "peer: ${WG_PEER_PUBLIC_KEY}"
}

escape_applescript() {
    printf '%s' "$1" |
        sed \
            -e 's/\\/\\\\/g' \
            -e 's/"/\\"/g'
}

show_info() {
    INFO="$(sudo "$WG" show)"
    INFO="$(escape_applescript "$INFO")"

    osascript <<EOF
display dialog "$INFO" buttons {"OK"} default button "OK" with title "WireGuard Info"
EOF
}

disconnect() {
    #
    # Ask the Backup plugin to quietly unmount the NFS share first.
    #
    if [ -x "$BACKUP_PLUGIN" ]; then
        if ! "$BACKUP_PLUGIN" unmount-quiet; then
            osascript \
                -e 'display notification "Backup is still mounted." with title "WireGuard"' \
                -e 'display notification "Disconnect cancelled." with title "WireGuard"' \
                >/dev/null 2>&1

            exit 1
        fi
    fi

    sudo "$WG_QUICK" down wg0
}

connect() {
    sudo "$WG_QUICK" up wg0
}

case "${1:-}" in
    toggle)
        if is_connected; then
            disconnect
        else
            connect
        fi
        exit 0
        ;;

    info)
        show_info
        exit 0
        ;;
esac

if is_connected; then
    echo ":house.fill: | symbolize=true size=15"
    echo "---"
    echo "Disconnect | bash=\"$0\" param1=toggle terminal=false refresh=true"
else
    echo ":house.slash.fill: | symbolize=true size=15"
    echo "---"
    echo "Connect | bash=\"$0\" param1=toggle terminal=false refresh=true"
fi

echo "Infos | bash=\"$0\" param1=info terminal=false refresh=false"
echo "---"
echo "Refresh | refresh=true"
