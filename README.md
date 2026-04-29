# CircleCI -> Authentik OIDC -> Kubernetes

Reference implementation for using a CircleCI job OIDC token as workload identity, exchanging it via Authentik, and running `kubectl` without storing a static Kubernetes service account token in CI.

## Flow

1. CircleCI job gets `CIRCLE_OIDC_TOKEN_V2`.
2. Job POSTs token to Authentik OAuth2 token endpoint with `client_assertion_type=jwt-bearer`.
3. Authentik validates the CircleCI JWT against configured trusted OIDC source/JWKS.
4. Authentik returns short-lived `access_token`.
5. Job writes kubeconfig and runs `kubectl get nodes`.

## Required CircleCI Context Variables

- `AUTHENTIK_OIDC_TOKEN_URL` (example: `https://auth.example.com/application/o/token/`)
- `AUTHENTIK_CLIENT_ID` (example: `kubernetes-cluster`)
- `KUBE_API_SERVER` (example: `https://citadel.example.com:6443`)
- `KUBE_CA_B64` (base64 CA cert for the Kubernetes API server)

## Authentik Requirements

- Kubernetes OAuth2 provider exists and is trusted by kube-apiserver OIDC settings.
- Provider is configured with JWT federation source that trusts CircleCI Server OIDC issuer/JWKS.
- Provider adds group claim for CI path (example: `circleci-oidc`) and Kubernetes RBAC binds `oidc:circleci-oidc`.

## Run

Push to GitHub and trigger the `oidc-kubectl-smoke` workflow. The job succeeds when both:

- `kubectl get nodes`
- `kubectl get ns`

return successfully.
