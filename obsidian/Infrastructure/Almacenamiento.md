---
tags: [infraestructura, nfs, storage, almacenamiento]
---

# Almacenamiento NFS

## Servidor NFS

| Parámetro | Valor |
|---|---|
| Servidor | `10.0.0.9` |
| Export | `/storage` |
| Mount local | `/mnt/storage` |

## Opciones de montaje

```
rw, soft, x-systemd.automount
rsize=131072, wsize=131072
```

- `rsize/wsize = 131072` (128 KB) — optimizado para throughput
- `x-systemd.automount` — montaje automático bajo demanda
- `soft` — falla suavemente ante timeouts (no bloquea)

## Playbook

`ubu2404/modules/nfs.yml` — instala `nfs-common`, crea el mount en `/etc/fstab` e instala las protecciones de la sección siguiente. Lo incluyen `ubu2404/basic/basic.yml`, `ubu2404/basic/nfs.yml` (solo el módulo), `ubu2404/ext-www/ext-www.yml`, `ubu2404/phwrgrd/phwrgrd.yml`, `ubu2404/torrents/torrents.yml`, `ubu2404/plex/plex.yml`, `ubu2404/immich/immich.yml`, `ubu2404/syncthing/syncthing.yml` y `utils/rbpi.yml`.

## Recuperación tras un corte de luz

Después de un corte, el host puede arrancar antes que la red o que el NAS, que tarda más que las Raspberry en levantar. Mientras tanto el NAS responde `access denied by server` porque todavía no tiene los exports listos. Si eso pasa, el automount falla varias veces seguidas, queda en `mount-start-limit-hit` y systemd no lo reintenta aunque el NFS vuelva. Dos piezas lo cubren:

| Pieza | Qué hace |
|---|---|
| `nfs-automount-recover.timer` + `/usr/local/sbin/nfs-automount-recover` | Cada minuto, si `mnt-storage.automount` no está activo y `/mnt/storage` no está montado, hace `reset-failed` y lo vuelve a arrancar. Mira `is-active` y no `is-failed` porque un `daemon-reload` lo pasa de `failed` a `inactive` |
| `ubu2404/modules/network-online.yml` | Habilita `systemd-networkd-wait-online` para la interfaz principal, con timeout de 60 s, para que `network-online.target` signifique que hay ruta |

Habilitar `wait-online` no alcanza en los hosts con `optional: true` en netplan: netplan agrega una condición que lo saltea y esa interfaz no cuenta para "online". Por eso hay un drop-in, `50-interfaz-principal.conf`, que anula esa condición y nombra la interfaz. Con NetworkManager el módulo no hace nada.

