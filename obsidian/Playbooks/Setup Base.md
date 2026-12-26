---
tags: [playbook, setup, docker, nfs, base]
---

# Playbooks de Setup Base

Playbooks de instalación inicial y módulos reutilizables.

## Herramientas comunes

### `ubu2404/basic/basic.yml`

Host: `alphaprime-dev`

Instala utilidades esenciales del sistema:

```
aria2, byobu, elinks, ethtool, exfat-fuse, fail2ban,
iperf3, iftop, mc, molly-guard, net-tools, rsync, vim, wget
```

También incluye el módulo `nfs.yml` para montar el storage.

### `utils/basic.yml`

Host: `all`

Mismas utilidades, aplicable a todos los hosts.

---

## Módulo: Docker

**Archivo:** `ubu2404/modules/docker.yml`

```yaml
packages:
  - docker.io
  - docker-compose-v2

service: docker (started + enabled)
```

> Instala Docker con Compose v2 (comando `docker compose`, no `docker-compose`).

---

## Módulo: NFS Client

**Archivo:** `ubu2404/modules/nfs.yml`

```yaml
packages:
  - nfs-common

mount:
  src: 10.0.0.9:/storage
  path: /mnt/storage
  opts: rw,soft,x-systemd.automount,rsize=131072,wsize=131072
```

También instala `nfs-automount-recover.timer` e incluye `modules/network-online.yml` (`wait-online` para la interfaz principal). Con esto, correr `basic.yml` en un host le cambia cómo arranca: `network-online.target` puede demorar hasta 60 s.

`ubu2404/basic/nfs.yml` aplica solo este módulo, sin el resto de `basic.yml`. Apunta a alphaprime, blackmamba y rbpi3-001.

Ver [[../Infrastructure/Almacenamiento#Recuperación tras un corte de luz|Almacenamiento → Recuperación tras un corte de luz]].

---

## Módulo: Containerd / nerdctl

**Archivo:** `ubu2404/modules/nerdctl.yml`

Alternativa a Docker usando containerd como runtime:

```yaml
packages:
  - containerd

nerdctl-full: v1.7.6 (ARM64)
  url: https://github.com/containerd/nerdctl/releases/
  dest: /usr/local/

service: containerd (started + enabled)
```

Usado por: [[../Services/UniFi|UniFi Network App]]

---

## Raspberry Pi — Setup general

**Archivo:** `utils/rbpi.yml`
**Hosts:** `rbpi3`, `rbpi4`, `rbpi5`

- Instala rsync e incluye `ubu2404/modules/nfs.yml` (hasta el 2026-11-25 montaba el NFS por su cuenta, sin las protecciones del módulo)
- Script de backup: `/opt/utils/rbpi-backup.sh`
- Script de temperatura: `/opt/utils/rbpi-temp.sh`
- Cron: `rbpi-backup-crond`

---

## Minecraft Java Server

**Archivo:** `ubu2404/minecraft-server/minecraft-java.yml`
**Host:** `alphaprime-dev`

```yaml
image: itzg/minecraft-server
port: 25565
environment:
  EULA: "TRUE"
volume: ./data
```
