# Store — Rails 8 ecommerce app

## Stack

- Ruby on Rails 8.1, SQLite, Hotwire (Turbo/Stimulus), Bootstrap 5
- Auth via bcrypt sessions; admin roles via Rolify
- Catalog search via Searchkick/OpenSearch (falls back to SQL if unavailable)
- Deployable with Kamal / Docker

## Setup

```bash
bundle install
bin/rails db:prepare
bin/rails db:seed
bin/dev
```

Default admin (change immediately):

- Email: `admin@store.local` (or `ADMIN_EMAIL`)
- Password: `ChangeMe123!` (or `ADMIN_PASSWORD`)

## Production checklist

1. Set `RAILS_MASTER_KEY`, `APP_HOST`, and strong `ADMIN_PASSWORD` before seed
2. Health check: `GET /up`
3. Checkout currently uses **Cash on Delivery (COD)** with inventory locking
4. For Searchkick, run OpenSearch and `Product.reindex`
5. Configure SMTP credentials for password-reset / in-stock emails
6. Prefer object storage (`config.active_storage.service`) over local disk for multi-host deploys

## Core features

- Product catalog, filters, wishlist, cart
- User profile (name, phone, email, password) + addresses
- Orders with stock checks and inventory deduction
- Admin-only product create/edit/delete
