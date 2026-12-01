# Serveur Debian : mise en place et supervision Telegram

J'ai reconverti un serveur rack **Lenovo System x3650 M5** en serveur **Debian 13 (trixie)**, puis j'ai écrit une **supervision maison en Bash** qui lit les journaux du système en continu et m'envoie chaque événement important sur **Telegram**.

Le dépôt est organisé en deux parties :

| Partie | Contenu | Document |
| --- | --- | --- |
| 1. Mise en place | Installation Debian, RAID matériel, réseau, pare-feu, SSH, Fail2ban, Samba, outils d'administration | [docs/01-mise-en-place-debian.md](docs/01-mise-en-place-debian.md) |
| 2. Veille et notifications | 7 scripts + 9 unités systemd qui surveillent les logs et le matériel, et une fonction d'envoi commune vers un bot Telegram | [docs/02-supervision-telegram.md](docs/02-supervision-telegram.md) |

Chaque affirmation est appuyée par des sorties de commandes réelles dans [`preuves/`](preuves/).

---

## Le serveur en bref

| Élément | Valeur |
| --- | --- |
| Machine | Lenovo System x3650 M5 (8871AC1), contrôleur de gestion IMM2 |
| Processeurs | 2 × Intel Xeon E5-2682 v4 : 32 cœurs, 64 threads |
| Mémoire | 62 Gio de RAM, 15 Gio de swap |
| Stockage | Contrôleur ServeRAID M5210 + CacheVault, 3 disques SAS de 1,2 To (un RAID0 système, un RAID1) |
| Système | Debian 13.8 trixie, noyau 6.12 |
| Usages | Calcul IA sur GPU (CUDA, Docker), partage de fichiers Samba, accès distant ZeroTier |

## Vue d'ensemble de la supervision

```mermaid
flowchart LR
    subgraph Sources["Ce qui est surveillé"]
        A["/var/log/auth.log"]
        B["/var/log/samba/log.smbd"]
        C["/var/log/fail2ban.log"]
        D["SEL de l'IMM2 (ipmitool)"]
        E["health-check.timer"]
        F["heartbeat.timer"]
    end
    subgraph Scripts["Scripts (services systemd)"]
        A1["linux_notify.sh"]
        B1["samba_notify.sh"]
        C1["fail2ban_notify.sh"]
        D1["disk_watch.sh"]
        E1["health_check.sh"]
        F1["heartbeat.sh"]
    end
    A --> A1
    B --> B1
    C --> C1
    D --> D1
    E --> E1
    F --> F1
    A1 & B1 & C1 & D1 & E1 & F1 --> S["send_telegram.sh"]
    S --> T(["Bot Telegram"])
```

- **4 veilleurs en continu** : connexions SSH et console, connexions Samba, bannissements Fail2ban, insertion de disque.
- **2 contrôles périodiques** : santé complète (RAID, SMART, espace disque, températures, services, mises à jour) et message quotidien « Serveur opérationnel ».
- **1 filet de sécurité** : si l'un de ces services échoue, systemd lance `notify-failure@.service`, qui le signale aussi sur Telegram.
- **1 point d'envoi unique** : `send_telegram.sh`, chargé par tous les scripts.

## Organisation du dépôt

```
.
├── README.md
├── docs/
│   ├── 01-mise-en-place-debian.md     # Partie 1
│   └── 02-supervision-telegram.md     # Partie 2
├── scripts/                           # Copiés dans /usr/local/bin/
│   ├── send_telegram.sh               # Fonction d'envoi (token à renseigner)
│   ├── linux_notify.sh
│   ├── samba_notify.sh
│   ├── fail2ban_notify.sh
│   ├── disk_watch.sh
│   ├── health_check.sh
│   ├── heartbeat.sh
│   ├── notify_failure.sh              # Alerte si un service échoue
│   └── etat                           # Tableau de bord en ligne de commande
├── systemd/                           # Copiés dans /etc/systemd/system/
│   ├── *.service
│   ├── *.timer
│   └── notify-failure@.service        # Modèle déclenché par OnFailure=
├── config/                            # Extraits de configuration
│   ├── fail2ban-jails.local
│   ├── smb.conf
│   └── ufw-regles.txt
└── preuves/                           # Sorties réelles des commandes
    ├── etat.txt
    ├── systemd.txt
    ├── raid-storcli.txt
    ├── stockage.txt
    ├── pare-feu-ufw.txt
    ├── fail2ban.txt
    ├── samba.txt
    ├── journaux-execution.txt
    └── captures/                      # Captures des messages Telegram
```

## Technologies

Debian 13 · Bash · systemd (services et timers) · rsyslog · UFW / nftables · Fail2ban · OpenSSH · Samba · ZeroTier · StorCLI · ipmitool · smartmontools · lm-sensors · API Bot Telegram · curl

## Anonymisation

Ce dépôt est public. J'en ai retiré le token et le chat ID Telegram, les numéros de série, les identifiants de machine, les adresses IPv6 publiques et les identifiants ZeroTier. Les adresses du réseau local (192.168.1.0/24) sont conservées : elles ne sont pas joignables depuis internet.
