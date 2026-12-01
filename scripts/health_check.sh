#!/bin/bash
source /usr/local/bin/send_telegram.sh

DATE=$(date '+%Y-%m-%d %H:%M:%S')
HOST=$(hostname)

# ---------------------------------------------------------
# 1. RAID (StorCLI)
# ---------------------------------------------------------
STORCLI="/opt/MegaRAID/storcli/storcli64"
if [ -x "$STORCLI" ]; then
    # État de tous les volumes RAID
    RAID_STATE=$($STORCLI /c0 /vall show 2>/dev/null | awk '/RAID/ {print $3}' | sort -u)
    for state in $RAID_STATE; do
        if [ "$state" != "Optl" ]; then
            MSG="⚠️ <b>Alerte RAID</b>%0A"
            MSG+="🖥️ Serveur : <code>${HOST}</code>%0A"
            MSG+="📊 État volume : <code>${state}</code>%0A"
            MSG+="🕒 Date : ${DATE}"
            send_telegram "$MSG"
        fi
    done

    # État des disques physiques
    PD_STATE=$($STORCLI /c0 /eall /sall show 2>/dev/null | awk '$1 ~ /^[0-9]+:[0-9]+$/ {print $3}' | sort -u)
    for state in $PD_STATE; do
        if [ "$state" != "Onln" ] && [ "$state" != "UGood" ]; then
            TABLE=$($STORCLI /c0 /eall /sall show 2>/dev/null | awk '
                /EID:Slt/ { print "EID:Slt  DID  State  Size     Intf  Med  Model"; next }
                /^[0-9]+:[0-9]+/ { printf "%-8s %-4s %-6s %-4s %-4s %-4s %s\n", $1, $2, $3, $5" "$6, $7, $8, $12 }
            ')
            MSG="⚠️ <b>Alerte disque physique</b>%0A"
            MSG+="🖥️ Serveur : <code>${HOST}</code>%0A"
            MSG+="💽 État : <code>${state}</code>%0A"
            MSG+="<pre>${TABLE}</pre>%0A"
            MSG+="🕒 Date : ${DATE}"
            send_telegram "$MSG"
        fi
    done
fi

# ---------------------------------------------------------
# 2. SMART (santé des disques derrière le contrôleur RAID)
# ---------------------------------------------------------
if command -v smartctl >/dev/null 2>&1; then
    SMART_ALERT=0
    SMART_TABLE="DID  SMART  Modèle%0A---  -----  --------------------%0A"
    $STORCLI /c0 /eall /sall show 2>/dev/null | awk '$1 ~ /^[0-9]+:[0-9]+$/ {print $2"|"$12}' | tr -d '\r' > /tmp/dids.txt

    while IFS='|' read -r did model; do
        [ -z "$did" ] && continue
        RESULT=$(/usr/sbin/smartctl -d megaraid,$did -H /dev/sda 2>/dev/null |
            grep -E "SMART Health Status|SMART overall-health" | awk -F: '{print $NF}' | tr -d ' \r')
        [ -z "$RESULT" ] && RESULT="N/A"

        SMART_TABLE+="${did}     ${RESULT}      ${model}%0A"

        if [ "$RESULT" != "OK" ] && [ "$RESULT" != "PASSED" ] && [ "$RESULT" != "N/A" ]; then
            SMART_ALERT=1
        fi
    done < /tmp/dids.txt

    rm -f /tmp/dids.txt

    if [ "$SMART_ALERT" -eq 1 ]; then
        MSG="⚠️ <b>Alerte SMART</b>%0A"
        MSG+="🖥️ Serveur  : ${HOST}%0A"
        MSG+="<pre>${SMART_TABLE}</pre>%0A"
        MSG+="🕒 Date : ${DATE}"
        send_telegram "$MSG"
    fi
fi

# ---------------------------------------------------------
# 3. Espace disque > 90 %
# ---------------------------------------------------------
df -H | awk 'NR>1 {gsub("%","",$5); if ($5+0 > 90) print $6" "$5}' | while read mount percent; do
    MSG="⚠️ <b>Espace disque faible</b>%0A"
    MSG+="🖥️ Serveur : <code>${HOST}</code>%0A"
    MSG+="📂 Partition : <code>${mount}</code>%0A"
    MSG+="📊 Utilisation : ${percent}%%0A"
    MSG+="🕒 Date : ${DATE}"
    send_telegram "$MSG"
done

# ---------------------------------------------------------
# 4. Températures > 70 °C
# ---------------------------------------------------------
if command -v sensors >/dev/null 2>&1; then
    sensors | awk '/°C/ {gsub(/[+°C]/,"",$2); if ($2+0 > 70) print $1" "$2}' | while read comp temp; do
        MSG="🌡️ <b>Température élevée</b>%0A"
        MSG+="🖥️ Serveur : <code>${HOST}</code>%0A"
        MSG+="🔧 Composant : <code>${comp}</code>%0A"
        MSG+="🌡️ Température : ${temp}°C%0A"
        MSG+="🕒 Date : ${DATE}"
        send_telegram "$MSG"
    done
fi

# ---------------------------------------------------------
# 5. Services en échec
# ---------------------------------------------------------
for svc in smbd wsdd2 fail2ban zerotier-one ufw cron rsyslog smartmontools; do
    STATE=$(systemctl is-active "$svc" 2>/dev/null)
    if [ "$STATE" != "active" ] && [ "$STATE" != "unknown" ]; then
        MSG="⚠️ <b>Service en échec</b>%0A"
        MSG+="🖥️ Serveur : <code>${HOST}</code>%0A"
        MSG+="🔧 Service : <code>${svc}</code>%0A"
        MSG+="📊 État : <code>${STATE}</code>%0A"
        MSG+="🕒 Date : ${DATE}"
        send_telegram "$MSG"
    fi
done

# ---------------------------------------------------------
# 6. Mises à jour en attente
# ---------------------------------------------------------
UPDATES=$(apt list --upgradable 2>/dev/null | grep -c upgradable)
if [ "$UPDATES" -gt 0 ]; then
    MSG="📦 <b>Mises à jour disponibles</b>%0A"
    MSG+="🖥️ Serveur : <code>${HOST}</code>%0A"
    MSG+="📊 Nombre : ${UPDATES}%0A"
    MSG+="🕒 Date : ${DATE}"
    send_telegram "$MSG"
fi

# ---------------------------------------------------------
# 7. Vérification des outils
# ---------------------------------------------------------
for tool in /opt/MegaRAID/storcli/storcli64 /usr/bin/ipmitool /usr/sbin/smartctl; do
    if [ ! -x "$tool" ]; then
        MSG="⚠️ <b>Outil manquant</b>%0A🖥️ Serveur : <code>${HOST}</code>%0A"
        MSG+="🔧 Outil : <code>${tool}</code>%0A🕒 Date : ${DATE}"
        send_telegram "$MSG"
    fi
done
