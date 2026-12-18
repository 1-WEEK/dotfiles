# Expose the local Nowledge Mem API key to mise-launched processes that cannot
# read the nmem credential home themselves, such as the Lody daemon resolving
# an MCP server credential reference (${NMEM_API_KEY}).
#
# The key is read from ~/.nowledge-mem/config.json at env-resolution time, so
# it stays in its single credential home and rotates with one file change.
# mise sources this script each time it computes the environment: keep it fast
# and side-effect free. A missing config file just leaves the variable unset.
nmem_config="$HOME/.nowledge-mem/config.json"
if [ -r "$nmem_config" ]; then
    nmem_key=$(sed -n 's/.*"apiKey"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$nmem_config" | head -n 1)
    if [ -n "$nmem_key" ]; then
        export NMEM_API_KEY="$nmem_key"
    fi
fi
