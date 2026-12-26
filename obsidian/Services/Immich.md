---
tags: [servicio, fotos, media, docker]
---

# Immich — Backup y gestión de fotos/videos

Servidor self-hosted de backup y organización de fotos y videos (alternativa a Google Photos).

## Datos del servicio

| Parámetro | Valor |
|---|---|
| **Host** | `alphaprime.sismonda.local` |
| **Imagen Server** | `ghcr.io/immich-app/immich-server:${IMMICH_VERSION:-release}` |
| **Imagen ML** | `ghcr.io/immich-app/immich-machine-learning:${IMMICH_VERSION:-release}` |
| **Imagen DB** | `ghcr.io/immich-app/postgres:14-vectorchord0.4.3-pgvectors0.2.0` |
| **Imagen Redis** | `docker.io/valkey/valkey:8` |
| **Playbook** | `ubu2404/immich/immich.yml` |
| **Compose** | `/opt/docker/immich/compose.yml` |

## Puertos

| Puerto | Servicio |
|---|---|
| `2283` | Immich Server (API + web) |

## Acceso externo

`immich.sismonda.com.ar` pasa por Cloudflare y por el túnel de rbpi5002:

```
Cloudflare → cloudflared (ext-www, rbpi5002) → NPM de ext-www (proxy_host/6.conf) → 10.0.0.11:2283
```

- El proxy host de NPM tiene `client_max_body_size 20000m`, así que no limita las subidas.
- **Cloudflare corta toda request de más de 100 MB** (planes Free/Pro) y devuelve 413 sin pasarla al túnel. La app del teléfono muestra que el archivo es muy grande, y ni el log de NPM ni el de Immich registran nada. No se puede cambiar desde la configuración de Cloudflare.
- Para subir videos de más de 100 MB, usar la URL local `http://10.0.0.11:2283`. Se puede configurar en la app con "Cambio automático de URL" (Configuración → Red), que la usa cuando el teléfono está en el Wi-Fi de casa, o usarla por la VPN de WireGuard.
- Ver también [[Nginx Proxy Manager]] (el NPM de rbpi5002 es una instancia aparte del de rbpi5001).

## Almacenamiento

```
/opt/docker/immich/
├── library/        ← fotos/videos subidos (UPLOAD_LOCATION)
├── postgres/       ← datos de la base (DB_DATA_LOCATION)
├── compose.yml
├── hwaccel.transcoding.yml
├── hwaccel.ml.yml
├── do.sh
└── .env            ← no se commitea, contiene secretos
```

> Nota: a diferencia de la convención general (`/var/docker-data/{servicio}/`), los datos quedan
> dentro de `/opt/docker/immich/` porque el servicio ya estaba desplegado manualmente así antes de
> incorporarlo a Ansible. No se migraron para evitar el riesgo de mover ~datos reales de fotos.

Además monta como solo lectura, para importar contenido existente:
- `/mnt/storage/Photos/JPG` → `/mnt/JPG`
- `/mnt/storage/Videos/MP4` → `/mnt/MP4`

## Variables de entorno requeridas

Crear `/opt/docker/immich/.env` manualmente (contiene secretos, **no se commitea**):

```
UPLOAD_LOCATION=./library
DB_DATA_LOCATION=./postgres
TZ=America/Argentina/Buenos_Aires
IMMICH_VERSION=v3.3.6
DB_PASSWORD=<password-aleatorio>
DB_USERNAME=postgres
DB_DATABASE_NAME=immich
HSA_OVERRIDE_GFX_VERSION=<solo si se habilita aceleración ROCm>
```

El playbook `immich.yml` **aborta si `.env` no existe** — no lo genera automáticamente porque
contiene la contraseña de la base de datos.

## Aceleración por hardware

`hwaccel.transcoding.yml` y `hwaccel.ml.yml` están presentes pero **sin activar** (el servicio usa
el backend `cpu` en ambos casos). Para habilitar transcodificación o inferencia acelerada, editar
`compose.yml` y descomentar la sección `extends` correspondiente con el backend adecuado
(`vaapi`, `rocm`, etc. — ver comentarios en cada archivo).

