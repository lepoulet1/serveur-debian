#!/bin/bash
source /usr/local/bin/send_telegram.sh

tail -n 0 -F /var/log/fail2ban.log 2>/dev/null | while read line; do

    # --- Bannissements (hors "Restore Ban" écrit au redémarrage de Fail2ban) ---
    if echo "$line" | awk '/NOTICE/ && !/Restore/ && /Ban / {exit 0} {exit 1}'; then
        JAIL=$(echo "$line"   | grep -oP 'NOTICE\s+\[\K[^\]]+')
        IP=$(echo "$line"     | grep -oP 'Ban \K[0-9a-fA-F.:]+')
        DATE=$(date '+%Y-%m-%d %H:%M:%S')
        BANTIME=$(fail2ban-client get "$JAIL" bantime 2>/dev/null)

        # Résolution DNS inverse
        HOSTNAME_BANNED=$(host "$IP" 2>/dev/null | awk '{print $NF}' | sed 's/\.$//')
        if [ -z "$HOSTNAME_BANNED" ] || [[ "$HOSTNAME_BANNED" == *"not found"* ]]; then
            HOSTNAME_BANNED="Non résolu"
        fi

        MSG="🚫 <b>IP bannie par Fail2ban</b>%0A"
        MSG+="🖥️ Serveur : <code>$(hostname)</code>%0A"
        MSG+="🌐 IP : <code>${IP}</code>%0A"
        MSG+="🏷️ Hôte : <code>${HOSTNAME_BANNED}</code>%0A"
        MSG+="🔒 Jail : <code>${JAIL}</code>%0A"
        MSG+="⏱️ Durée : ${BANTIME} secondes%0A"
        MSG+="🕒 Date : ${DATE}"
        send_telegram "$MSG"
    fi

    # --- Débannissements ---
    if echo "$line" | grep -q "NOTICE.*Unban "; then
        JAIL=$(echo "$line" | grep -oP 'NOTICE\s+\[\K[^\]]+')
        IP=$(echo "$line"   | grep -oP 'Unban \K[0-9a-fA-F.:]+')
        DATE=$(date '+%Y-%m-%d %H:%M:%S')

        MSG="🔓 <b>IP débannie par Fail2ban</b>%0A"
        MSG+="🖥️ Serveur : <code>$(hostname)</code>%0A"
        MSG+="🌐 IP : <code>${IP}</code>%0A"
        MSG+="🔒 Jail : <code>${JAIL}</code>%0A"
        MSG+="🕒 Date : ${DATE}"
        send_telegram "$MSG"
    fi
done
