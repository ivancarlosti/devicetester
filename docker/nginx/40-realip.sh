#!/bin/sh
# Render the ngx_http_realip_module configuration from the runtime environment.
#
# The official nginx entrypoint runs every executable in /docker-entrypoint.d/
# before starting nginx, so this hook regenerates the file on each container
# start (editing docker/.env and recreating the container is enough).
set -eu

conf=/etc/nginx/conf.d/realip.conf
hops="${TRUSTED_PROXY_HOPS:-0}"
proxies="${TRUSTED_PROXIES:-}"

case "$hops" in
    ''|*[!0-9]*)
        echo "40-realip.sh: TRUSTED_PROXY_HOPS must be a non-negative integer, got '${hops}'" >&2
        exit 1
        ;;
esac

{
    if [ -n "$proxies" ]; then
        # TRUSTED_PROXIES is the precise option: comma- or space-separated IPs
        # and CIDRs of the reverse proxies. Recursive search walks the
        # X-Forwarded-For chain from the right and stops at the first address
        # that is not a proxy, which is the real client.
        printf '%s\n' "$proxies" | tr ',' ' ' | tr -s ' \t' '\n' | while IFS= read -r cidr; do
            [ -n "$cidr" ] && printf 'set_real_ip_from %s;\n' "$cidr"
        done
        printf 'real_ip_header X-Forwarded-For;\n'
        printf 'real_ip_recursive on;\n'
    elif [ "$hops" -gt 0 ]; then
        # No proxy addresses were given. nginx cannot count hops, so trust the
        # forwarding chain and replace the client address with the last entry
        # (the address added by the proxy that talks to this container).
        # Set TRUSTED_PROXIES when there is more than one proxy hop.
        printf 'set_real_ip_from 0.0.0.0/0;\n'
        printf 'set_real_ip_from ::/0;\n'
        printf 'real_ip_header X-Forwarded-For;\n'
        printf 'real_ip_recursive off;\n'
    fi
    # hops=0: write an empty file, meaning forwarded headers are ignored and
    # the TCP peer stays the client address.
} > "$conf"
