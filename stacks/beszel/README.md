# Beszel

Hub and Agent in one Dockhand stack, configured for Sentinel (ARM64).
Hub: http://sentinel.aquino.internal:8091 (or the LAN IP on port 8091).

## Deployment

For a fresh installation, start the Hub alone first, create the administrator and add a system using /beszel_socket/beszel.sock as its address. Copy the generated KEY and TOKEN into the stack environment as BESZEL_KEY and BESZEL_TOKEN, then deploy both services. For CLI deployments, copy .env.example to .env and fill in the values. Never commit credentials.

For migration, stop Agent then Hub, back up /opt/docker/beszel, remove the old containers without deleting data, and deploy the stack using the existing credentials.

## Persistence and maintenance

- /opt/docker/beszel/data: Hub database and history.
- /opt/docker/beszel/agent: Agent data.
- /opt/docker/beszel/socket: shared Unix socket.
- Back up persistent data with both services stopped; the socket is recreated.
- Both images use latest. Review releases and update both manually together.
- Agent uses host networking and Docker socket access. A read-only socket mount does not restrict Docker API operations; keep access trusted.
- Keep the Hub on the trusted LAN; do not expose port 8091 publicly.
- depends_on controls startup order, not readiness. Agent may retry its WebSocket connection.

Manual migration on Sentinel confirmed: Agent connected via WebSocket and history retained. Catalog import and exact latest image versions have not been independently verified.
