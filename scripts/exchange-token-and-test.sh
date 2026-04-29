#!/usr/bin/env bash
set -euo pipefail

for key in AUTHENTIK_OIDC_TOKEN_URL AUTHENTIK_CLIENT_ID KUBE_API_SERVER KUBE_CA_B64; do
  if [[ -z "${!key:-}" ]]; then
    echo "Missing required env var: ${key}"
    exit 1
  fi
done

if [[ -z "${CIRCLE_OIDC_TOKEN_V2:-}" ]]; then
  echo "CIRCLE_OIDC_TOKEN_V2 is missing. Ensure OIDC is enabled on CircleCI Server."
  exit 1
fi

TOKEN_RESPONSE="$(
  curl -fsSL -X POST "${AUTHENTIK_OIDC_TOKEN_URL}" \
    -H "Content-Type: application/x-www-form-urlencoded" \
    --data-urlencode "grant_type=client_credentials" \
    --data-urlencode "client_id=${AUTHENTIK_CLIENT_ID}" \
    --data-urlencode "client_assertion_type=urn:ietf:params:oauth:client-assertion-type:jwt-bearer" \
    --data-urlencode "client_assertion=${CIRCLE_OIDC_TOKEN_V2}"
)"

ACCESS_TOKEN="$(printf '%s' "${TOKEN_RESPONSE}" | jq -r '.access_token')"
if [[ -z "${ACCESS_TOKEN}" || "${ACCESS_TOKEN}" == "null" ]]; then
  echo "Token exchange failed. Raw response:"
  printf '%s\n' "${TOKEN_RESPONSE}"
  exit 1
fi

mkdir -p "${HOME}/.kube"
CA_PATH="${HOME}/.kube/ehws-ca.crt"
printf '%s' "${KUBE_CA_B64}" | base64 -d > "${CA_PATH}"

cat > "${HOME}/.kube/config" <<EOF
apiVersion: v1
kind: Config
clusters:
  - name: ehws
    cluster:
      server: ${KUBE_API_SERVER}
      certificate-authority: ${CA_PATH}
users:
  - name: circleci-oidc
    user:
      token: ${ACCESS_TOKEN}
contexts:
  - name: ehws
    context:
      cluster: ehws
      user: circleci-oidc
current-context: ehws
EOF

kubectl version --client
kubectl get nodes
kubectl get ns
