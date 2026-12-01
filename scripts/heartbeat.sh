#!/bin/bash
source /usr/local/bin/send_telegram.sh

STORCLI="/opt/MegaRAID/storcli/storcli64"
HOST=$(hostname)
DATE=$(date '+%Y-%m-%d %H:%M:%S')
LAST_HEARTBEAT=$(cat "$HEARTBEAT_FLAG" 2>/dev/null)
TODAY=$(date +%Y-%m-%d)
HEARTBEAT_FLAG="/var/lib/heartbeat.flag"

# Envoie une seule fois par jour, entre 8 h et 9 h
if [ "$(date +%H)" = "08" ] && [ "$LAST_HEARTBEAT" != "$TODAY" ]; then
    echo "$TODAY" > "$HEARTBEAT_FLAG"

    TABLE=$($STORCLI /c0 /eall /sall show 2>/dev/null | awk '
        /EID:Slt/ { print "EID:Slt  DID  State  Size     Intf  Med  Model"; next }
        /^[0-9]+:[0-9]+/ { printf "%-8s %-4s %-6s %-4s %-4s %-4s %s\n", $1, $2, $3, $5" "$6, $7, $8, $12 }
    ')

    MSG=" <b>Serveur opérationnel</b>%0A"
    MSG+=" Serveur : <code>${HOST}</code>%0A"
    MSG+="<pre>${TABLE}</pre>%0A"
    MSG+="🕒 Date : ${DATE}"
    send_telegram "$MSG"
fi
