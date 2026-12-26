---
tags: [servicio, syncthing, sync, archivos, docker]
---

# Syncthing — Sincronización de Archivos

Sincronización P2P de archivos entre dispositivos (sin servidor central en la nube). Corre en dos hosts que son pares entre sí y sincronizan las carpetas **Photos** y **Videos** en modo *send & receive*: alphaprime las toma del NAS y blackmamba guarda una copia en su disco NVMe local.

## Datos del servicio

| Parámetro | Valor |
|---|---|
| **Hosts** | `alphaprime.sismonda.local`, `blackmamba.sismonda.local` (grupo `[syncthing]` del inventario) |
| **Imagen** | `syncthing/syncthing:latest` |
| **Playbook** | `ubu2404/syncthing/syncthing.yml` |
| **Variables por host** | `ubu2404/syncthing/vars.yml` |
| **Compose** | `/opt/docker/syncthing/compose.yml` (plantilla) |
| **Red** | `network_mode: host` |

```bash
ansible-playbook -i hosts ubu2404/syncthing/syncthing.yml [--limit <host>]
```

El playbook corre de a un host (`serial: 1`). Si el unit ya estaba activo, aplica el compose con `do.sh start`, que solo recrea el contenedor si el compose cambió.

## Diferencias entre hosts

Lo que cambia entre hosts está en `vars.yml`. alphaprime conserva su layout anterior para no tener que editar las rutas de las carpetas en su `config.xml` ni forzar un rescan.

| | alphaprime | blackmamba |
|---|---|---|
| Device ID | `M464IFO…` | `OUOCV5V…` |
| `hostname` del contenedor | `alphaprime` | `syncthing-pc` |
| Configuración | `./config` → `/var/syncthing/config` | `./data` → `/var/syncthing` (config en `./data/config`) |
| Photos | `/mnt/storage/Photos` (NFS) → `/var/syncthing/Photos` | `/mnt/photos_videos/Photos` (NVMe local) → `/Photos` |
| Videos | `/mnt/storage/Videos` (NFS) → `/var/syncthing/Videos` | `/mnt/photos_videos/Videos` (NVMe local) → `/Videos` |
| GUI (`config.xml`) | `0.0.0.0:8384`, sin TLS | `127.0.0.1:8384`, con TLS |
| Incluye `modules/nfs.yml` | Sí | No (el NFS lo monta `basic/nfs.yml`, Syncthing no lo usa) |

`STGUIADDRESS` va vacío en el compose para que la dirección de la GUI la decida el `config.xml` de cada host. La imagen ya trae el healthcheck (`/rest/noauth/health`), así que el compose no lo repite.

Para entrar a la GUI de blackmamba desde otra máquina: `ssh -L 8384:127.0.0.1:8384 blackmamba.sismonda.local` y abrir `https://localhost:8384`.

## Puertos

Con `network_mode: host` no se publican puertos: Syncthing escucha directo en el host. El discovery local (21027/udp) ve la LAN real.

| Puerto | Protocolo | Función |
|---|---|---|
| `8384` | TCP | WebUI (ver la tabla de arriba) |
| `22000` | TCP/UDP | Transferencia de archivos (TCP y QUIC) |
| `21027` | UDP | Discovery local de dispositivos |

## Systemd

Servicio: `syncthing.service`, el mismo en los dos hosts.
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

## Arranque sin almacenamiento

El NAS tarda más que los hosts en levantar después de un corte de luz, así que el servicio espera al almacenamiento (aplicado en alphaprime el 2026-11-25):

- **`do.sh start` y `upgrade`** verifican las rutas de `storage_paths` (`vars.yml`) con `timeout 30 stat` y fallan si no están. Así Docker no crea las rutas vacías en el disco del sistema. En blackmamba protege contra que el disco NVMe no haya montado. `do.sh stop` no necesita el almacenamiento.
- **El unit** reintenta cada 30 s, sin límite, hasta que el almacenamiento aparece. Cuelga de `docker.service` y no de `multi-user.target` para que los reintentos no dejen el boot "en curso".
- **El playbook** inicia el unit con `no_block` para no colgarse con el almacenamiento caído, y usa `systemctl reenable` para borrar el enlace viejo de `multi-user.target`.

Ver [[../Infrastructure/Almacenamiento#Recuperación tras un corte de luz|Almacenamiento → Recuperación tras un corte de luz]].

## Actualizaciones automáticas

- Playbook: `ubu2404/syncthing/update-syncthing.yml`
- Cron: `ubu2404/syncthing/cron-update-syncthing.yml`, sábados 22:30 desde alphaprime
- Logs: `/var/log/ansible-update-syncthing.log` en alphaprime (salida de Ansible) y en cada host (versiones antes y después)

Actualiza de a un host. Si la verificación falla, revierte ese host y no sigue con el otro (`any_errors_fatal`), así nunca quedan los dos pares caídos. El pull se hace antes de parar el servicio, con hasta 5 reintentos. La verificación espera a que el contenedor esté `healthy` (la GUI de blackmamba no se ve desde afuera) y al puerto 22000.

## Notas

- Hasta el 2026-11-25 el playbook apuntaba a `alphaprime-dev`, que está comentado en el inventario. El 2026-12-26 pasó a cubrir los dos hosts y se borró el `docker-compose.yml` viejo de alphaprime.
- blackmamba se armó a mano el 2026-12-26 (compose con `syncthing:2.2.0`, sin unit de systemd). La receta toma ese compose como base; `latest` y `2.2.0` eran la misma imagen ese día.
