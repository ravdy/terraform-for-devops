# Order queue module

A queue for new orders, a queue for failed ones, and a Lambda function that writes a receipt for each order.

Used in module 11 of the course.

## Example

```hcl
module "orders" {
  source = "../modules/orders"

  name            = "tfcourse-dev"
  receipts_bucket = module.bucket["receipts"]
}
```

## Inputs

| Name | Required | What it does |
|---|---|---|
| `name` | Yes | Prefix for resource names |
| `receipts_bucket` | Yes | Bucket that receives the receipts |
| `shop_email` | No | The shop team's address. It gets an email for every order. Leave null for no email. |
| `max_attempts` | No | How many times to try an order before it moves to the failed queue |
| `trigger_version` | No | Raise this number to rebuild the link between the queue and the function |

## Outputs

| Name | What it is |
|---|---|
| `queue` | Send new orders here |
| `failed_queue` | Orders that failed too many times |
| `function_name` | Name of the function that writes receipts |

## Test it

```bash
terraform init
terraform test      # needs no AWS account
```
