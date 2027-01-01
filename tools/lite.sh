#!/usr/bin/env bash
# Versão leve dos personagens para celular. Rode depois de esculpir: tools/lite.sh hunter bride observer
set -euo pipefail; cd "$(dirname "$0")/.."
declare -A R=([hunter]=0.42 [bride]=0.48 [observer]=0.36)
for n in "$@"; do t=$(mktemp -d); npx --yes gltfpack@1.3.0 -i assets/spectres/$n.glb -o $t/o.glb -si ${R[$n]} -se 0.02 -kv -kn -noq; mv $t/o.glb assets/spectres/$n.glb; rmdir $t; done
