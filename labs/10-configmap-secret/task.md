Namespace `cka-10`. A properties file has been prepared at `{{WORK}}/app.properties`.

1. Create a ConfigMap **app-config** containing:
   - literal `APP_MODE=production`
   - literal `APP_COLOR=blue`
   - the file `{{WORK}}/app.properties` (key name `app.properties`)
2. Create a generic Secret **db-creds** with `DB_USER=admin` and `DB_PASSWORD=Sup3rS3cret-10`.
3. Create a Pod **app** (image `{{IMG}}`, command `sleep 3600`, one container named `app`) that:
   - has an env var **MODE** taken from key `APP_MODE` of ConfigMap `app-config`
   - exposes ALL keys of Secret `db-creds` as env vars (`envFrom`)
   - mounts ConfigMap `app-config` at `/etc/app`, projecting ONLY the key `app.properties`
     as the file `settings.conf` (=> `/etc/app/settings.conf`, nothing else in that directory)
   - mounts Secret `db-creds` **read-only** at `/etc/db` with file mode **0400**
4. Create a ConfigMap **frozen** with `release=v1` that can never be modified (immutable).
