# Self-hosting Booking Fire

This guide covers a single-server deployment with Kamal and an external PostgreSQL server. The application image does not include PostgreSQL. Kamal uses the repository's Dockerfile, configures the HTTPS proxy, and keeps the app's local storage volume between deployments.

## Requirements

- A Linux server reachable over SSH. `bin/kamal setup` needs root access to install Docker if it is not already installed.
- A DNS name pointing to the server, with inbound ports 80 and 443 open for the Kamal proxy and certificate setup.
- A Docker image registry and its access token.
- A PostgreSQL server reachable from the application container over a private network.
- A secure place to store the Rails master key, database password, registry token, and off-server backups.

The checked-in Kamal configuration describes one web server. It runs Solid Queue inside Puma, so a separate job server is not needed for this single-server setup.

## Prepare PostgreSQL

Create a `booking_fire` role and four databases on the same PostgreSQL server. Make the role the owner of each database so Rails can prepare and migrate them at startup:

```psql
# Run as a PostgreSQL administrator.
CREATE ROLE booking_fire LOGIN;
\password booking_fire
CREATE DATABASE booking_fire_production OWNER booking_fire;
CREATE DATABASE booking_fire_production_cache OWNER booking_fire;
CREATE DATABASE booking_fire_production_queue OWNER booking_fire;
CREATE DATABASE booking_fire_production_cable OWNER booking_fire;
```

Keep the role password in your password manager. The app connects to the server named by `DB_HOST` and reads the password from `BOOKING_FIRE_DATABASE_PASSWORD`.

## Configure and deploy with Kamal

1. Edit `config/deploy.yml`:
   - Set `image` to a name in your registry.
   - Set `servers.web` to your server's SSH address.
   - Set `proxy.host` to your DNS name.
   - Uncomment `DB_HOST` under `env.clear` and set it to the private PostgreSQL hostname or IP. Do not use `localhost`; inside the app container that means the container itself.
2. Provide `KAMAL_REGISTRY_PASSWORD` and `BOOKING_FIRE_DATABASE_PASSWORD` in your deployment environment or password manager. `.kamal/secrets` reads both from the environment. Keep the production `config/master.key` available to the deploy command; it supplies `RAILS_MASTER_KEY`.
3. Run the initial setup from the repository root:

   ```sh
   bin/kamal setup
   ```

   Kamal installs Docker when needed, builds and publishes the image, then starts the app. The container entrypoint runs `bin/rails db:prepare` before the Rails server, so the four databases must already exist and be reachable. The Kamal proxy waits for the app's `/up` health check before routing traffic.

For later releases, deploy the checked-out revision with `bin/kamal deploy`. Kamal rebuilds the image and replaces the running container. The named `booking_fire_storage` Docker volume remains mounted at `/rails/storage` across deployments.

Do not commit `config/master.key`, database passwords, registry tokens, or generated secret files. The `.kamal/secrets` file contains variable references only; set the actual values outside the repository.

## Back up data

Booking Fire does not configure automatic backups. Schedule backups and copy them off the application and database hosts.

Back up all four PostgreSQL databases. For example, from a trusted machine that can reach the database, with `DB_HOST` set and PostgreSQL credentials supplied through a protected `.pgpass` file:

```sh
for database in \
  booking_fire_production \
  booking_fire_production_cache \
  booking_fire_production_queue \
  booking_fire_production_cable
do
  pg_dump --format=custom --host="$DB_HOST" --username=booking_fire \
    --file="$database-$(date +%F).dump" "$database"
done
```

The Kamal configuration mounts the `booking_fire_storage` volume at `/rails/storage`. Back it up on the app server as well if local Active Storage files are in use. A read-only Docker mount can be archived to a mounted backup directory; use the actual volume name shown by `docker volume ls` if it differs:

```sh
docker run --rm \
  --mount type=volume,source=booking_fire_storage,target=/source,readonly \
  --mount type=bind,source=/path/to/backups,target=/backup \
  alpine tar -czf "/backup/booking_fire_storage-$(date +%F).tar.gz" -C /source .
```

Keep the Rails master key in a separate secure backup. Test database and storage restores on a separate host before relying on them; a backup that has not been restored is not verified.

## Restore from backups

Restore into a separate recovery environment first. Stop the application before replacing production data, and verify the database host and backup date before running restore commands. Keep the Rails master key available so encrypted credentials can be read.

Create the four empty databases with the same names and owner as in the PostgreSQL setup section. With `DB_HOST` set and PostgreSQL credentials supplied through `.pgpass`, restore each dump:

```sh
for database in \
  booking_fire_production \
  booking_fire_production_cache \
  booking_fire_production_queue \
  booking_fire_production_cable
do
  pg_restore --clean --if-exists --no-owner --host="$DB_HOST" \
    --username=booking_fire --dbname="$database" \
    "$database-YYYY-MM-DD.dump"
done
```

Restore the storage archive into the `booking_fire_storage` volume while the app is stopped. Use the actual Docker volume name and archive path for your deployment:

```sh
docker run --rm \
  --mount type=volume,source=booking_fire_storage,target=/restore \
  --mount type=bind,source=/path/to/backups,target=/backup \
  alpine tar -xzf /backup/booking_fire_storage-YYYY-MM-DD.tar.gz -C /restore
```

After restoring, verify the application and uploaded files in the recovery environment before directing traffic to it.

## Upgrade and recover

Before an upgrade, back up all four databases and the storage volume. Review the application changes and migrations, then deploy:

```sh
bin/kamal deploy
```

The new container runs `db:prepare` before serving requests. Check that the deployment is healthy at `/up` and that sign-in and the availability calendar work.

If the new image has a problem, inspect available app containers with `bin/kamal app containers -q`, then roll back to the selected version with `bin/kamal rollback VERSION`. Rolling back the image does not reverse database migrations. Restore a database backup only when needed, and only after confirming the target database because restoring replaces data.

The configuration is for one app server with local file storage. Before adding app servers, move uploads to shared storage and configure a dedicated job role as described in `config/deploy.yml`.
