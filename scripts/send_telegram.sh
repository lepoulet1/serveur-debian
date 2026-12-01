#!/bin/bash
# Fonction d'envoi commune à tous les scripts de supervision.
# À installer dans /usr/local/bin/ avec : chmod 700 (lisible par root uniquement)

# Configuration
TOKEN="A_RENSEIGNER"     # token du bot, fourni par @BotFather
CHAT_ID="A_RENSEIGNER"   # identifiant de la conversation

send_telegram() {
   local message="$1"
   curl -s -X POST "https://api.telegram.org/bot${TOKEN}/sendMessage" \
	-d "chat_id=${CHAT_ID}" \
	-d "text=${message}" \
	-d "parse_mode=HTML" > /dev/null 2>&1
}

# Si le script est appelé avec un argument, envoyer ce message
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
	if [ -n "$1" ]; then
		send_telegram "$1"
	fi
fi