## Gestión con `do.sh`

```bash
./do.sh start      # inicia los contenedores
./do.sh stop        # detiene los contenedores
./do.sh upgrade      # pull de imágenes + recrear contenedores
```

## Systemd

Servicio: `immich.service`
```
Requires=docker.service
Wants=network-online.target
After=docker.service network-online.target
StartLimitIntervalSec=0
WorkingDirectory=/opt/docker/immich/
ExecStart=/opt/docker/immich/do.sh start
ExecStop=/opt/docker/immich/do.sh stop
Restart=on-failure
RestartSec=30
[Install]
WantedBy=docker.service
```

## Arranque sin NFS

El NAS tarda más que los hosts en levantar después de un corte de luz, así que el servicio espera al NFS (aplicado el 2026-11-25):

- **`do.sh start` y `upgrade`** verifican `/mnt/storage/Photos/JPG` y `/mnt/storage/Videos/MP4` con `timeout 30 stat` y fallan si no están. Así Docker no crea las rutas en el disco local, lo que dejaría las carpetas vacías. Solo `immich_server` usa el NFS, pero se espera con todo el stack. `do.sh stop` no necesita el NFS.
- **El unit** reintenta cada 30 s, sin límite, hasta que el NFS aparece. Cuelga de `docker.service` y no de `multi-user.target` para que los reintentos no dejen el boot "en curso".
- **`update-immich.yml`** espera hasta 300 s al iniciar el servicio. Si el NFS está caído durante el cron, hace rollback en vez de colgarse.
- **El playbook** inicia el unit con `no_block` para no colgarse con el NFS caído, y usa `systemctl reenable` para borrar el enlace viejo de `multi-user.target`.

Ver [[../Infrastructure/Almacenamiento#Recuperación tras un corte de luz|Almacenamiento → Recuperación tras un corte de luz]].

## Actualizaciones automáticas

- Playbook: `ubu2404/immich/update-immich.yml`
- Cron: `ubu2404/immich/cron-update-immich.yml` — domingos 23:15
- Log: `/var/log/ansible-update-immich.log`

Ver [[Playbooks/Actualizaciones Automáticas]] para el flujo completo con rollback.

**La versión está fija en `.env` (`IMMICH_VERSION`)**, así que el cron semanal solo vuelve a bajar esa misma versión y reinicia: no instala versiones nuevas. Cuando Immich avisa que hay una actualización:

1. Leer las notas de las versiones intermedias en GitHub y comparar las imágenes del `docker-compose.yml` oficial de la versión nueva con el `compose.yml` del repo.
2. Hacer un dump de la base: `docker exec immich_postgres pg_dumpall --clean --if-exists --username=postgres | gzip > <archivo>.sql.gz`. Las migraciones no tienen vuelta atrás: el rollback del playbook vuelve a las imágenes anteriores pero no deshace la base, así que para volver hay que restaurar este dump.
3. Cambiar `IMMICH_VERSION` en `/opt/docker/immich/.env` y correr `update-immich.yml`. El playbook para el servicio antes del pull: el corte dura lo que tarde la descarga.
4. Revisar en `docker logs immich_server` que las migraciones terminen con `Finished running migrations`.

Al arrancar una versión nueva, Immich puede reimportar la geodata y avisar `Detected schema drift` porque faltan los índices de `geodata_places`. Es transitorio: se crean al terminar la importación.

### Historial

| Fecha | Cambio | Dump previo |
|---|---|---|
| 2026-09-11 | v3.0.2 → v3.2.0 | — |
| 2026-11-05 | v3.2.0 → v3.3.6 (corte de 09:17:10 a 09:17:51) | `/opt/docker/immich/backups-upgrade-v3.3.6/` y `/mnt/storage/backups/alphaprime-immich-upgrade-20261105/` |

El compose oficial de v3.3.6 usa `valkey:9`; acá sigue en `valkey:8`.
