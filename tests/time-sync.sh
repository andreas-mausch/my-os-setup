#!/bin/sh
set -eu
mkdir -p "$TMPDIR/bin" "$TMPDIR/run"
sed "s|/run/|$TMPDIR/run/|g" "$1" > "$TMPDIR/dispatcher.sh"
printf '#!/bin/sh\necho restart >> "$TMPDIR/restarts"\n' > "$TMPDIR/bin/systemctl"
chmod +x "$TMPDIR/bin/systemctl"
export PATH="$TMPDIR/bin:$PATH"
script=$TMPDIR/dispatcher.sh
file=$TMPDIR/run/systemd/timesyncd.conf.d/50-dhcp-eth0.conf

# Documentation-only addresses, never personal network addresses.
export DHCP4_NTP_SERVERS=192.0.2.1 DHCP6_DHCP6_NTP_SERVERS=2001:db8::1
sh "$script" eth0 up
grep -Fx 'NTP=2001:db8::1 192.0.2.1' "$file"
sh "$script" eth0 dhcp6-change
test "$(wc -l < "$TMPDIR/restarts")" -eq 1
sh "$script" wlan0 up
sh "$script" eth0 down
test ! -e "$file"
test -e "$TMPDIR/run/systemd/timesyncd.conf.d/50-dhcp-wlan0.conf"
unset DHCP4_NTP_SERVERS DHCP6_DHCP6_NTP_SERVERS
sh "$script" wlan0 dhcp4-change
test ! -e "$TMPDIR/run/systemd/timesyncd.conf.d/50-dhcp-wlan0.conf"
sh "$script" eth0 up
test ! -e "$file"

# Refresh skips non-interface device paths and still handles later interfaces.
cat > "$TMPDIR/bin/nmcli" <<'EOF'
#!/bin/sh
case "$*" in
    '-g DEVICE device status')
        printf '%s\n' wlan0 /net/connman/iwd/0 eth0
        ;;
    '--escape no -g DHCP4.OPTION,DHCP6.OPTION device show wlan0')
        printf '%s\n' 'ntp_servers = 192.0.2.2'
        ;;
    '--escape no -g DHCP4.OPTION,DHCP6.OPTION device show eth0')
        printf '%s\n' 'dhcp6_ntp_servers = 2001:db8::2'
        ;;
    *) exit 1 ;;
esac
EOF
chmod +x "$TMPDIR/bin/nmcli"
restarts=$(wc -l < "$TMPDIR/restarts")
sh "$script" --refresh
grep -Fx 'NTP=192.0.2.2' "$TMPDIR/run/systemd/timesyncd.conf.d/50-dhcp-wlan0.conf"
grep -Fx 'NTP=2001:db8::2' "$file"
test "$(wc -l < "$TMPDIR/restarts")" -eq "$((restarts + 1))"
sh "$script" --refresh
test "$(wc -l < "$TMPDIR/restarts")" -eq "$((restarts + 1))"
