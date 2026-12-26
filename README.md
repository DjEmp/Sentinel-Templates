# Sentinel Templates

Docker application templates for Sentinel and Dockhand.

## v0.2.0

Add this catalog URL in Dockhand > Templates > Sources:

https://raw.githubusercontent.com/DjEmp/Sentinel-Templates/main/templates.json

Select Homarr and verify the imported Compose before deployment. Supply a unique random 64-character hexadecimal SECRET_ENCRYPTION_KEY in the stack environment; never commit it. Back up the key and /opt/docker/homarr/appdata together. Homarr listens on port 7575. Docker socket access is omitted by default for security. The image uses the latest tag; review updates before applying them. Default timezone: Atlantic/Canary. Intended for ARM64 and amd64; live deployment and Dockhand import are not yet tested.

## Beszel

[Beszel Hub + Agent](stacks/beszel/README.md): monitoring on port 8091, persistent data, private system credentials and manual updates. Manual migration validated on Sentinel; catalog import not yet tested.
