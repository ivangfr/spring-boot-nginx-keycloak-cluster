#!/usr/bin/env bash

POSTGRES_VERSION="19.0"
KEYCLOAK_VERSION="26.8.2"
NGINX_VERSION="1.31.10"
SIMPLE_SERVICE_VERSION="1.0.0"

if [[ "$(docker images -q ivanfranchin/simple-service:${SIMPLE_SERVICE_VERSION} 2> /dev/null)" == "" ]] ; then
  echo "[WARNING] Before initialize the environment, build the simple-service Docker image"
  exit 1
fi

source scripts/my-functions.sh

echo
echo "Starting environment"
echo "===================="

echo
echo "Creating network"
echo "----------------"
docker network create spring-boot-nginx-keycloak-cluster-net

echo
echo "Starting postgres"
echo "-----------------"

docker run -d \
  --name postgres \
  -p 5432:5432 \
  -e POSTGRES_DB=keycloak \
  -e POSTGRES_USER=keycloak \
  -e POSTGRES_PASSWORD=password \
  --restart unless-stopped \
  --network=spring-boot-nginx-keycloak-cluster-net \
  postgres:${POSTGRES_VERSION}

echo
echo "Starting keycloak 1"
echo "-------------------"

docker run -d \
  --name keycloak1 \
  -e KC_BOOTSTRAP_ADMIN_USERNAME=admin \
  -e KC_BOOTSTRAP_ADMIN_PASSWORD=admin \
  -e KC_DB=postgres \
  -e KC_DB_URL_HOST=postgres \
  -e KC_DB_URL_DATABASE=keycloak \
  -e KC_DB_USERNAME=keycloak \
  -e KC_DB_PASSWORD=password \
  -e KC_CACHE=ispn \
  -e KC_HOSTNAME=keycloak-cluster.lb \
  -e KC_PROXY_HEADERS=xforwarded \
  -e KC_LOG_LEVEL=INFO,org.infinispan:DEBUG,org.keycloak.events:DEBUG \
  -v $PWD/keycloak/company-services-realm.json:/opt/keycloak/data/import/company-services-realm.json:ro \
  --restart unless-stopped \
  --network=spring-boot-nginx-keycloak-cluster-net \
  quay.io/keycloak/keycloak:${KEYCLOAK_VERSION} start-dev --import-realm

echo
echo "Starting keycloak 2"
echo "-------------------"

docker run -d \
  --name keycloak2 \
  -e KC_BOOTSTRAP_ADMIN_USERNAME=admin \
  -e KC_BOOTSTRAP_ADMIN_PASSWORD=admin \
  -e KC_DB=postgres \
  -e KC_DB_URL_HOST=postgres \
  -e KC_DB_URL_DATABASE=keycloak \
  -e KC_DB_USERNAME=keycloak \
  -e KC_DB_PASSWORD=password \
  -e KC_CACHE=ispn \
  -e KC_HOSTNAME=keycloak-cluster.lb \
  -e KC_PROXY_HEADERS=xforwarded \
  -e KC_LOG_LEVEL=INFO,org.infinispan:DEBUG,org.keycloak.events:DEBUG \
  -v $PWD/keycloak/company-services-realm.json:/opt/keycloak/data/import/company-services-realm.json:ro \
  --restart unless-stopped \
  --network=spring-boot-nginx-keycloak-cluster-net \
  quay.io/keycloak/keycloak:${KEYCLOAK_VERSION} start-dev --import-realm

echo
wait_for_container_log "postgres" "database system is ready"

echo
wait_for_container_log "keycloak1" "started in"

echo
wait_for_container_log "keycloak2" "started in"

echo
echo "Starting simple-service 1"
echo "-------------------------"

docker run -d \
  --name simple-service1 \
  --restart unless-stopped \
  --network=spring-boot-nginx-keycloak-cluster-net \
  ivanfranchin/simple-service:${SIMPLE_SERVICE_VERSION}

echo
echo "Starting simple-service 2"
echo "-------------------------"

docker run -d \
  --name simple-service2 \
  --restart unless-stopped \
  --network=spring-boot-nginx-keycloak-cluster-net \
  ivanfranchin/simple-service:${SIMPLE_SERVICE_VERSION}

echo
wait_for_container_log "simple-service1" "Started"

echo
wait_for_container_log "simple-service2" "Started"

echo
echo "Starting nginx"
echo "--------------"

docker run -d \
  --name nginx \
  --hostname keycloak-cluster.lb \
  -p 80:80 \
  -v $PWD/nginx/nginx.conf:/etc/nginx/nginx.conf:ro \
  --restart unless-stopped \
  --network spring-boot-nginx-keycloak-cluster-net \
  nginx:${NGINX_VERSION}

echo
wait_for_container_log "nginx" "ready for start up"

echo
echo "Environment Up and Running"
echo "=========================="
echo

REALM_FILE="keycloak/company-services-realm.json"
SIMPLE_SERVICE_CLIENT_SECRET=$(jq -r '.clients[] | select(.clientId=="simple-service") | .secret' "$REALM_FILE")

echo "============================"
echo "SIMPLE_SERVICE_CLIENT_SECRET=$SIMPLE_SERVICE_CLIENT_SECRET"
echo "============================"
