# Lua 5.4, the version UE4SS 4.0.0 runs, with luacheck. Outside the game the mods' Lua runs only here:
# their pure-Lua modules and tests, a parse of every script, and luacheck's checks. compose.yaml at the
# repo's root runs it; README.md, "Checking the Lua scripts", lists the commands.
FROM alpine:3.21

# luacheck comes from LuaRocks; its one C dependency, LuaFileSystem, is built here, then the compiler goes.
RUN apk add --no-cache lua5.4 lua5.4-dev luarocks5.4 \
    && apk add --no-cache --virtual .build build-base \
    && luarocks-5.4 install luacheck 1.2.0-1 \
    && apk del .build \
    && lua5.4 -v && luacheck --version

WORKDIR /repo
