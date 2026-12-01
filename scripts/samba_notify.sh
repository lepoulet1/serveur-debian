#!/bin/bash
source /usr/local/bin/send_telegram.sh

LAST_SEND=0
LAST_KEY=""

tail -n 0 -F /var/log/samba/log.smbd 2>/dev/null | while read line; do
    # On ne traite que les événements d'authentification
    if echo "$line" | grep -q '"type": "Authentication"'; then
        STATUS=$(echo "$line"   | grep -oP '"status": "\K[^"]+')
        USER=$(echo "$line"     | grep -oP '"clientAccount": "\K[^"]+')
        MACHINE=$(echo "$line"  | grep -oP '"workstation": "\K[^"]+')
        AUTH=$(echo "$line"     | grep -oP '"passwordType": "\K[^"]+')
        DATE=$(date '+%Y-%m-%d %H:%M:%S')

        # Extraction de l'IP (IPv4)
        IP=$(echo "$line" | grep -oP '"remoteAddress": "ipv4:\K[^:]+')
        if [ -z "$IP" ]; then
            continue
        fi

        case "$STATUS" in
            NT_STATUS_OK)
                MSG="✅ <b>Connexion Samba réussie</b>%0A"
                MSG+="🖥️ Serveur : <code>${HOSTNAME}</code>%0A"
                MSG+="👤 Utilisateur : <code>${USER}</code>%0A"
                MSG+="💻 Machine : <code>${MACHINE}</code>%0A"
                MSG+="🌐 IP : <code>${IP}</code>%0A"
                MSG+="🔐 Auth : <code>${AUTH}</code>%0A"
                MSG+="🕒 Date : ${DATE}"
                NOW=$(date +%s)
                KEY="${USER}"
                # Anti-répétition : même utilisateur dans les 5 s
                if [ "$KEY" = "$LAST_KEY" ] && [ $((NOW - LAST_SEND)) -lt 5 ]; then
                    continue
                fi
                LAST_KEY="$KEY"
                LAST_SEND=$NOW
                send_telegram "$MSG"
                ;;
            NT_STATUS_WRONG_PASSWORD|NT_STATUS_LOGON_FAILURE|NT_STATUS_ACCOUNT_LOCKED_OUT)
                MSG="❌ <b>Échec de connexion Samba</b>%0A"
                MSG+="🖥️ Serveur : <code>${HOSTNAME}</code>%0A"
                MSG+="👤 Utilisateur : <code>${USER}</code>%0A"
                MSG+="💻 Machine : <code>${MACHINE}</code>%0A"
                MSG+="🌐 IP : <code>${IP}</code>%0A"
                MSG+="⚠️ Raison : <code>${STATUS}</code>%0A"
                MSG+="🕒 Date : ${DATE}"
                NOW=$(date +%s)
                KEY="${USER}"
                if [ "$KEY" = "$LAST_KEY" ] && [ $((NOW - LAST_SEND)) -lt 5 ]; then
                    continue
                fi
                LAST_KEY="$KEY"
                LAST_SEND=$NOW
                send_telegram "$MSG"
                ;;
        esac
    fi
done
