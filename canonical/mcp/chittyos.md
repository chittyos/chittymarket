---
name: chittyos
canon_uri: chittycanon://core/services/chittymarket#mcp/chittyos
description: |-
  MCP server chittyos packaged by the chittyos-mcp plugin.
kind: mcp-server
plugin: chittyos-mcp
runtimes:
- claude-code
classification:
- mcp
- integration
mcp:
  command: /bin/sh
  args:
  - -lc
  - exec npx -y mcp-remote https://mcp.chitty.cc/mcp
  env: {}
---

# chittyos MCP server

Packaged by the  plugin. Canonical source of the MCP server configuration that ships in .
