# Partie 1 : mise en place du serveur Debian

Cette partie décrit ce que j'ai installé et configuré sur la machine, couche par couche. Les sorties de commandes correspondantes sont dans [`../preuves/`](../preuves/).

## 1. Matériel

| Composant | Détail |
| --- | --- |
| Serveur | Lenovo System x3650 M5, type 8871AC1 |
| Gestion à distance | IMM2 (firmware 5.90), utilisé pour la console distante et le journal matériel (SEL) |
| CPU | 2 × Intel Xeon E5-2682 v4 @ 2,50 GHz, 16 cœurs / 32 threads chacun |
| RAM | 62 Gio |
| Contrôleur RAID | ServeRAID M5210 (SAS 12 Gb/s), module de cache CacheVault CVPM02 |
| Disques | 3 × SAS 1,2 To (X425_HCBEP1T2A10) |

## 2. Installation de Debian

- Installation depuis l'image **netinst Debian 13.6 avec firmware**, sur clé USB, en UEFI.
- Mise à niveau en **13.8**, noyau **6.12.118**.
- Langue et clavier français (`fr_FR.UTF-8`), fuseau Europe/Paris, synchronisation NTP (`systemd-timesyncd`).
- Dépôts Debian activés : `main`, `contrib`, `non-free`, `non-free-firmware`, plus `trixie-security` et `trixie-updates`.
- Dépôts tiers ajoutés avec leurs clés de signature : NVIDIA CUDA, Docker, NodeSource 22, ZeroTier.
- `unattended-upgrades` installé pour appliquer automatiquement les correctifs de sécurité.
- `rsyslog` installé : Debian 13 n'écrit plus `/var/log/auth.log` par défaut, or la supervision (partie 2) en a besoin.

## 3. Stockage et RAID matériel

Le RAID est géré par le contrôleur, et administré depuis Debian avec **StorCLI** (`/opt/MegaRAID/storcli/storcli64`).

| Volume | Niveau | Disques | Périphérique | Utilisation |
| --- | --- | --- | --- | --- |
| VD0 | RAID0 | 1 disque (emplacement 252:0) | `/dev/sdb` | Système : `/boot/efi` (vfat), `/` (ext4, 1,1 To), swap 15 Gio |
| VD1 | RAID1 | 2 disques en miroir (252:1 + 252:2) | `/dev/sda` | Volume NTFS de données, monté en lecture seule sur `/mnt/raid1` |

Le volume NTFS est monté par `/etc/fstab` avec `ntfs-3g`, en lecture seule, au nom de l'utilisateur Samba :

```
UUID=<uuid> /mnt/raid1 ntfs-3g defaults,ro,uid=1001,gid=1001,umask=022,noatime 0 0
```

État au moment de la capture : les deux volumes sont **Optimal**, les trois disques **Online**, le module de cache **Optimal**. Preuve : [`raid-storcli.txt`](../preuves/raid-storcli.txt), [`stockage.txt`](../preuves/stockage.txt).

## 4. Réseau

- Interface `eno2` en DHCP sur le réseau local 192.168.1.0/24, avec IPv6 automatique.
- **ZeroTier** : le serveur rejoint un réseau privé virtuel, ce qui permet d'y accéder hors du domicile sans ouvrir de port sur la box.
- **wsdd2** : le serveur apparaît dans le « Réseau » de l'explorateur Windows.

## 5. Sécurité

### Pare-feu UFW

Politique par défaut : **tout refuser en entrée**, tout autoriser en sortie. Les services sensibles ne sont ouverts qu'au réseau local.

| Service | Port | Autorisé depuis |
| --- | --- | --- |
| SSH | 22/tcp sur `eno2` | Réseau local uniquement |
| Samba | 139, 445/tcp, 137-138/udp | Réseau local uniquement |
| ZeroTier | 9993/udp | Partout (nécessaire au VPN) |
| Découverte Windows | 3702, 5355 | Partout |
| Services Docker / IA | 8000, 32768/tcp | Réseaux Docker internes uniquement |

Liste complète : [`config/ufw-regles.txt`](../config/ufw-regles.txt), preuve : [`pare-feu-ufw.txt`](../preuves/pare-feu-ufw.txt).

### SSH

- Connexion **root interdite** (`PermitRootLogin no`).
- Authentification par **clé publique** activée.
- Accès limité au réseau local par UFW.

### Fail2ban

Deux prisons actives, qui bannissent via **nftables** :

| Prison | Source surveillée | Bannit après | Durée |
| --- | --- | --- | --- |
| `sshd` | Journal systemd de `ssh.service` | 3 échecs en 5 min | 24 h |
| `samba` | `/var/log/samba/log.smbd` | 5 échecs en 10 min | 8 h |

Configuration : [`config/fail2ban-jails.local`](../config/fail2ban-jails.local), preuve : [`fail2ban.txt`](../preuves/fail2ban.txt).

## 6. Partage de fichiers Samba

- Serveur autonome (`standalone server`), protocole **SMB2 minimum** (SMB1 désactivé).
- Accès restreint au réseau local par `hosts allow` / `hosts deny`.
- Un utilisateur dédié, `sambauser`, distinct du compte d'administration.
- Partage `[partage]` sur `/srv/samba/partage`, en lecture et écriture pour `sambauser` uniquement.

Configuration : [`config/smb.conf`](../config/smb.conf), preuve : [`samba.txt`](../preuves/samba.txt).

## 7. Comptes

| Compte | Rôle |
| --- | --- |
| `user` | Administration, membre du groupe `sudo` |
| `sambauser` | Accès au partage Samba uniquement |
| `root` | Pas de connexion SSH directe |

## 8. Outils d'administration installés

| Outil | Usage |
| --- | --- |
| `storcli64` | État du RAID et des disques physiques |
| `ipmitool` | Journal matériel (SEL) et capteurs de l'IMM2 |
| `smartmontools` | Santé SMART des disques derrière le contrôleur |
| `lm-sensors` | Températures CPU |
| `lynis` | Audit de sécurité |
| `htop`, `nvtop`, `tmux`, `tcpdump`, `jq` | Exploitation courante |

## 9. Environnement de calcul

Le serveur sert aussi de machine de calcul IA : pilote **NVIDIA** (open), **CUDA 13.4**, **Docker CE** avec Compose, Node.js 22. Ces services ne sont joignables que depuis les réseaux Docker internes ou le réseau local.
