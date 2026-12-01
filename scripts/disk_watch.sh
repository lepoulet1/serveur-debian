#!/bin/bash
source /usr/local/bin/send_telegram.sh

STORCLI="/opt/MegaRAID/storcli/storcli64"
HOST=$(hostname)
STATE_FILE="/var/lib/disk_watch_sel.lastid"
[ -f "$STATE_FILE" ] || touch "$STATE_FILE"

# Récupère l'ID de la dernière entrée du SEL (journal matériel de l'IMM2)
get_last_id() {
    sudo ipmitool sel list 2>/dev/null | tail -1 | awk -F'|' '{print $1}' | tr -d ' '
}

# Initialisation : mémorise la dernière entrée connue
LAST_ID=$(cat "$STATE_FILE")
if [ -z "$LAST_ID" ]; then
    LAST_ID=$(get_last_id)
    echo "$LAST_ID" > "$STATE_FILE"
fi

while true; do
    CURRENT_ID=$(get_last_id)

    if [ -n "$CURRENT_ID" ] && [ "$CURRENT_ID" != "$LAST_ID" ]; then
        # Récupère les nouvelles entrées (toutes celles après LAST_ID)
        NEW_LINES=$(sudo ipmitool sel list 2>/dev/null | awk -v last="$LAST_ID" '
            BEGIN { found=0 }
            {
                id = $1
                if (found) { print }
                if (id == last) { found=1 }
            }
        ')

        # Si la dernière ligne n'a pas été trouvée (SEL vidé ou rotation), on prend les 10 dernières
        if [ -z "$NEW_LINES" ]; then
            NEW_LINES=$(sudo ipmitool sel list 2>/dev/null | tail -n 10)
        fi

        # Ne notifie que si l'événement concerne l'insertion d'un disque
        if echo "$NEW_LINES" | grep -qiE "Drive Present.*Asserted"; then
            sleep 5
            DATE=$(date '+%Y-%m-%d %H:%M:%S')
            TABLE=$($STORCLI /c0 /eall /sall show 2>/dev/null | awk '
                /EID:Slt/ { print "EID:Slt  DID  State  Size     Intf  Med  Model"; next }
                /^[0-9]+:[0-9]+/ { printf "%-8s %-4s %-6s %-4s %-4s %-4s %s\n", $1, $2, $3, $5" "$6, $7, $8, $12 }
            ')
            MSG="🔄 <b>Disque détecté</b>%0A"
            MSG+="🖥️ Serveur : <code>${HOST}</code>%0A"
            MSG+="<pre>${TABLE}</pre>%0A"
            MSG+="🕒 Date : ${DATE}"
            send_telegram "$MSG"
        fi

        echo "$CURRENT_ID" > "$STATE_FILE"
        LAST_ID="$CURRENT_ID"
    fi

    sleep 10
done