Estas piezas no reemplazan los reintentos: un NAS lento puede responder después de que la red ya esté lista. Los servicios que usan el NFS tienen que tolerar que no esté al arrancar. Ver [[../Services/Nextcloud y WordPress#Arranque sin NFS|ext-www → Arranque sin NFS]].

Los servicios no tienen que montar el NFS a mano: un `mount` manual puede trabarse minutos y deja el automount en `failed`. Hay que acceder a la ruta y dejar que actúe el automount.

**Dónde está aplicado:**

| Host | Fecha | Servicios que esperan al NFS |
|---|---|---|
| rbpi5002 | 2026-11-03 | ext-www (AudioBookShelf) |
| rbpi5001 | 2026-11-03 | torrents, phwrgrd (sync opcional) |
| rbpi4001 | 2026-11-03 (reinicio de prueba el 2026-11-25) | phwrgrd (sync opcional) |
| rbpi4002 | 2026-11-03 (sin reiniciar) | phwrgrd (sync opcional) |
| alphaprime | 2026-11-25 | Plex, Immich, Syncthing |
| blackmamba | 2026-11-25 | ninguno |
| rbpi3-001 | 2026-11-25 | ninguno |

rbpi4003 y rbpi4004 no montan el NFS. alphaprime, blackmamba y rbpi3-001 usan NetworkManager, así que `network-online.yml` no hace nada en ellos. Hasta el 2026-11-25, blackmamba montaba el NFS sin `x-systemd.automount`. El automount empieza a usarse en el próximo reinicio: hasta entonces sigue el montaje directo y el timer no hace nada.

**Prueba en rbpi4001 (2026-11-25):** reinicio con el NAS bloqueado por iptables desde antes de la red (REJECT, no el `access denied` real). Pi-hole, WireGuard y SearXNG levantaron alrededor del minuto y el DNS respondió. `phwrgrd-sync` falló, como se esperaba. Al quitar el bloqueo, el siguiente `phwrgrd-sync.timer` disparó el automount, montó el NFS y sincronizó sin intervención. El host quedó en `running`.

Con el NFS caído, `multi-user.target` se demora cerca de 2 minutos: el primer acceso a `/mnt/storage` dispara un montaje, `mount.nfs` reintenta unos 70 s y `remote-fs.target` lo espera. Los servicios que no ordenan después de `multi-user.target` no se ven afectados.

Para aplicarlo en un host sin el resto de `basic.yml`: `ansible-playbook -i hosts ubu2404/basic/nfs.yml --limit <host>`.

## Estructura de directorios en NFS

```
/mnt/storage/
├── Plex/
│   └── Videos/
│       ├── Movies/         ← Radarr
│       └── TV Shows/       ← Sonarr
├── Videos/                 ← Videos generales (Plex)
├── Photos/                 ← Syncthing
├── Downloads/
│   └── transmission/       ← Transmission torrent client
└── pihole/                 ← Configuración Pi-Hole sincronizada
```

## Servicios que usan NFS

| Servicio | Ruta |
|---|---|
| [[../Services/Plex\|Plex]] | `/mnt/storage/Plex`, `/mnt/storage/Videos` |
| [[../Services/Torrents\|Radarr]] | `/mnt/storage/Plex/Videos/Movies` |
| [[../Services/Torrents\|Sonarr]] | `/mnt/storage/Plex/Videos/TV Shows` |
| [[../Services/Torrents\|Bazarr]] | `/mnt/storage/Plex/Videos/Movies`, `/mnt/storage/Plex/Videos/TV Shows` |
| [[../Services/Torrents\|Transmission]] | `/mnt/storage/Downloads/transmission` |
| [[../Services/Syncthing\|Syncthing]] (alphaprime) | `/mnt/storage/Photos`, `/mnt/storage/Videos` |
| [[../Services/Pi-Hole + WireGuard\|Pi-Hole]] | `/mnt/storage/pihole` |
| [[../Services/AudioBookShelf\|AudioBookShelf]] | `/mnt/storage/Downloads/AudioLibros` |

## Discos locales fuera de `/var/docker-data`

| Host | Montaje | Disco | Uso |
|---|---|---|---|
| blackmamba | `/mnt/photos_videos` | `/dev/nvme1n1p1`, ext4, 3,6 TB (en `/etc/fstab` por UUID, no lo gestiona Ansible) | Copia de Photos y Videos que mantiene [[../Services/Syncthing\|Syncthing]] sincronizada con alphaprime |

La config de Syncthing también queda fuera de `/var/docker-data`: `/opt/docker/syncthing/config` en alphaprime y `/opt/docker/syncthing/data` en blackmamba (layout heredado; ver [[../Services/Syncthing#Diferencias entre hosts|Syncthing]]).

## Storage local persistente (por servicio)

Cada servicio mantiene sus datos en el host local bajo `/var/docker-data/`:

```
/var/docker-data/
├── npm/                    ← Nginx Proxy Manager (certs, DB)
├── torrents/               ← Prowlarr, Radarr, Sonarr, Bazarr configs
│   ├── prowlarr/
│   ├── radarr/
│   ├── sonarr/
│   ├── bazarr/
│   └── transmission/
├── ext-www/                ← Nextcloud, WordPress, MariaDB, AudioBookShelf
│   ├── mysql/
│   ├── nextcloud/
│   ├── wordpress/
│   └── audiobookshelf/
├── zot/                    ← Zot OCI Registry — blobs y manifests (rbpi4002)
└── ianews/                 ← compartido entre piezas del proyecto ianews (rbpi4004)
    └── scraper/
        └── output/         ← JSON por nota, dedup
```
