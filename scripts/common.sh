#!/usr/bin/env bash
# Shared helpers for installation scripts.

DRY_RUN="${DRY_RUN:-false}"

log() {
    printf '[INFO] %s\n' "$*"
}

warn() {
    printf '[WARN] %s\n' "$*" >&2
}

die() {
    printf '[ERROR] %s\n' "$*" >&2
    exit 1
}

run_cmd() {
    if [[ "$DRY_RUN" == "true" ]]; then
        printf '[DRY-RUN] %s\n' "$*"
        return 0
    fi
    "$@"
}

load_config() {
    local config_file="$1"
    if [[ -f "$config_file" ]]; then
        # shellcheck disable=SC1090
        source "$config_file"
    else
        warn "Config file not found: $config_file (using built-in defaults)"
    fi
}

parse_common_args() {
    local usage_fn="$1"
    shift
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -n|--dry-run)
                DRY_RUN="true"
                shift
                ;;
            -h|--help)
                "$usage_fn"
                exit 0
                ;;
            *)
                die "Unknown option: $1 (use --help for usage)"
                ;;
        esac
    done
}
