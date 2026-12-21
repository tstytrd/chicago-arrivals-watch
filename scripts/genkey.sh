#!/usr/bin/env bash
# Creates the Connect IQ developer key (RSA 4096, PKCS#8 DER) outside the repo.
. "$(dirname "$0")/common.sh"
"$JAVA" "$REPO_ROOT/tools/GenKey.java" "$DEV_KEY"
echo "Back this file up somewhere safe. Store updates must be signed with the same key."
