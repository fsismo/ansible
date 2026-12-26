#!/bin/bash
# Author: Fernando Sismonda

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

# Rutas del NFS que usa el compose. Se accede por el automount en vez de montar
# a mano: un mount manual puede trabarse minutos y deja el automount en failed.
# Sin este control, Docker podría crear las rutas en el disco local y los
# contenedores arrancarían con las carpetas vacías.
NFS_PATHS=(/mnt/storage/Photos /mnt/storage/Videos)

function require_nfs() {
    local p
    for p in "${NFS_PATHS[@]}"; do
        if ! timeout 30 stat "$p" > /dev/null; then
            echo -e "${RED}NFS no disponible: $p${NC}"
            exit 1
        fi
    done
}

function start_docker() {
    echo -e "${BLUE}Starting Docker Compose...${NC}"
    require_nfs
    if ! docker compose up -d; then
        echo -e "${RED}Error starting Docker services.${NC}"
        exit 1
    fi
    echo -e "${GREEN}Docker services started successfully!${NC}"
}

function stop_docker() {
    echo -e "${BLUE}Stopping Docker Compose...${NC}"
    docker compose down && \
        echo -e "${GREEN}Docker services stopped successfully!${NC}" || \
        echo -e "${RED}Error stopping Docker services.${NC}"
}

function upgrade_dockers() {
    require_nfs
    echo -e "${BLUE}Upgrading Docker services...${NC}"
    docker compose pull && \
        docker compose up -d --force-recreate && \
        echo -e "${GREEN}Docker services upgraded successfully!${NC}" || \
        echo -e "${RED}Error upgrading Docker services.${NC}"
}

function show_usage() {
    echo -e "Usage: $0 [COMMAND]
Available commands:
  start    Start Docker services
  stop     Stop Docker services
  upgrade  Upgrade Docker services
"
}

case $1 in
    "start")   start_docker ;;
    "stop")    stop_docker ;;
    "upgrade") upgrade_dockers ;;
    *)         show_usage ;;
esac
