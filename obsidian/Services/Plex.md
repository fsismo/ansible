---
tags: [servicio, plex, media, streaming, docker, gpu]
---

# Plex Media Server

Servidor de streaming multimedia con transcodificación por hardware.

## Datos del servicio

| Parámetro | Valor |
|---|---|
| **Host** | `alphaprime.sismonda.local` |
| **Imagen** | `plexinc/pms-docker` |
| **Playbook** | `ubu2404/plex/plex.yml` |
| **Compose** | `/opt/docker/plex/compose.yml` |
| **Advertise IP** | `10.0.0.11:32400` |

## Puertos

| Puerto | Función |
|---|---|
| `32400` | Plex Media Server (principal) |
| `32469` | DLNA |
| `3005` | Plex Companion |
| `8324` | Roku via Plex Companion |

## GPU — Transcodificación por hardware

```yaml
devices:
  - /dev/dri    # Intel/AMD GPU para transcodificación HW
```

## Volúmenes

| Volumen | Ruta local | Contenido |
|---|---|---|
| config | `./config` | Base de datos, metadata, thumbnails |
| media1 | `/mnt/storage/Plex/Videos` | Películas y series (via NFS) |
| media2 | `/mnt/storage/Videos` | Videos adicionales (via NFS) |

Ver [[../Infrastructure/Almacenamiento|Almacenamiento NFS]] para detalles del mount.

## Integración con stack de torrents

El contenido se descarga automáticamente via [[Torrents|stack Arr]]:
- **Radarr** → `/mnt/storage/Plex/Videos/Movies`
- **Sonarr** → `/mnt/storage/Plex/Videos/TV Shows`

Plex monitorea estas carpetas y actualiza la biblioteca automáticamente.

## Systemd

Servicio: `plex.service`
```
Requires=docker.service
Wants=network-online.target
After=docker.service network-online.target
StartLimitIntervalSec=0
WorkingDirectory=/opt/docker/plex/
ExecStart=/opt/docker/plex/do.sh start
ExecStop=/opt/docker/plex/do.sh stop
Restart=on-failure
RestartSec=30
[Install]
WantedBy=docker.service
```

## Arranque sin NFS

El NAS tarda más que los hosts en levantar después de un corte de luz, así que el servicio espera al NFS (aplicado el 2026-11-25):

- **`do.sh start` y `upgrade`** verifican `/mnt/storage/Plex/Videos` y `/mnt/storage/Videos` con `timeout 30 stat` y fallan si no están. Así Docker no crea las rutas en el disco local, lo que dejaría las carpetas vacías. Con la biblioteca vacía, Plex podría marcar todo como borrado. `do.sh stop` no necesita el NFS.
- **El unit** reintenta cada 30 s, sin límite, hasta que el NFS aparece. Cuelga de `docker.service` y no de `multi-user.target` para que los reintentos no dejen el boot "en curso".
- **El playbook** inicia el unit con `no_block` para no colgarse con el NFS caído, y usa `systemctl reenable` para borrar el enlace viejo de `multi-user.target`.

Ver [[../Infrastructure/Almacenamiento#Recuperación tras un corte de luz|Almacenamiento → Recuperación tras un corte de luz]].
