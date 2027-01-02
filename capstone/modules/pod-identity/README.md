# Pod Identity module

Gives one Kubernetes service account the permissions in a policy that you pass in.

Used in module 10 of the course.

## Example

```hcl
module "pod_identity" {
  source = "../modules/pod-identity"

  cluster_name    = "tfcourse-dev"
  name            = "tfcourse-dev-store"
  namespace       = "store"
  service_account = "store"
  policy_json     = data.aws_iam_policy_document.read_site.json
}
```

## Inputs

| Name | Required | What it does |
|---|---|---|
| `cluster_name` | Yes | EKS cluster name |
| `name` | Yes | Start of the IAM role name |
| `namespace` | Yes | Kubernetes namespace of the service account |
| `service_account` | Yes | Kubernetes service account that receives the permissions |
| `policy_json` | Yes | IAM policy document, as JSON |

## Outputs

| Name | What it is |
|---|---|
| `service_account` | Service account name, available once the permissions are in place. Use this output for your pods, because it waits 20 seconds after the association. |
