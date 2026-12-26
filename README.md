# Sentinel Templates

Docker application templates for Sentinel and Dockhand.

## v0.3.0

Add this catalog URL in Dockhand > Templates > Sources:

https://raw.githubusercontent.com/DjEmp/Sentinel-Templates/main/templates.json

Select Beszel or Duplicati and verify the imported Compose before deployment.

## Beszel

[Beszel Hub + Agent](stacks/beszel/README.md): monitoring on port 8091, persistent data, private system credentials and manual updates. Manual migration validated on Sentinel; catalog import not yet tested.

## Duplicati

[Duplicati — Docker and System backups](stacks/duplicati/README.md): encrypted incremental backups to microSD, host-side SQLite staging, required destination checks, and systemd scheduling. Manual Docker backup confirmed; verify unattended runs and isolated restore reports.
