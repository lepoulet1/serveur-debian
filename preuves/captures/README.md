# Captures des notifications Telegram

Ce dossier accueille les captures d'écran des messages reçus sur Telegram, qui prouvent que la chaîne fonctionne de bout en bout.

| Fichier | Événement | Comment le déclencher |
| --- | --- | --- |
| `ssh-connexion.png` | Connexion SSH réussie | Se connecter en SSH au serveur |
| `ssh-echec.png` | Échec SSH | Saisir un mauvais mot de passe |
| `samba-connexion.png` | Connexion Samba | Ouvrir `\\serveur\partage` depuis Windows |
| `fail2ban-ban.png` | IP bannie | `sudo fail2ban-client set samba banip 192.168.1.99` |
| `fail2ban-unban.png` | IP débannie | `sudo fail2ban-client set samba unbanip 192.168.1.99` |
| `heartbeat.png` | Serveur opérationnel | Arrive chaque matin à 8 h |
| `disque-detecte.png` | Disque inséré | Insérer un disque à chaud |
| `test.png` | Test manuel | `sudo /usr/local/bin/send_telegram.sh "Test"` |

Avant de publier une capture, masquez le nom du bot si vous ne souhaitez pas le rendre public.
