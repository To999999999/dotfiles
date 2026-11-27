#!/usr/bin/env bash

set -u

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

readonly WG="/run/current-system/sw/bin/wg"
readonly FOLDER_SYNC="/run/current-system/sw/bin/folder-sync"
readonly FLOCK="/run/current-system/sw/bin/flock"

readonly WG_PEER_PUBLIC_KEY="auqb0WVA1Mba3/zw75AHjgBH+QwVwdrW5Kkbg2fSgD8="

readonly MOUNT_POINT="${HOME}/Backup"
readonly NFS_SOURCE="10.7.0.1:/Backup"
readonly NFS_OPTIONS="vers=4,resvport,proto=tcp,rw"

readonly LOG_DIRECTORY="${HOME}/Library/Logs/folder-sync"
readonly STATE_DIRECTORY="${HOME}/Library/Caches/folder-sync-swiftbar"
readonly SYNC_LOCK_FILE="${HOME}/Library/Caches/folder-sync/folder-sync.lock"

readonly OSASCRIPT="/usr/bin/osascript"
readonly OPEN="/usr/bin/open"
readonly GREP="/usr/bin/grep"
readonly DIRNAME="/usr/bin/dirname"
readonly TRUE="/usr/bin/true"

readonly MOUNT="/sbin/mount"
readonly MOUNT_NFS="/sbin/mount_nfs"
readonly UMOUNT="/sbin/umount"

readonly MKDIR="/bin/mkdir"
readonly DATE="/bin/date"
readonly SUDO="/usr/bin/sudo"

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

initialize() {
    "$MKDIR" -p "$STATE_DIRECTORY"
    "$MKDIR" -p "$("$DIRNAME" "$SYNC_LOCK_FILE")"
}

escape_applescript_string() {
    local value="$1"

    value=${value//\\/\\\\}
    value=${value//\"/\\\"}
    value=${value//$'\r'/}
    value=${value//$'\n'/\\n}

    printf '%s' "$value"
}

notify() {
    local title
    local message

    title="$(escape_applescript_string "$1")"
    message="$(escape_applescript_string "$2")"

    "$OSASCRIPT" \
        -e "display notification \"${message}\" with title \"${title}\"" \
        >/dev/null 2>&1 ||
        true
}

is_vpn_connected() {
    "$SUDO" -n "$WG" show 2>/dev/null |
        "$GREP" -Fq "peer: ${WG_PEER_PUBLIC_KEY}"
}

is_backup_mounted() {
    "$MOUNT" |
        "$GREP" -Fq " on ${MOUNT_POINT} "
}

is_sync_running() {
    # If the lock can be acquired, no synchronization owns it.
    if "$FLOCK" -n "$SYNC_LOCK_FILE" "$TRUE" 2>/dev/null; then
        return 1
    fi

    # The lock could not be acquired, so folder-sync currently owns it.
    return 0
}

# ---------------------------------------------------------------------------
# Synchronization
# ---------------------------------------------------------------------------

run_sync() {
    if ! is_vpn_connected; then
        notify "Folder Sync" "WireGuard is not connected."
        return 1
    fi

    if [[ ! -x "$FOLDER_SYNC" ]]; then
        notify \
            "Folder Sync" \
            "The folder-sync command is not installed."

        return 1
    fi

    if [[ ! -x "$FLOCK" ]]; then
        notify \
            "Folder Sync" \
            "The flock command is not installed."

        return 1
    fi

    if is_sync_running; then
        notify \
            "Folder Sync" \
            "A synchronization is already running."

        return 0
    fi

    "$FOLDER_SYNC" </dev/null >/dev/null 2>&1 &

    disown 2>/dev/null || true
}

# ---------------------------------------------------------------------------
# NFS actions
# ---------------------------------------------------------------------------

mount_backup() {
    if ! is_vpn_connected; then
        notify "Backup" "WireGuard is not connected."
        return 1
    fi

    if is_backup_mounted; then
        "$OPEN" "$MOUNT_POINT"
        return 0
    fi

    "$MKDIR" -p "$MOUNT_POINT"

    if "$SUDO" -n "$MOUNT_NFS" \
        -o "$NFS_OPTIONS" \
        "$NFS_SOURCE" \
        "$MOUNT_POINT"
    then
        notify "Backup" "Backup mounted successfully."
        "$OPEN" "$MOUNT_POINT"
        return 0
    fi

    notify "Backup Error" "Failed to mount Backup."
    return 1
}

open_backup() {
    if is_backup_mounted; then
        "$OPEN" "$MOUNT_POINT"
    else
        mount_backup
    fi
}

unmount_backup() {
    local quiet="${1:-false}"

    if ! is_backup_mounted; then
        return 0
    fi

    if "$SUDO" -n "$UMOUNT" "$MOUNT_POINT"; then
        if [[ "$quiet" != "true" ]]; then
            notify "Backup" "Backup unmounted successfully."
        fi

        return 0
    fi

    if [[ "$quiet" != "true" ]]; then
        notify "Backup Error" "Failed to unmount Backup."
    fi

    return 1
}

# ---------------------------------------------------------------------------
# Icon rendering
# ---------------------------------------------------------------------------

print_running_icon() {
    local frame

    frame=$(( $("$DATE" +%s) % 4 ))

    case "$frame" in
        0)
            printf '%s\n' "| sfimage=externaldrive.fill"
            ;;

        1)
            printf '%s\n' "| sfimage=arrow.clockwise"
            ;;

        2)
            printf '%s\n' "| sfimage=externaldrive.badge.timemachine"
            ;;

        *)
            printf '%s\n' "| sfimage=arrow.triangle.2.circlepath"
            ;;
    esac
}

