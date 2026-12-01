# Partie 2 : veille des journaux et notifications Telegram

J'ai écrit un ensemble de scripts Bash, pilotés par systemd, qui surveillent le serveur en permanence et m'envoient un message Telegram à chaque événement important. Je suis prévenu sur mon téléphone d'une connexion SSH, d'une IP bannie, d'un disque inséré ou d'un volume RAID dégradé, sans avoir à me connecter au serveur.

## 1. Principe

```mermaid
flowchart LR
    L["Journal ou capteur"] -->|"tail -F / ipmitool / timer"| S["Script Bash"]
    S -->|"filtre grep / awk"| M["Message HTML"]
    M -->|"send_telegram()"| API["API Bot Telegram"]
    API --> P(["Téléphone"])
```

Il y a deux familles de scripts :

- **Les veilleurs** tournent en continu. Ils lisent un fichier de log ligne par ligne avec `tail -n 0 -F`, qui suit le fichier même après une rotation, et réagissent dès qu'une ligne correspond à un motif.
- **Les contrôles** sont lancés à intervalle régulier par un timer systemd. Ils restent silencieux si tout va bien.

## 2. Le point central : `send_telegram.sh`

[`scripts/send_telegram.sh`](../scripts/send_telegram.sh) contient le token du bot et l'identifiant de la conversation, et définit la fonction `send_telegram()`. Elle envoie le message au format HTML avec `curl` vers l'API Telegram.

Tous les autres scripts la chargent avec `source /usr/local/bin/send_telegram.sh`. Le token n'existe donc qu'à un seul endroit. Lancé directement avec un argument, le script envoie ce texte, ce qui sert de test :

```bash
sudo /usr/local/bin/send_telegram.sh "Test"
```

## 3. Les veilleurs en continu

| Script | Lit | Notifie | Service |
| --- | --- | --- | --- |
| [`linux_notify.sh`](../scripts/linux_notify.sh) | `/var/log/auth.log` | Connexion SSH réussie (mot de passe ou clé), échec SSH, connexion console locale (IMM2), échec d'authentification | `linux-notify.service` |
| [`samba_notify.sh`](../scripts/samba_notify.sh) | `/var/log/samba/log.smbd` | Connexion Samba réussie ou échouée (mauvais mot de passe, compte verrouillé) | `samba-notify.service` |
| [`fail2ban_notify.sh`](../scripts/fail2ban_notify.sh) | `/var/log/fail2ban.log` | IP bannie ou débannie | `fail2ban-notify.service` |
| [`disk_watch.sh`](../scripts/disk_watch.sh) | Journal matériel SEL de l'IMM2, interrogé toutes les 10 s | Insertion d'un disque | `disk-watch.service` |

### Ce que contient chaque message

Chaque notification indique le serveur et la date, plus des informations propres à l'événement :

| Événement | Informations envoyées |
| --- | --- |
| Connexion SSH | Utilisateur, IP source, méthode (mot de passe ou clé), port |
| Connexion Samba | Utilisateur, nom de la machine cliente, IP, type d'authentification |
| Échec Samba | Utilisateur, machine, IP, code d'erreur Samba |
| IP bannie | IP, nom d'hôte obtenu par DNS inverse, prison, durée du ban |
| Disque inséré | Tableau StorCLI des disques : emplacement, état, taille, modèle |

### Quelques choix techniques

