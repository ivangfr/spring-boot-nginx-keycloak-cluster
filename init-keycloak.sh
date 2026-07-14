#!/usr/bin/env bash

set -e

if [[ -z $(docker ps --filter "name=keycloak1" -q) ]]; then
  echo "[ERROR] You must initialize the environment (./init-environment.sh) before initializing keycloak"
  exit 1
fi

KEYCLOAK_HOST_PORT=${1:-"keycloak-cluster.lb"}
KEYCLOAK_BASE_URL="http://$KEYCLOAK_HOST_PORT"

echo
echo "KEYCLOAK_BASE_URL: $KEYCLOAK_BASE_URL"
echo

echo "Getting admin access token"
echo "=========================="

ADMIN_TOKEN=$(curl -s -X POST "$KEYCLOAK_BASE_URL/realms/master/protocol/openid-connect/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "username=admin" \
  -d 'password=admin' \
  -d 'grant_type=password' \
  -d 'client_id=admin-cli' | jq -r '.access_token')

if [[ -z "$ADMIN_TOKEN" || "$ADMIN_TOKEN" == "null" ]]; then
  echo "[ERROR] Failed to get admin token"
  exit 1
fi

echo

echo "Creating realm"
echo "=============="

curl -si -X POST "$KEYCLOAK_BASE_URL/admin/realms" \
  -H "Authorization: Bearer $ADMIN_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"realm": "company-services", "enabled": true}' || true

echo "Disabling required action Verify Profile"
echo "----------------------------------------"

VERIFY_PROFILE=$(curl -s "$KEYCLOAK_BASE_URL/admin/realms/company-services/authentication/required-actions/VERIFY_PROFILE" \
  -H "Authorization: Bearer $ADMIN_TOKEN" | jq '.enabled = false')

curl -si -X PUT "$KEYCLOAK_BASE_URL/admin/realms/company-services/authentication/required-actions/VERIFY_PROFILE" \
  -H "Authorization: Bearer $ADMIN_TOKEN" \
  -H "Content-Type: application/json" \
  -d "$VERIFY_PROFILE"

echo "Creating client"
echo "==============="

curl -si -X POST "$KEYCLOAK_BASE_URL/admin/realms/company-services/clients" \
  -H "Authorization: Bearer $ADMIN_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"clientId": "simple-service", "directAccessGrantsEnabled": true, "redirectUris": ["http://localhost:9080/*"]}' || true

CLIENT_ID=$(curl -s "$KEYCLOAK_BASE_URL/admin/realms/company-services/clients?clientId=simple-service" \
  -H "Authorization: Bearer $ADMIN_TOKEN" | jq -r '.[0].id')

echo "CLIENT_ID=$CLIENT_ID"
echo

echo "Getting client secret"
echo "====================="

SIMPLE_SERVICE_CLIENT_SECRET=$(curl -s -X GET "$KEYCLOAK_BASE_URL/admin/realms/company-services/clients/$CLIENT_ID/client-secret" \
  -H "Authorization: Bearer $ADMIN_TOKEN" | jq -r '.value')

echo "SIMPLE_SERVICE_CLIENT_SECRET=$SIMPLE_SERVICE_CLIENT_SECRET"
echo

echo "Creating client role"
echo "===================="

curl -si -X POST "$KEYCLOAK_BASE_URL/admin/realms/company-services/clients/$CLIENT_ID/roles" \
  -H "Authorization: Bearer $ADMIN_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"name": "APP_USER"}' || true

APP_USER_CLIENT_ROLE_ID=$(curl -s "$KEYCLOAK_BASE_URL/admin/realms/company-services/clients/$CLIENT_ID/roles/APP_USER" \
  -H "Authorization: Bearer $ADMIN_TOKEN" | jq -r '.id')

echo "APP_USER_CLIENT_ROLE_ID=$APP_USER_CLIENT_ROLE_ID"
echo

echo "Creating group"
echo "=============="

curl -si -X POST "$KEYCLOAK_BASE_URL/admin/realms/company-services/groups" \
  -H "Authorization: Bearer $ADMIN_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"name": "USERS"}' || true

USERS_GROUP_ID=$(curl -s "$KEYCLOAK_BASE_URL/admin/realms/company-services/groups?search=USERS" \
  -H "Authorization: Bearer $ADMIN_TOKEN" | jq -r '.[0].id')

echo "USERS_GROUP_ID=$USERS_GROUP_ID"
echo

echo "Assigning client role to group"
echo "=============================="

curl -si -X POST "$KEYCLOAK_BASE_URL/admin/realms/company-services/groups/$USERS_GROUP_ID/role-mappings/clients/$CLIENT_ID" \
  -H "Authorization: Bearer $ADMIN_TOKEN" \
  -H "Content-Type: application/json" \
  -d "[{\"id\": \"$APP_USER_CLIENT_ROLE_ID\", \"name\": \"APP_USER\"}]"

echo "Creating user"
echo "============="

curl -si -X POST "$KEYCLOAK_BASE_URL/admin/realms/company-services/users" \
  -H "Authorization: Bearer $ADMIN_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"username": "user-test", "enabled": true, "credentials": [{"type": "password", "value": "123", "temporary": false}]}' || true

USER_ID=$(curl -s "$KEYCLOAK_BASE_URL/admin/realms/company-services/users?username=user-test&exact=true" \
  -H "Authorization: Bearer $ADMIN_TOKEN" | jq -r '.[0].id')

echo "USER_ID=$USER_ID"
echo

echo "Assigning group to user"
echo "======================="

curl -si -X PUT "$KEYCLOAK_BASE_URL/admin/realms/company-services/users/$USER_ID/groups/$USERS_GROUP_ID" \
  -H "Authorization: Bearer $ADMIN_TOKEN"

echo "Getting user-test access token"
echo "=============================="

curl -s -X POST "$KEYCLOAK_BASE_URL/realms/company-services/protocol/openid-connect/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "username=user-test" \
  -d "password=123" \
  -d "grant_type=password" \
  -d "client_secret=$SIMPLE_SERVICE_CLIENT_SECRET" \
  -d "client_id=simple-service" | jq -r .access_token

echo
echo "============================"
echo "SIMPLE_SERVICE_CLIENT_SECRET=$SIMPLE_SERVICE_CLIENT_SECRET"
echo "============================"
