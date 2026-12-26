---
tags: [servicio, syncthing, sync, archivos, docker]
---

# Syncthing — Sincronización de Archivos

Sincronización P2P de archivos entre dispositivos (sin servidor central en la nube).

## Datos del servicio

| Parámetro | Valor |
|---|---|
| **Host** | `alphaprime.sismonda.local` |
| **Imagen** | `syncthing/syncthing` |
| **Playbook** | `ubu2404/syncthing/syncthing.yml` |
| **Compose** | `/opt/docker/syncthing/compose.yml` |

## Puertos

| Puerto | Protocolo | Función |
|---|---|---|
| `8384` | TCP | WebUI |
| `22000` | TCP/UDP | Transferencia de archivos |
| `21027` | UDP | Discovery de dispositivos |

## Volúmenes sincronizados

| Volumen | Ruta | Contenido |
|---|---|---|
| config | `./config` | Configuración Syncthing |
| Photos | `/mnt/storage/Photos` | Fotos (via NFS) |
| Videos | `/mnt/storage/Videos` | Videos (via NFS) |

## Systemd

Servicio: `syncthing.service`
```
Requires=docker.service
Wants=network-online.target
After=docker.service network-online.target
StartLimitIntervalSec=0
WorkingDirectory=/opt/docker/syncthing/
ExecStart=/opt/docker/syncthing/do.sh start
ExecStop=/opt/docker/syncthing/do.sh stop
Restart=on-failure
RestartSec=30
[Install]
WantedBy=docker.service
```

## Arranque sin NFS

El NAS tarda más que los hosts en levantar después de un corte de luz, así que el servicio espera al NFS (aplicado el 2026-11-25):

- **`do.sh start` y `upgrade`** verifican `/mnt/storage/Photos` y `/mnt/storage/Videos` con `timeout 30 stat` y fallan si no están. Así Docker no crea las rutas en el disco local, lo que dejaría las carpetas vacías. `do.sh stop` no necesita el NFS.
- **El unit** reintenta cada 30 s, sin límite, hasta que el NFS aparece. Cuelga de `docker.service` y no de `multi-user.target` para que los reintentos no dejen el boot "en curso".
- **El playbook** inicia el unit con `no_block` para no colgarse con el NFS caído, y usa `systemctl reenable` para borrar el enlace viejo de `multi-user.target`.

Ver [[../Infrastructure/Almacenamiento#Recuperación tras un corte de luz|Almacenamiento → Recuperación tras un corte de luz]].

## Notas

- Corre en `alphaprime`. Hasta el 2026-11-25 el playbook apuntaba a `alphaprime-dev`, que está comentado en el inventario.
- En el host queda un `docker-compose.yml` viejo junto a `compose.yml`. Compose usa `compose.yml`.