- **Extraction des champs** avec `grep -oP` et `\K`, qui ne garde que la valeur après le motif (par exemple l'IP après `from `).
- **Anti-répétition** dans `samba_notify.sh` : une même connexion produit plusieurs lignes de log, donc le script ignore le même utilisateur pendant 5 s.
- **Faux positifs filtrés** dans `fail2ban_notify.sh` : les lignes « Restore Ban », écrites au redémarrage de Fail2ban, sont ignorées.
- **Mémoire d'état** dans `disk_watch.sh` : le dernier identifiant SEL lu est stocké dans `/var/lib/disk_watch_sel.lastid`, ce qui évite de renvoyer d'anciens événements après un redémarrage.

## 4. Les contrôles périodiques

### `health_check.sh`, lancé toutes les heures

Le script [`health_check.sh`](../scripts/health_check.sh) vérifie dans l'ordre :

1. **RAID** : chaque volume doit être `Optl`, chaque disque physique `Onln` ou `UGood`.
2. **SMART** : santé de chaque disque, interrogé à travers le contrôleur (`smartctl -d megaraid,N`).
3. **Espace disque** : alerte au-delà de 90 % d'occupation.
4. **Températures** : alerte au-delà de 70 °C (`lm-sensors`).
5. **Services** : `smbd`, `wsdd2`, `fail2ban`, `zerotier-one`, `ufw`, `cron`, `rsyslog`, `smartmontools` doivent être actifs.
6. **Mises à jour** : signale le nombre de paquets en attente.
7. **Outils** : `storcli64`, `ipmitool` et `smartctl` doivent être présents.

Il n'envoie un message que si un contrôle échoue.

### `heartbeat.sh`, le bonjour quotidien

Le timer le lance toutes les heures, mais le script [`heartbeat.sh`](../scripts/heartbeat.sh) n'envoie « Serveur opérationnel » qu'une fois, à 8 h, avec le tableau des disques. Si le message n'arrive pas le matin, c'est que le serveur, le réseau ou la chaîne de notification a un problème : le silence devient lui-même une alerte.

## 5. Intégration systemd

| Unité | Type | Rôle |
| --- | --- | --- |
| `linux-notify.service` | `simple` | Lance `linux_notify.sh` en continu |
| `samba-notify.service` | `simple` | Lance `samba_notify.sh` en continu |
| `fail2ban-notify.service` | `simple` | Lance `fail2ban_notify.sh` en continu |
| `disk-watch.service` | `simple` | Lance `disk_watch.sh` en continu |
| `health-check.service` | `oneshot` | Lance `health_check.sh` une fois |
| `health-check.timer` | timer | 5 min après le démarrage, puis toutes les heures |
| `heartbeat.service` | `oneshot` | Lance `heartbeat.sh` une fois |
| `heartbeat.timer` | timer | 5 min après le démarrage, puis toutes les heures |
| `notify-failure@.service` | `oneshot`, modèle | Lance `notify_failure.sh` avec le nom de l'unité en échec |

Deux réglages rendent l'ensemble robuste :

- `Restart=always` et `RestartSec=10` sur les veilleurs : un script qui s'arrête repart seul 10 s plus tard.
- `OnFailure=notify-failure@%n.service` sur toutes les unités : si l'une d'elles échoue, systemd démarre une instance du modèle [`notify-failure@.service`](../systemd/notify-failure@.service), en lui passant le nom de l'unité (`%n` devient `%i` dans le modèle). Le script [`notify_failure.sh`](../scripts/notify_failure.sh) envoie alors « Service en échec » avec ce nom. La supervision surveille ainsi ses propres services.

Fichiers : [`systemd/`](../systemd/). Preuve que tout tourne : [`preuves/systemd.txt`](../preuves/systemd.txt) et [`preuves/journaux-execution.txt`](../preuves/journaux-execution.txt).

## 6. Tableau de bord : `etat`

La commande [`etat`](../scripts/etat) affiche d'un coup l'état de tous les services, des timers et des outils. Exemple réel : [`preuves/etat.txt`](../preuves/etat.txt).

## 7. Installation

```bash
# Scripts
sudo cp scripts/*.sh scripts/etat /usr/local/bin/
sudo chmod 755 /usr/local/bin/*.sh /usr/local/bin/etat
sudo chmod 700 /usr/local/bin/send_telegram.sh   # le token ne doit être lisible que par root
sudo nano /usr/local/bin/send_telegram.sh        # renseigner TOKEN et CHAT_ID

# Unités systemd
sudo cp systemd/* /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now linux-notify samba-notify fail2ban-notify disk-watch
sudo systemctl enable --now health-check.timer heartbeat.timer
# notify-failure@.service n'a pas besoin d'être activé : systemd le lance seul via OnFailure=

# Vérification
etat
sudo /usr/local/bin/send_telegram.sh "Test"
```

Prérequis : `rsyslog`, `fail2ban`, `samba`, `ipmitool`, `smartmontools`, `lm-sensors`, `curl`, et StorCLI dans `/opt/MegaRAID/storcli/`.

## 8. Pistes d'amélioration

- Remplacer les intervalles de timer par des horaires fixes (`OnCalendar=`), pour que le heartbeat tombe toujours à 8 h.
- Ne signaler les mises à jour disponibles qu'une fois par jour, au lieu de chaque heure.
- Détecter aussi une panne de disque dans `disk_watch.sh` (« Drive Fault »), et pas seulement une insertion.
- Ajouter la température du GPU (`nvidia-smi`) au contrôle de santé.
- Encoder les messages avec `curl --data-urlencode` et journaliser les échecs d'envoi.
