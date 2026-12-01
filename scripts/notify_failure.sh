#!/bin/bash
# Appelé par notify-failure@.service quand une unité systemd échoue.
# $1 = nom de l'unité en échec (transmis par systemd via %i)

source /usr/local/bin/send_telegram.sh
UNIT="$1"
DATE=$(date '+%Y-%m-%d %H:%M:%S')
HOST=$(hostname)

MSG="❌ <b>Service en échec</b>%0A"
MSG+="🖥️ Serveur : <code>${HOST}</code>%0A"
MSG+="🔧 Unité : <code>${UNIT}</code>%0A"
MSG+="🕒 Date : ${DATE}"
send_telegram "$MSG"
