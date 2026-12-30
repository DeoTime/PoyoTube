#!/bin/sh
# Builds and starts the signer and its web server on a Linux machine with Docker. Run it again after changing anything here.
#
# Next to this file, on that machine only (never commit any of these):
#   make_ipa.py, icon.png   copies of tools/make_ipa.py and assets/icon.png
#   base/youtube.ipa        your own decrypted copy of the app. It never goes to GitHub.
#   signer.env              ORIGIN=https://<worker>.<account>.workers.dev   where worker/ is deployed
#                           KEY=<openssl rand -hex 32>                      the secret part of the install page's address, ORIGIN/KEY/
#                           CERTS=/path/to/certs                            Distribution.p12, password.txt, ad hoc Distribution.mobileprovision
#                           NETWORK=<docker network>  ADDRESS=<ip in it>    where a Cloudflare tunnel reaches port 8080
# On GitHub, the secret SIGNER is ORIGIN. Without it a release is found within five minutes instead of at once.
# After renewing the certificate or profile, just run this again: the app offers to install the renewed copy.
# `docker logs poyotube-signer` says what was signed, or why not.
set -e
cd "$(dirname "$0")"
. ./signer.env
test -f base/youtube.ipa
mkdir -p out asked work && chmod 755 out && chmod 700 asked work base && chmod 600 signer.env
docker build -q -t poyotube-signer .
docker rm -f poyotube-signer poyotube-server >/dev/null 2>&1 || true
export ORIGIN KEY   # by name below, so that they are not on a command line that others on the machine can read
start() {
  name=$1; shift
  docker run -d --name "$name" --restart unless-stopped --user "$(id -u):$(id -g)" -e ORIGIN -e KEY --read-only --cap-drop ALL \
    --security-opt no-new-privileges:true --pids-limit 64 --cpus 1 --log-driver json-file --log-opt max-size=1m --log-opt max-file=2 "$@"
}
# The app unpacks to several hundred MB, so that part is on disk. The key is only ever in /tmp, which is memory.
start poyotube-signer --memory 2g --network bridge --tmpfs /tmp:size=16m,mode=1777,noexec,nosuid,nodev \
  -v "$CERTS:/certs:ro" -v "$PWD/base:/base:ro" -v "$PWD/work:/work" -v "$PWD/out:/out" -v "$PWD/asked:/asked:ro" poyotube-signer python -I -u /app/sign.py
# The one that faces the internet never sees the certificate or the app that goes in.
start poyotube-server --memory 128m --network "$NETWORK" --ip "$ADDRESS" \
  -v "$PWD/out:/out:ro" -v "$PWD/asked:/asked" poyotube-signer python -I -u /app/serve.py