print_idle_icon() {
    local backup_mounted="$1"

    if [[ "$backup_mounted" == "true" ]]; then
        printf '%s\n' \
            "| sfimage=externaldrive.fill.badge.checkmark"
    else
        printf '%s\n' \
            "| sfimage=externaldrive"
    fi
}

print_menu() {
    local backup_mounted=false
    local sync_running=false

    # Printing nothing makes the SwiftBar item disappear.
    if ! is_vpn_connected; then
        return 0
    fi

    if is_backup_mounted; then
        backup_mounted=true
    fi

    if is_sync_running; then
        sync_running=true
    fi

    if [[ "$sync_running" == "true" ]]; then
        print_running_icon
    else
        print_idle_icon "$backup_mounted"
    fi

    printf '%s\n' "---"

    if [[ "$sync_running" == "true" ]]; then
        printf '%s\n' \
            "Synchronization in progress… | sfimage=arrow.triangle.2.circlepath color=gray"
    else
        printf '%s\n' \
            "Update | sfimage=arrow.triangle.2.circlepath bash=\"$0\" param1=sync terminal=false refresh=true"
    fi

    printf '%s\n' \
        "Show Logs | sfimage=doc.text.magnifyingglass bash=\"$OPEN\" param1=\"$LOG_DIRECTORY\" terminal=false"

    printf '%s\n' "---"

    if [[ "$backup_mounted" == "true" ]]; then
        printf '%s\n' \
            "Open Backup | sfimage=folder bash=\"$0\" param1=open terminal=false refresh=true"

        printf '%s\n' \
            "Close Backup | sfimage=eject bash=\"$0\" param1=unmount terminal=false refresh=true"
    else
        printf '%s\n' \
            "Open Backup | sfimage=externaldrive.badge.plus bash=\"$0\" param1=mount terminal=false refresh=true"
    fi

    printf '%s\n' "---"
    printf '%s\n' "Refresh | refresh=true"
}

# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------

main() {
    initialize

    case "${1:-}" in
        sync)
            run_sync
            ;;

        mount)
            mount_backup
            ;;

        open)
            open_backup
            ;;

        unmount)
            unmount_backup false
            ;;

        unmount-quiet)
            unmount_backup true
            ;;

        "")
            print_menu
            ;;

        *)
            notify "Backup" "Unknown action: ${1}"
            return 2
            ;;
    esac
}

main "$@"
