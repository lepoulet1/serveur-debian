#!/bin/bash
source /usr/local/bin/send_telegram.sh

tail -n 0 -F /var/log/auth.log 2>/dev/null | while read line; do
    DATE=$(date '+%Y-%m-%d %H:%M:%S')

    # --- Connexion SSH réussie (mot de passe) ---
    if echo "$line" | grep -q "Accepted password"; then
        USER=$(echo "$line" | grep -oP 'for \K[^ ]+')
        IP=$(echo "$line"   | grep -oP 'from \K[^ ]+')
        PORT=$(echo "$line" | grep -oP 'port \K[0-9]+')
        MSG="✅ <b>Connexion SSH réussie</b>%0A"
        MSG+="🖥️ Serveur : <code>$(hostname)</code>%0A"
        MSG+="👤 Utilisateur : <code>${USER}</code>%0A"
        MSG+="🌐 IP : <code>${IP}</code>%0A"
        MSG+="🔑 Méthode : <code>password</code>%0A"
        MSG+="🔢 Port : <code>${PORT}</code>%0A"
        MSG+="🕒 Date : ${DATE}"
        send_telegram "$MSG"
    fi

    # --- Connexion SSH réussie (clé publique) ---
    if echo "$line" | grep -q "Accepted publickey"; then
        USER=$(echo "$line" | grep -oP 'for \K[^ ]+')
        IP=$(echo "$line"   | grep -oP 'from \K[^ ]+')
        PORT=$(echo "$line" | grep -oP 'port \K[0-9]+')
        MSG="✅ <b>Connexion SSH réussie</b>%0A"
        MSG+="🖥️ Serveur : <code>$(hostname)</code>%0A"
        MSG+="👤 Utilisateur : <code>${USER}</code>%0A"
        MSG+="🌐 IP : <code>${IP}</code>%0A"
        MSG+="🔑 Méthode : <code>publickey</code>%0A"
        MSG+="🔢 Port : <code>${PORT}</code>%0A"
        MSG+="🕒 Date : ${DATE}"
        send_telegram "$MSG"
    fi

    # --- Échec de connexion SSH ---
    if echo "$line" | grep -q "Failed password"; then
        USER=$(echo "$line" | grep -oP 'for \K[^ ]+')
        IP=$(echo "$line"   | grep -oP 'from \K[^ ]+')
        PORT=$(echo "$line" | grep -oP 'port \K[0-9]+')
        MSG="❌ <b>Échec de connexion SSH</b>%0A"
        MSG+="🖥️ Serveur : <code>$(hostname)</code>%0A"
        MSG+="👤 Utilisateur : <code>${USER}</code>%0A"
        MSG+="🌐 IP : <code>${IP}</code>%0A"
        MSG+="🔢 Port : <code>${PORT}</code>%0A"
        MSG+="🕒 Date : ${DATE}"
        send_telegram "$MSG"
    fi

    # --- Connexion locale (console IMM) ---
    if echo "$line" | grep -Fq "login: pam_unix(login:session): session opened for user"; then
        USER=$(echo "$line" | sed -n 's/.*session opened for user \([^(]*\).*/\1/p')
        MSG="🖥️ <b>Connexion locale</b>%0A"
        MSG+="🖥️ Serveur : <code>$(hostname)</code>%0A"
        MSG+="👤 Utilisateur : <code>${USER}</code>%0A"
        MSG+="🕒 Date : ${DATE}"
        send_telegram "$MSG"
    fi

    # --- Échec d'authentification Linux ---
    if echo "$line" | grep -q "authentication failure"; then
        USER=$(echo "$line" | grep -oP 'user=\K[^ ]+')
        MSG="❌ <b>Échec d'authentification Linux</b>%0A"
        MSG+="🖥️ Serveur : <code>$(hostname)</code>%0A"
        MSG+="👤 Utilisateur : <code>${USER}</code>%0A"
        MSG+="🕒 Date : ${DATE}"
        send_telegram "$MSG"
    fi
done
