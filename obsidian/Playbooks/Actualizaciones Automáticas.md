---
tags: [playbooks, actualizaciones, cron, docker]
---

# Actualizaciones Automáticas

Cada servicio con contenedores Docker tiene un playbook `update-{servicio}.yml` con rollback automático, y un `cron-update-{servicio}.yml` que instala el cron job en localhost.

`localhost` es el **nodo de control Ansible** (ver [[../Infrastructure/Hosts#Configuración Ansible|Hosts → Configuración Ansible]]): `alphaprime.sismonda.local` desde el 2026-09-15 (antes era `rbpi3-001`). Los cron jobs corren ahí, como usuario `ansible`.

## Flujo general

Ver [[../Convenciones#Playbooks de actualización|Convenciones → Playbooks de actualización]] para el detalle completo del flujo (log previo, tag rollback, pull, verificación, log posterior, rescue).

## Cron jobs configurados

| Servicio | Horario | Cron file | Log |
|---|---|---|---|
| phwrgrd | Domingos 23:00 | `/etc/cron.d/update-phwrgrd` | `/var/log/ansible-update-phwrgrd.log` |
| Immich | Domingos 23:15 | `/etc/cron.d/update-immich` | `/var/log/ansible-update-immich.log` |
| Collabora | Domingos 23:30 | `/etc/cron.d/update-collabora` | `/var/log/ansible-update-collabora.log` |
| Torrents | Sábados 23:00 | `/etc/cron.d/update-torrents` | `/var/log/ansible-update-torrents.log` |
| Zot | Sábados 23:30 | `/etc/cron.d/update-zot` | `/var/log/ansible-update-zot.log` |
| AudioBookShelf | Domingos 22:45 | `/etc/cron.d/update-audiobookshelf` | `/var/log/ansible-update-audiobookshelf.log` |
| n8n | Domingos 22:30 | `/etc/cron.d/update-n8n` | `/var/log/ansible-update-n8n.log` |
| Ianews Scraper | Sábados 23:45 | `/etc/cron.d/update-ianews-scraper` | `/var/log/ansible-update-ianews-scraper.log` |
| Ianews Processor | Sábados 23:15 | `/etc/cron.d/update-ianews-processor` | `/var/log/ansible-update-ianews-processor.log` |
| Ollama Blackmamba | Sábados 22:50 | `/etc/cron.d/update-ollama-blackmamba` | `/var/log/ansible-update-ollama-blackmamba.log` |
| Ollama (alphaprime) | Domingos 02:50 | `/etc/cron.d/update-ollama` | `/var/log/ansible-update-ollama.log` |
| Syncthing | Sábados 22:30 | `/etc/cron.d/update-syncthing` | `/var/log/ansible-update-syncthing.log` |

## Playbooks

| Servicio | Despliegue | Actualización | Cron |
|---|---|---|---|
| phwrgrd | `ubu2404/phwrgrd/` | `update-phwrgrd.yml` | `cron-update-phwrgrd.yml` |
| Immich | `ubu2404/immich/` | `update-immich.yml` | `cron-update-immich.yml` |
| Collabora | `ubu2404/collabora/` | `update-collabora.yml` | `cron-update-collabora.yml` |
| Torrents | `ubu2404/torrents/` | `update-torrents.yml` | `cron-update-torrents.yml` |
| Zot | `ubu2404/zot/` | `update-zot.yml` | `cron-update-zot.yml` |
| AudioBookShelf | `ubu2404/ext-www/` | `update-audiobookshelf.yml` | `cron-update-audiobookshelf.yml` |
| n8n | `ubu2404/n8n/` | `update-n8n.yml` | `cron-update-n8n.yml` |
| Ianews Scraper | `ubu2404/ianews-scraper/` | `update-ianews-scraper.yml` | `cron-update-ianews-scraper.yml` |
| Ianews Processor | `ubu2404/ianews-processor/` | `update-ianews-processor.yml` | `cron-update-ianews-processor.yml` |
| Ollama Blackmamba | `ubu2404/ollama-blackmamba/` | `update-ollama-blackmamba.yml` | `cron-update-ollama-blackmamba.yml` |
| Ollama (alphaprime) | `ubu2404/ollama/` | `update-ollama.yml` | `cron-update-ollama.yml` |
| Syncthing | `ubu2404/syncthing/` | `update-syncthing.yml` | `cron-update-syncthing.yml` |

## Aplicar un cron job

```bash
ansible-playbook -i hosts ubu2404/{servicio}/cron-update-{servicio}.yml
```

Esto crea `/etc/cron.d/update-{servicio}` en localhost y el archivo de log con los permisos correctos.

## Ejecutar una actualización manualmente

```bash
ansible-playbook -i hosts ubu2404/{servicio}/update-{servicio}.yml
```
